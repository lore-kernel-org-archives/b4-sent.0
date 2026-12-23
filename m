From: Bin Luo <luob87709@gmail.com>
To: Alexander Shishkin <alexander.shishkin@linux.intel.com>, 
 Greg Kroah-Hartman <gregkh@linuxfoundation.org>
Cc: linux-kernel@vger.kernel.org, stable@vger.kernel.org
Subject: [PATCH] stm class: Serialize stm_file output and protect stm->pdrv
 with RCU
Date: Wed, 23 Dec 2026 13:56:55 +0800
Message-ID: <20261223055655.493-1-luob87709@gmail.com>
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
MIME-Version: 1.0
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798005415; l=16785;
 i=luob87709@gmail.com; h=from:subject:message-id;
 bh=XjnjtbJoXrpkYgN8dytmCNLK4SoyAhjbnOzvWJPcfPs=;
 b=yeRj1Q3o5vL7Ah8kPt53sj+zd2ApvuikyrXnhPqMqqpBdpZoSA0c85xMzTLHmqyEuo6JZcp3S
 x9TrsGR/fWMC16XCmqT3rpeuI5S0s/zu8d6NNywiXDkRAT7P7RkfKFZ
X-Developer-Key: i=luob87709@gmail.com; a=ed25519;
 pk=qac/JyfPpjPD91IsbcZY5AvHG2LdM5meIPeVzh4kuN0=
X-Endpoint-Received: by B4 Relay for luob87709@gmail.com/default with auth_id=1739
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Bin Luo <luob87709@gmail.com>

Accesses to stmf->output in the STM character device paths are not
serialized. A concurrent STP_POLICY_ID_SET ioctl that fails in
stm->data->link() calls stm_output_free() and frees output->pdrv_private
while stm_char_write() is already executing pdrv->write(), triggering a
use-after-free in sys_t_write(). Concurrent writes on a freshly opened
fd can also race on stm_output_assign() and hit WARN_ON_ONCE().

In addition, stp_policy_unbind() drops the protocol driver reference
and clears stm->pdrv without waiting for lockless readers in
stm_write(), stm_output_assign(), stp_policy_node_make(), or
stp_policy_protocol_show(). stm_output_free() also looks up the current
stm->pdrv instead of the protocol that opened the output, leaking
output->pdrv_private if the policy is unbound or replaced before close.

Add a per-file mutex to struct stm_file to serialize character device
operations on stmf->output (outside user copies to avoid locking
inversions with mmap_lock). Protect stm->pdrv with RCU using
synchronize_rcu() in stp_policy_unbind() before dropping the protocol
reference, validate the policy node under stm->policy_mutex in
stm_output_assign(), and record a referenced output->pdrv on each
assigned output so stm_write() and stm_output_free() always match the
protocol that opened it.

Fixes: 7bd1d4093c2f ("stm class: Introduce an abstraction for System Trace Module devices")
Fixes: 24c7bcb6a749 ("stm class: Switch over to the protocol driver")
Fixes: 0a8f72fafb3f ("stm class: Lose the protocol driver when dropping its reference")
Cc: stable@vger.kernel.org
Signed-off-by: Bin Luo <luob87709@gmail.com>
---
 drivers/hwtracing/stm/core.c   | 149 +++++++++++++++++++++++----------
 drivers/hwtracing/stm/policy.c |  75 +++++++++++++----
 drivers/hwtracing/stm/stm.h    |   7 +-
 3 files changed, 169 insertions(+), 62 deletions(-)

diff --git a/drivers/hwtracing/stm/core.c b/drivers/hwtracing/stm/core.c
index f48c6a8..e5ad609 100644
--- a/drivers/hwtracing/stm/core.c
+++ b/drivers/hwtracing/stm/core.c
@@ -14,6 +14,7 @@
 #include <linux/device.h>
 #include <linux/compat.h>
 #include <linux/kdev_t.h>
+#include <linux/rcupdate.h>
 #include <linux/srcu.h>
 #include <linux/slab.h>
 #include <linux/stm.h>
@@ -278,10 +279,13 @@ stm_find_master_chan(struct stm_device *stm, unsigned int width,
 	return -ENOSPC;
 }
 
