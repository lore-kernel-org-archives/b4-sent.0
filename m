From: Jialin Yang <zeshimengxin71453@gmail.com>
To: Srinivas Kandagatla <srini@kernel.org>, 
 Greg Kroah-Hartman <gregkh@linuxfoundation.org>, 
 linux-arm-msm@vger.kernel.org, dri-devel@lists.freedesktop.org, 
 linux-kernel@vger.kernel.org
Cc: Ekansh Gupta <ekansh.gupta@oss.qualcomm.com>, 
 Arnd Bergmann <arnd@arndb.de>, Jianping Li <jianping.li@oss.qualcomm.com>, 
 Markus Elfring <Markus.Elfring@web.de>, 
 Jialin Yang <zeshimengxin71453@gmail.com>, stable@vger.kernel.org
Subject: [PATCH v4 1/2] misc: fastrpc: allocate reusable CMA heap before
 SCM assign
Date: Wed, 23 Dec 2026 07:57:56 +0800
Message-Id: <20261222-fastrpc-reusable-cma-v4-1-061ab02e6c56@gmail.com>
In-Reply-To: <20261222-fastrpc-reusable-cma-v4-0-061ab02e6c56@gmail.com>
References: <20261222-fastrpc-reusable-cma-v4-0-061ab02e6c56@gmail.com>
X-Mailer: b4 0.16.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
MIME-Version: 1.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797983875; l=13709;
 i=zeshimengxin71453@gmail.com; s=20261218; h=from:subject:message-id;
 bh=ltZ4lXNEUbI8hFWoSPWwgHCqQo03cAjCEfZY9HKiYs0=;
 b=2yzuEwYiJKurT24Hm/pBqOUckNa7i9p0r0NvcLHxB5wrbaFrlb5SbFUuHoqFeTSFtFJfsLDVJ
 1fAYq5iyW8zDkKNwK5hXqsOYzWqYMqGE7s2gKGMVIgXVw+CeEyjAS4e
X-Developer-Key: i=zeshimengxin71453@gmail.com; a=ed25519;
 pk=xGA/zC6CKBm/ULj4hGbl9eLGeKlmdx5kfHaEtEOCjVI=
X-Endpoint-Received: by B4 Relay for zeshimengxin71453@gmail.com/20261218 with auth_id=1923
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Since commit 9e47ad9c562e ("misc: fastrpc: Allocate entire reserved
memory for Audio PD in probe"), fastrpc assigns the Audio PD
reserved-memory region to the DSP at probe time without allocating it
from the device's CMA pool.  For a reusable shared-dma-pool region, the
pages remain free in the buddy allocator as MIGRATE_CMA while ownership
has already been transferred to the DSP.  The HLOS can then allocate,
migrate or map those pages through CMA, dma-heap or page migration and
touch XPU-protected memory, which hangs the CPU.

For ADSP_DOMAIN_ID channels whose memory-region carries the DT
"reusable" property, require devm_of_reserved_mem_device_init() to have
succeeded (failing probe rather than SCM-assigning unallocated buddy
pages on transient errors or when CONFIG_DMA_CMA is disabled), allocate
and zero the entire region with dma_alloc_coherent() before calling
qcom_scm_assign_mem(), and verify that the returned DMA address matches
the reserved-memory range.  Cache the region and its coherent pointer
only after the SCM assignment succeeds, and release them via a shared
helper on probe errors and remove after returning the region to HLOS.

Restrict the full-region allocation, caching and teardown strictly to
ADSP_DOMAIN_ID and reusable CMA regions: no-map regions (including
non-power-of-two shared-dma-pool regions whose size would fail
__dma_alloc_from_coherent()'s get_order() rounding) keep their existing
handling, and SDSP channels keep their per-invocation CMA pools for
sid == 0 and shared-VMID lifetime untouched.

Also guard reads of rpdev, remote_heap_addr and remote_heap_size in
fastrpc_init_create_static_process() with scoped_guard(spinlock_irqsave,
&cctx->lock), returning -EPIPE first when the rpmsg channel has been
removed and keeping dev_err() outside the spinlock.  Set the DMA mask
and channel lock before reserved-memory init.

Fixes: 9e47ad9c562e ("misc: fastrpc: Allocate entire reserved memory for Audio PD in probe")
Cc: stable@vger.kernel.org
Signed-off-by: Jialin Yang <zeshimengxin71453@gmail.com>
---
Changes in v4:
- In fastrpc_init_create_static_process(), check !cctx->rpdev first
  under cctx->lock and return -EPIPE so an ioctl after
  fastrpc_rpmsg_remove() cannot dereference a freed fl->sctx->dev, and
  moved dev_err() outside the spinlock.
- Declared and initialized struct device_node *rmem_np __free(device_node)
  inside the if (domain_id == ADSP_DOMAIN_ID) block per cleanup.h
  conventions so its reference is dropped before qcom_scm_assign_mem().
- v3: https://lore.kernel.org/r/20261220-fastrpc-reusable-cma-v3-0-7eae4da1d12b@gmail.com/

Changes in v3:
- Restricted full-region allocation, caching and teardown strictly to
  ADSP_DOMAIN_ID channels whose DT memory-region has "reusable"; fail
  probe if devm_of_reserved_mem_device_init() failed on such a region;
  switched to dma_alloc_coherent()/dma_free_coherent() to zero CMA
  pages; adopted scoped_guard(spinlock_irqsave, &cctx->lock).
- v2: https://lore.kernel.org/r/20261218-fastrpc-reusable-cma-v2-0-e7a1a8d46eef@gmail.com/

Changes in v2:
- Removed redundant bool and all #ifdef guards; kept Fixes on one line.
- v1: https://lore.kernel.org/r/CAJ5MVFLC4jO_y3jLg2GEfLiUfBrrajr1hdxc_zKnzdx+v8UNPA@mail.gmail.com/

 drivers/misc/fastrpc.c | 214 ++++++++++++++++++++++++++++++-----------
 1 file changed, 159 insertions(+), 55 deletions(-)

diff --git a/drivers/misc/fastrpc.c b/drivers/misc/fastrpc.c
index ca5af64..fa63c68 100644
--- a/drivers/misc/fastrpc.c
+++ b/drivers/misc/fastrpc.c
@@ -2,6 +2,7 @@
 // Copyright (c) 2011-2018, The Linux Foundation. All rights reserved.
 // Copyright (c) 2018, Linaro Limited
 
+#include <linux/cleanup.h>
 #include <linux/completion.h>
 #include <linux/device.h>
 #include <linux/dma-buf.h>
@@ -324,6 +325,7 @@ struct fastrpc_channel_ctx {
 	/* Audio PD reserved remote heap region */
 	phys_addr_t remote_heap_addr;
 	u64 remote_heap_size;
+	void *remote_heap_virt;
 	u32 dsp_attributes[FASTRPC_MAX_DSP_ATTRIBUTES];
 	struct fastrpc_device *secure_fdevice;
 	struct fastrpc_device *fdevice;
@@ -1571,14 +1573,20 @@ static int fastrpc_init_create_static_process(struct fastrpc_user *fl,
 		u32 pageslen;
 	} inbuf;
 	u32 sc;
-	unsigned long flags;
 	bool sent_heap = false;
+	bool has_remote_heap;
+
+	scoped_guard(spinlock_irqsave, &cctx->lock) {
+		if (!cctx->rpdev)
+			return -EPIPE;
+		has_remote_heap = cctx->remote_heap_addr &&
+				  cctx->remote_heap_size;
+	}
 
-	if (!cctx->remote_heap_addr || !cctx->remote_heap_size) {
-		err = -ENOMEM;
+	if (!has_remote_heap) {
 		dev_err(fl->sctx->dev,
 			"remote heap memory region is not added\n");
-		return err;
+		return -ENOMEM;
 	}
 
 	args = kzalloc_objs(*args, FASTRPC_CREATE_STATIC_PROCESS_NARGS);
@@ -1621,18 +1629,26 @@ static int fastrpc_init_create_static_process(struct fastrpc_user *fl,
 	 * DSP. Subsequent attaches reuse the previously
 	 * initialized memory pool.
 	 */
-	spin_lock_irqsave(&cctx->lock, flags);
-	if (!cctx->audio_init_mem) {
-		pages[0].addr = cctx->remote_heap_addr;
-		pages[0].size = cctx->remote_heap_size;
-		cctx->audio_init_mem = true;
-		inbuf.pageslen = 1;
-		sent_heap = true;
-	} else {
-		pages[0].addr = 0;
-		pages[0].size = 0;
+	scoped_guard(spinlock_irqsave, &cctx->lock) {
+		if (!cctx->rpdev) {
+			err = -EPIPE;
+			goto err_invoke;
+		}
+		if (!cctx->remote_heap_addr || !cctx->remote_heap_size) {
+			err = -ENOMEM;
+			goto err_invoke;
+		}
+		if (!cctx->audio_init_mem) {
+			pages[0].addr = cctx->remote_heap_addr;
+			pages[0].size = cctx->remote_heap_size;
+			cctx->audio_init_mem = true;
+			inbuf.pageslen = 1;
+			sent_heap = true;
+		} else {
+			pages[0].addr = 0;
+			pages[0].size = 0;
+		}
 	}
-	spin_unlock_irqrestore(&cctx->lock, flags);
 
 	args[2].ptr = (u64)(uintptr_t) pages;
 	args[2].length = sizeof(*pages);
@@ -1651,9 +1667,8 @@ static int fastrpc_init_create_static_process(struct fastrpc_user *fl,
 	return 0;
 err_invoke:
 	if (sent_heap) {
-		spin_lock_irqsave(&cctx->lock, flags);
-		cctx->audio_init_mem = false;
-		spin_unlock_irqrestore(&cctx->lock, flags);
+		scoped_guard(spinlock_irqsave, &cctx->lock)
+			cctx->audio_init_mem = false;
 	}
 	kfree(name);
 err:
@@ -2625,11 +2640,61 @@ static const struct of_device_id fastrpc_poll_supported_machines[] __maybe_unuse
 	{},
 };
 
+static void fastrpc_release_reserved_mem(struct fastrpc_channel_ctx *cctx,
+					 struct device *rdev)
+{
+	void *virt;
+	phys_addr_t addr;
+	u64 size;
+
+	scoped_guard(spinlock_irqsave, &cctx->lock) {
+		addr = cctx->remote_heap_addr;
+		size = cctx->remote_heap_size;
+		virt = cctx->remote_heap_virt;
+		cctx->remote_heap_addr = 0;
+		cctx->remote_heap_size = 0;
+		cctx->remote_heap_virt = NULL;
+	}
+
+	if (!size)
+		return;
+
+	if (cctx->vmcount) {
+		u64 src_perms = 0;
+		struct qcom_scm_vmperm dst_perms;
+		int err, i;
+
+		for (i = 0; i < cctx->vmcount; i++)
+			src_perms |= BIT(cctx->vmperms[i].vmid);
+
+		dst_perms.vmid = QCOM_SCM_VMID_HLOS;
+		dst_perms.perm = QCOM_SCM_PERM_RWX;
+
+		err = qcom_scm_assign_mem(addr, size, &src_perms,
+					  &dst_perms, 1);
+		if (err) {
+			/*
+			 * Leave the allocation unreleased: returning pages the
+			 * DSP still owns to the buddy allocator can hang the CPU.
+			 */
+			dev_err(rdev,
+				"Failed to assign memory back to HLOS: addr %pa size %#llx err %d\n",
+				&addr, size, err);
+			return;
+		}
+	}
+
+	if (virt)
+		dma_free_coherent(rdev, size, virt, addr);
+}
+
 static int fastrpc_init_reserved_mem(struct fastrpc_channel_ctx *cctx,
-				     struct device *rdev, u32 domain_id)
+				     struct device *rdev, u32 domain_id,
+				     int rmem_init_err)
 {
 	struct resource res;
 	u64 src_perms;
+	void *virt = NULL;
 	int err;
 
 	/* Only SDSP and ADSP domains use a reserved remote heap region */
@@ -2647,21 +2712,71 @@ static int fastrpc_init_reserved_mem(struct fastrpc_channel_ctx *cctx,
 	}
 
 	/*
-	 * Audio PD (ADSP) is a static PD: cache the region so its lifetime
-	 * is tied to the rpmsg channel instead of being controlled by
-	 * userspace.
+	 * Audio PD (ADSP) takes the entire reserved region at probe time. If
+	 * the region is a reusable CMA pool, its pages remain in the buddy
+	 * allocator as MIGRATE_CMA until allocated; assigning them to another
+	 * VMID while still allocatable lets the HLOS touch DSP-owned memory
+	 * and hangs the CPU. Allocate and zero the pool before SCM assignment.
+	 *
+	 * Leave no-map regions (including non-power-of-two shared-dma-pool
+	 * regions) and SDSP pools (which allocate per invocation for sid == 0)
+	 * untouched.
+	 */
+	if (domain_id == ADSP_DOMAIN_ID) {
+		struct device_node *rmem_np __free(device_node) =
+			of_parse_phandle(rdev->of_node, "memory-region", 0);
+
+		if (rmem_np && of_property_read_bool(rmem_np, "reusable")) {
+			dma_addr_t dma_addr;
+
+			if (rmem_init_err) {
+				dev_err(rdev,
+					"reusable reserved heap %pR has no DMA pool (%d)\n",
+					&res, rmem_init_err);
+				return rmem_init_err;
+			}
+
+			virt = dma_alloc_coherent(rdev, resource_size(&res),
+						  &dma_addr, GFP_KERNEL);
+			if (!virt)
+				return -ENOMEM;
+
+			if (dma_addr != res.start) {
+				dev_err(rdev,
+					"reserved heap allocated at %pad, expected %pa\n",
+					&dma_addr, &res.start);
+				dma_free_coherent(rdev, resource_size(&res),
+						  virt, dma_addr);
+				return -ENOMEM;
+			}
+		}
+	}
+
+	if (cctx->vmcount) {
+		src_perms = BIT(QCOM_SCM_VMID_HLOS);
+		err = qcom_scm_assign_mem(res.start, resource_size(&res),
+					  &src_perms, cctx->vmperms,
+					  cctx->vmcount);
+		if (err) {
+			if (virt)
+				dma_free_coherent(rdev, resource_size(&res),
+						  virt, res.start);
+			return err;
+		}
+	}
+
+	/*
+	 * Audio PD (ADSP) is a static PD: cache the region only after SCM
+	 * assignment succeeds so its lifetime is tied to the rpmsg channel
+	 * instead of being controlled by userspace.
 	 */
 	if (domain_id == ADSP_DOMAIN_ID) {
 		cctx->remote_heap_addr = res.start;
 		cctx->remote_heap_size = resource_size(&res);
+		cctx->remote_heap_virt = virt;
 	}
 
-	if (!cctx->vmcount)
-		return 0;
-
-	src_perms = BIT(QCOM_SCM_VMID_HLOS);
-	return qcom_scm_assign_mem(res.start, resource_size(&res), &src_perms,
-				  cctx->vmperms, cctx->vmcount);
+	return 0;
 }
 
 static void fastrpc_notify_users(struct fastrpc_user *user)
@@ -2690,7 +2805,7 @@ static int fastrpc_rpmsg_probe(struct rpmsg_device *rpdev)
 {
 	struct device *rdev = &rpdev->dev;
 	struct fastrpc_channel_ctx *data;
-	int i, err, domain_id = -1, vmcount;
+	int i, err, rmem_init_err, domain_id = -1, vmcount;
 	const char *domain;
 	bool secure_dsp;
 	unsigned int vmids[FASTRPC_MAX_VMIDS];
@@ -2713,9 +2828,6 @@ static int fastrpc_rpmsg_probe(struct rpmsg_device *rpdev)
 		return -EINVAL;
 	}
 
-	if (devm_of_reserved_mem_device_init(rdev))
-		dev_dbg(rdev, "no reserved DMA memory for FASTRPC\n");
-
 	vmcount = of_property_read_variable_u32_array(rdev->of_node,
 				"qcom,vmids", &vmids[0], 0, FASTRPC_MAX_VMIDS);
 	if (vmcount < 0)
@@ -2727,6 +2839,14 @@ static int fastrpc_rpmsg_probe(struct rpmsg_device *rpdev)
 	if (!data)
 		return -ENOMEM;
 
+	rdev->dma_mask = &data->dma_mask;
+	dma_set_mask_and_coherent(rdev, DMA_BIT_MASK(32));
+	spin_lock_init(&data->lock);
+
+	rmem_init_err = devm_of_reserved_mem_device_init(rdev);
+	if (rmem_init_err)
+		dev_dbg(rdev, "no reserved DMA memory for FASTRPC\n");
+
 	if (vmcount) {
 		data->vmcount = vmcount;
 		for (i = 0; i < data->vmcount; i++) {
@@ -2735,7 +2855,7 @@ static int fastrpc_rpmsg_probe(struct rpmsg_device *rpdev)
 		}
 	}
 
-	err = fastrpc_init_reserved_mem(data, rdev, domain_id);
+	err = fastrpc_init_reserved_mem(data, rdev, domain_id, rmem_init_err);
 	if (err)
 		goto err_free_data;
 
@@ -2748,10 +2868,7 @@ static int fastrpc_rpmsg_probe(struct rpmsg_device *rpdev)
 	kref_init(&data->refcount);
 	atomic_set(&data->ctx_seq, 0);
 
-	rdev->dma_mask = &data->dma_mask;
-	dma_set_mask_and_coherent(rdev, DMA_BIT_MASK(32));
 	INIT_LIST_HEAD(&data->users);
-	spin_lock_init(&data->lock);
 	idr_init(&data->ctx_idr);
 	data->domain_id = domain_id;
 	data->rpdev = rpdev;
@@ -2809,10 +2926,15 @@ err_depopulate:
 	spin_unlock_irqrestore(&data->lock, flags);
 
 	of_platform_depopulate(rdev);
+	fastrpc_release_reserved_mem(data, rdev);
+	rdev->dma_mask = NULL;
 	fastrpc_channel_ctx_put(data);
 	return err;
 
 err_free_data:
+	fastrpc_release_reserved_mem(data, rdev);
+	rdev->dma_mask = NULL;
+	dev_set_drvdata(&rpdev->dev, NULL);
 	kfree(data);
 	return err;
 }
@@ -2836,25 +2958,7 @@ static void fastrpc_rpmsg_remove(struct rpmsg_device *rpdev)
 		fastrpc_notify_users(user);
 	spin_unlock_irqrestore(&cctx->lock, flags);
 
-	if (cctx->remote_heap_size && cctx->vmcount) {
-		u64 src_perms = 0;
-		int err, i;
-		struct qcom_scm_vmperm dst_perms;
-
-		for (i = 0; i < cctx->vmcount; i++)
-			src_perms |= BIT(cctx->vmperms[i].vmid);
-
-		dst_perms.vmid = QCOM_SCM_VMID_HLOS;
-		dst_perms.perm = QCOM_SCM_PERM_RWX;
-
-		err = qcom_scm_assign_mem(cctx->remote_heap_addr,
-					  cctx->remote_heap_size, &src_perms,
-					  &dst_perms, 1);
-		if (err)
-			dev_err(&rpdev->dev,
-				"Failed to assign memory back to HLOS: addr %pa size %#llx err %d\n",
-				&cctx->remote_heap_addr, cctx->remote_heap_size, err);
-	}
+	fastrpc_release_reserved_mem(cctx, &rpdev->dev);
 
 	of_platform_depopulate(&rpdev->dev);
 
-- 
2.56.1