+static bool stm_get_protocol(const struct stm_protocol_driver *pdrv);
+
 static int stm_output_assign(struct stm_device *stm, unsigned int width,
 			     struct stp_policy_node *policy_node,
 			     struct stm_output *output)
 {
+	const struct stm_protocol_driver *pdrv;
 	unsigned int midx, cidx, mend, cend;
 	int ret = -EINVAL;
 
@@ -298,6 +302,19 @@ static int stm_output_assign(struct stm_device *stm, unsigned int width,
 	 */
 	stp_policy_node_get_ranges(policy_node, &midx, &mend, &cidx, &cend);
 
+	mutex_lock(&stm->policy_mutex);
+	if (!stp_policy_node_belongs_to(policy_node, stm)) {
+		ret = -ENODEV;
+		goto unlock_policy;
+	}
+
+	pdrv = rcu_dereference_protected(stm->pdrv,
+					 lockdep_is_held(&stm->policy_mutex));
+	if (!pdrv || !stm_get_protocol(pdrv)) {
+		ret = -ENODEV;
+		goto unlock_policy;
+	}
+
 	spin_lock(&stm->mc_lock);
 	spin_lock(&output->lock);
 	/* output is already assigned -- shouldn't happen */
@@ -311,42 +328,61 @@ static int stm_output_assign(struct stm_device *stm, unsigned int width,
 	output->master = midx;
 	output->channel = cidx;
 	output->nr_chans = width;
-	if (stm->pdrv->output_open) {
+	if (pdrv->output_open) {
 		void *priv = stp_policy_node_priv(policy_node);
 
-		if (WARN_ON_ONCE(!priv))
+		if (WARN_ON_ONCE(!priv)) {
+			ret = -EINVAL;
 			goto unlock;
+		}
 
 		/* configfs subsys mutex is held by the caller */
-		ret = stm->pdrv->output_open(priv, output);
+		ret = pdrv->output_open(priv, output);
 		if (ret)
 			goto unlock;
 	}
 
+	WRITE_ONCE(output->pdrv, pdrv);
 	stm_output_claim(stm, output);
 	dev_dbg(&stm->dev, "assigned %u:%u (+%u)\n", midx, cidx, width);
 
 	ret = 0;
 unlock:
-	if (ret)
+	if (ret) {
 		output->nr_chans = 0;
+		WRITE_ONCE(output->pdrv, NULL);
+		output->pdrv_private = NULL;
+	}
 
 	spin_unlock(&output->lock);
 	spin_unlock(&stm->mc_lock);
 
+	if (ret)
+		stm_put_protocol(pdrv);
+unlock_policy:
+	mutex_unlock(&stm->policy_mutex);
+
 	return ret;
 }
 
 static void stm_output_free(struct stm_device *stm, struct stm_output *output)
 {
+	const struct stm_protocol_driver *pdrv;
+
 	spin_lock(&stm->mc_lock);
 	spin_lock(&output->lock);
 	if (output->nr_chans)
 		stm_output_disclaim(stm, output);
-	if (stm->pdrv && stm->pdrv->output_close)
-		stm->pdrv->output_close(output);
+	pdrv = output->pdrv;
+	WRITE_ONCE(output->pdrv, NULL);
+	if (pdrv && pdrv->output_close)
+		pdrv->output_close(output);
+	output->pdrv_private = NULL;
 	spin_unlock(&output->lock);
 	spin_unlock(&stm->mc_lock);
+
+	if (pdrv)
+		stm_put_protocol(pdrv);
 }
 
 static void stm_output_init(struct stm_output *output)
@@ -498,6 +534,7 @@ static int stm_char_open(struct inode *inode, struct file *file)
 		goto err_put_device;
 
 	err = -ENODEV;
+	mutex_init(&stmf->mutex);
 	stm_output_init(&stmf->output);
 	stmf->stm = to_stm_device(dev);
 
@@ -602,15 +639,16 @@ static ssize_t notrace
 stm_write(struct stm_device *stm, struct stm_output *output,
 	  unsigned int chan, const char *buf, size_t count, struct stm_source_data *source)
 {
-	int err;
-
-	/* stm->pdrv is serialized against policy_mutex */
-	if (!stm->pdrv)
-		return -ENODEV;
+	const struct stm_protocol_driver *pdrv;
+	ssize_t err;
 
-	err = stm->pdrv->write(stm->data, output, chan, buf, count, source);
-	if (err < 0)
-		return err;
+	rcu_read_lock();
+	pdrv = rcu_dereference(stm->pdrv);
+	if (!pdrv || pdrv != READ_ONCE(output->pdrv))
+		err = -ENODEV;
+	else
+		err = pdrv->write(stm->data, output, chan, buf, count, source);
+	rcu_read_unlock();
 
 	return err;
 }
@@ -621,11 +659,23 @@ static ssize_t stm_char_write(struct file *file, const char __user *buf,
 	struct stm_file *stmf = file->private_data;
 	struct stm_device *stm = stmf->stm;
 	char *kbuf;
+	ssize_t ret;
 	int err;
 
 	if (count + 1 > PAGE_SIZE)
 		count = PAGE_SIZE - 1;
 
+	kbuf = kmalloc(count + 1, GFP_KERNEL);
+	if (!kbuf)
+		return -ENOMEM;
+
+	if (copy_from_user(kbuf, buf, count)) {
+		kfree(kbuf);
+		return -EFAULT;
+	}
+
+	mutex_lock(&stmf->mutex);
+
 	/*
 	 * If no m/c have been assigned to this writer up to this
 	 * point, try to use the task name and "default" policy entries.
@@ -637,33 +687,24 @@ static ssize_t stm_char_write(struct file *file, const char __user *buf,
 		get_task_comm(comm, current);
 
 		err = stm_assign_first_policy(stmf->stm, &stmf->output, ids, 1);
-		/*
-		 * EBUSY means that somebody else just assigned this
-		 * output, which is just fine for write()
-		 */
-		if (err)
-			return err;
-	}
-
-	kbuf = kmalloc(count + 1, GFP_KERNEL);
-	if (!kbuf)
-		return -ENOMEM;
-
-	err = copy_from_user(kbuf, buf, count);
-	if (err) {
-		kfree(kbuf);
-		return -EFAULT;
+		if (err) {
+			ret = err;
+			goto unlock;
+		}
 	}
 
 	pm_runtime_get_sync(&stm->dev);
 
-	count = stm_write(stm, &stmf->output, 0, kbuf, count, NULL);
+	ret = stm_write(stm, &stmf->output, 0, kbuf, count, NULL);
 
 	pm_runtime_mark_last_busy(&stm->dev);
 	pm_runtime_put_autosuspend(&stm->dev);
+
+unlock:
+	mutex_unlock(&stmf->mutex);
 	kfree(kbuf);
 
-	return count;
+	return ret;
 }
 
 static int stm_mmap_mapped(unsigned long start, unsigned long end, pgoff_t pgoff,
@@ -705,6 +746,7 @@ static int stm_char_mmap_prepare(struct vm_area_desc *desc)
 	struct stm_file *stmf = file->private_data;
 	struct stm_device *stm = stmf->stm;
 	unsigned long size, phys;
+	int ret = 0;
 
 	if (!stm->data->mmio_addr)
 		return -EOPNOTSUPP;
@@ -714,15 +756,25 @@ static int stm_char_mmap_prepare(struct vm_area_desc *desc)
 
 	size = vma_desc_size(desc);
 
-	if (stmf->output.nr_chans * stm->data->sw_mmiosz != size)
-		return -EINVAL;
+	mutex_lock(&stmf->mutex);
+	if (!stmf->output.nr_chans ||
+	    stmf->output.nr_chans * stm->data->sw_mmiosz != size) {
+		ret = -EINVAL;
+		goto unlock;
+	}
 
 	phys = stm->data->mmio_addr(stm->data, stmf->output.master,
 				    stmf->output.channel,
 				    stmf->output.nr_chans);
+	if (!phys) {
+		ret = -EINVAL;
+		goto unlock;
+	}
 
-	if (!phys)
-		return -EINVAL;
+unlock:
+	mutex_unlock(&stmf->mutex);
+	if (ret)
+		return ret;
 
 	desc->page_prot = pgprot_noncached(desc->page_prot);
 	vma_desc_set_flags(desc, VMA_IO_BIT, VMA_DONTEXPAND_BIT,
@@ -741,9 +793,6 @@ static int stm_char_policy_set_ioctl(struct stm_file *stmf, void __user *arg)
 	int ret = -EINVAL, wlimit = 1;
 	u32 size;
 
-	if (stmf->output.nr_chans)
-		return -EBUSY;
-
 	if (copy_from_user(&size, arg, sizeof(size)))
 		return -EFAULT;
 
@@ -773,10 +822,17 @@ static int stm_char_policy_set_ioctl(struct stm_file *stmf, void __user *arg)
 		goto err_free;
 
 	ids[0] = id->id;
+
+	mutex_lock(&stmf->mutex);
+	if (stmf->output.nr_chans) {
+		ret = -EBUSY;
+		goto unlock;
+	}
+
 	ret = stm_assign_first_policy(stmf->stm, &stmf->output, ids,
 				      id->width);
 	if (ret)
-		goto err_free;
+		goto unlock;
 
 	if (stm->data->link)
 		ret = stm->data->link(stm->data, stmf->output.master,
@@ -785,6 +841,8 @@ static int stm_char_policy_set_ioctl(struct stm_file *stmf, void __user *arg)
 	if (ret)
 		stm_output_free(stmf->stm, &stmf->output);
 
+unlock:
+	mutex_unlock(&stmf->mutex);
 err_free:
 	kfree(id);
 
@@ -795,13 +853,16 @@ static int stm_char_policy_get_ioctl(struct stm_file *stmf, void __user *arg)
 {
 	struct stp_policy_id id = {
 		.size		= sizeof(id),
-		.master		= stmf->output.master,
-		.channel	= stmf->output.channel,
-		.width		= stmf->output.nr_chans,
 		.__reserved_0	= 0,
 		.__reserved_1	= 0,
 	};
 
+	mutex_lock(&stmf->mutex);
+	id.master = stmf->output.master;
+	id.channel = stmf->output.channel;
+	id.width = stmf->output.nr_chans;
+	mutex_unlock(&stmf->mutex);
+
 	return copy_to_user(arg, &id, id.size) ? -EFAULT : 0;
 }
 
@@ -828,12 +889,14 @@ stm_char_ioctl(struct file *file, unsigned int cmd, unsigned long arg)
 		if (copy_from_user(&options, (u64 __user *)arg, sizeof(u64)))
 			return -EFAULT;
 
+		mutex_lock(&stmf->mutex);
 		if (stm_data->set_options)
 			err = stm_data->set_options(stm_data,
 						    stmf->output.master,
 						    stmf->output.channel,
 						    stmf->output.nr_chans,
 						    options);
+		mutex_unlock(&stmf->mutex);
 
 		break;
 	default:
diff --git a/drivers/hwtracing/stm/policy.c b/drivers/hwtracing/stm/policy.c
index fabaf4b..f9810b9 100644
--- a/drivers/hwtracing/stm/policy.c
+++ b/drivers/hwtracing/stm/policy.c
@@ -13,6 +13,7 @@
 #include <linux/module.h>
 #include <linux/device.h>
 #include <linux/configfs.h>
+#include <linux/rcupdate.h>
 #include <linux/slab.h>
 #include <linux/stm.h>
 #include "stm.h"
@@ -226,6 +227,7 @@ stp_policy_node_make(struct config_group *group, const char *name)
 	struct stp_policy_node *policy_node, *parent_node;
 	const struct stm_protocol_driver *pdrv;
 	struct stp_policy *policy;
+	struct stm_device *stm;
 
 	if (group->cg_item.ci_type == &stp_policy_type) {
 		policy = container_of(group, struct stp_policy, group);
@@ -235,31 +237,48 @@ stp_policy_node_make(struct config_group *group, const char *name)
 		policy = parent_node->policy;
 	}
 
-	if (!policy->stm)
+	stm = READ_ONCE(policy->stm);
+	if (!stm)
+		return ERR_PTR(-ENODEV);
+
+	mutex_lock(&stm->policy_mutex);
+	if (policy->stm != stm) {
+		mutex_unlock(&stm->policy_mutex);
+		return ERR_PTR(-ENODEV);
+	}
+
+	pdrv = rcu_dereference_protected(stm->pdrv,
+					 lockdep_is_held(&stm->policy_mutex));
+	if (!pdrv) {
+		mutex_unlock(&stm->policy_mutex);
 		return ERR_PTR(-ENODEV);
+	}
 
-	pdrv = policy->stm->pdrv;
 	policy_node =
 		kzalloc(offsetof(struct stp_policy_node, priv[pdrv->priv_sz]),
 			GFP_KERNEL);
-	if (!policy_node)
+	if (!policy_node) {
+		mutex_unlock(&stm->policy_mutex);
 		return ERR_PTR(-ENOMEM);
+	}
 
 	if (pdrv->policy_node_init)
 		pdrv->policy_node_init((void *)policy_node->priv);
 
-	if (policy->stm->pdrv_node_type)
-		type = policy->stm->pdrv_node_type;
+	if (stm->pdrv_node_type)
+		type = stm->pdrv_node_type;
 
 	config_group_init_type_name(&policy_node->group, name, type);
 
 	policy_node->policy = policy;
 
 	/* default values for the attributes */
-	policy_node->first_master = policy->stm->data->sw_start;
-	policy_node->last_master = policy->stm->data->sw_end;
+	policy_node->first_master = stm->data->sw_start;
+	policy_node->last_master = stm->data->sw_end;
 	policy_node->first_channel = 0;
-	policy_node->last_channel = policy->stm->data->sw_nchannels - 1;
+	policy_node->last_channel = stm->data->sw_nchannels - 1;
+
+	mutex_unlock(&stm->policy_mutex);
 
 	return &policy_node->group;
 }
@@ -305,12 +324,16 @@ static ssize_t stp_policy_protocol_show(struct config_item *item,
 					char *page)
 {
 	struct stp_policy *policy = to_stp_policy(item);
+	const struct stm_protocol_driver *pdrv = NULL;
+	struct stm_device *stm;
 	ssize_t count;
 
-	count = sprintf(page, "%s\n",
-			(policy && policy->stm) ?
-			policy->stm->pdrv->name :
-			"<none>");
+	rcu_read_lock();
+	stm = policy ? READ_ONCE(policy->stm) : NULL;
+	if (stm)
+		pdrv = rcu_dereference(stm->pdrv);
+	count = sprintf(page, "%s\n", pdrv ? pdrv->name : "<none>");
+	rcu_read_unlock();
 
 	return count;
 }
@@ -326,6 +349,7 @@ static struct configfs_attribute *stp_policy_attrs[] = {
 void stp_policy_unbind(struct stp_policy *policy)
 {
 	struct stm_device *stm = policy->stm;
+	const struct stm_protocol_driver *pdrv;
 
 	/*
 	 * stp_policy_release() will not call here if the policy is already
@@ -337,14 +361,21 @@ void stp_policy_unbind(struct stp_policy *policy)
 
 	lockdep_assert_held(&stm->policy_mutex);
 
+	pdrv = rcu_dereference_protected(stm->pdrv,
+					 lockdep_is_held(&stm->policy_mutex));
 	stm->policy = NULL;
-	policy->stm = NULL;
+	WRITE_ONCE(policy->stm, NULL);
 
 	/*
-	 * Drop the reference on the protocol driver and lose the link.
+	 * Clear stm->pdrv before dropping the protocol driver reference and
+	 * wait for in-flight RCU readers to finish.
 	 */
-	stm_put_protocol(stm->pdrv);
-	stm->pdrv = NULL;
+	RCU_INIT_POINTER(stm->pdrv, NULL);
+	stm->pdrv_node_type = NULL;
+	synchronize_rcu();
+
+	if (pdrv)
+		stm_put_protocol(pdrv);
 	stm_put_device(stm);
 }
 
@@ -446,9 +477,9 @@ stp_policy_make(struct config_group *group, const char *name)
 	config_group_init_type_name(&stm->policy->group, name,
 				    &stp_policy_type);
 
-	stm->pdrv = pdrv;
+	rcu_assign_pointer(stm->pdrv, pdrv);
 	stm->pdrv_node_type = pdrv_node_type;
-	stm->policy->stm = stm;
+	WRITE_ONCE(stm->policy->stm, stm);
 	ret = &stm->policy->group;
 
 unlock_policy:
@@ -549,6 +580,14 @@ stp_policy_node_lookup(struct stm_device *stm, char *s)
 	return policy_node;
 }
 
+bool stp_policy_node_belongs_to(struct stp_policy_node *policy_node,
+				struct stm_device *stm)
+{
+	lockdep_assert_held(&stm->policy_mutex);
+
+	return stm->policy && policy_node->policy == stm->policy;
+}
+
 void stp_policy_node_put(struct stp_policy_node *policy_node)
 {
 	lockdep_assert_held(&stp_policy_subsys.su_mutex);
diff --git a/drivers/hwtracing/stm/stm.h b/drivers/hwtracing/stm/stm.h
index 85dda6e..f9ba9c4 100644
--- a/drivers/hwtracing/stm/stm.h
+++ b/drivers/hwtracing/stm/stm.h
@@ -38,7 +38,7 @@ struct stm_device {
 	spinlock_t		link_lock;
 	struct list_head	link_list;
 	/* framing protocol in use */
-	const struct stm_protocol_driver	*pdrv;
+	const struct stm_protocol_driver __rcu	*pdrv;
 	const struct config_item_type		*pdrv_node_type;
 	/* master allocation */
 	spinlock_t		mc_lock;
@@ -50,6 +50,8 @@ struct stm_device {
 
 struct stp_policy_node *
 stp_policy_node_lookup(struct stm_device *stm, char *s);
+bool stp_policy_node_belongs_to(struct stp_policy_node *policy_node,
+				struct stm_device *stm);
 void stp_policy_node_put(struct stp_policy_node *policy_node);
 void stp_policy_unbind(struct stp_policy *policy);
 
@@ -65,11 +67,14 @@ struct stm_output {
 	unsigned int		master;
 	unsigned int		channel;
 	unsigned int		nr_chans;
+	const struct stm_protocol_driver	*pdrv;
 	void			*pdrv_private;
 };
 
 struct stm_file {
 	struct stm_device	*stm;
+	/* serializes access to output */
+	struct mutex		mutex;
 	struct stm_output	output;
 };
 
-- 
2.43.0


