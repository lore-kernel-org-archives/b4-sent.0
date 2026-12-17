From: Eric Davis <eric.davis@broadcom.com>
Date: Thu, 17 Dec 2026 10:49:03 -0800
Subject: [PATCH rdma-next v4 05/14] RDMA/core: add the reliable unconnected
 queue pair type
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261217-uet-ib-core-v4-5-e4e3e9075b44@broadcom.com>
References: <20261217-uet-ib-core-v4-0-e4e3e9075b44@broadcom.com>
In-Reply-To: <20261217-uet-ib-core-v4-0-e4e3e9075b44@broadcom.com>
To: Jason Gunthorpe <jgg@ziepe.ca>, Leon Romanovsky <leon@kernel.org>
Cc: Michael Margolin <mrgolin@amazon.com>, linux-rdma@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Eric Davis <eric.davis@broadcom.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797533358; l=14719;
 i=eric.davis@broadcom.com; s=20261014; h=from:subject:message-id;
 bh=4RMxGSVH+IilZVTm+Q2ILnq+ucG9bE+EPxxBlkQ5FXE=;
 b=Z7Of1tccFR6/9K4ua+GWaxsZK/iXmUUmlIjyacuPshAzGnu4Bo20XNnNJb+s8JViVUypoBKQ3
 Zyqn81nWdXwDuFz4Vsb2Zv2uMw9w0s/lyfaQSKu0SlDXG3lRkPIYn+s
X-Developer-Key: i=eric.davis@broadcom.com; a=ed25519;
 pk=uy3oCTOYBipIPjryXGMynBmtPvbO6qN2FOrduzpiI4A=
X-Endpoint-Received: by B4 Relay for eric.davis@broadcom.com/20261014 with auth_id=1186
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add IB_QPT_RU and its userspace counterpart, together with the field
layout of a reliable unconnected queue pair number used by UET.

Such a number may use all 32 bits, unlike the 24-bit InfiniBand and
RoCE one, and pairs in two jobs may share a relative number, while
restrack keys a queue pair by its number. Track a reliable unconnected
pair under an ID from a range no other queue pair uses instead. A
lookup by number, from nldev or a counter bind, also searches that
range, and fails with -ENOTUNIQ if the number isn't unique on the
port. Telling such pairs apart needs a key the lookup doesn't take yet,
which can be added without changing this. The SRQ dump lists such pairs
one by one, as their numbers aren't in ID order.

A later patch creates such a queue pair. Its driver checks its state
moves, so the core state table has no entries for it.

The provider posts its work requests, so the write post_send and
post_recv commands refuse such a queue pair.

Signed-off-by: Eric Davis <eric.davis@broadcom.com>
---
 drivers/infiniband/core/counters.c      |  27 ++++-----
 drivers/infiniband/core/nldev.c         |  53 ++++++++++++++++-
 drivers/infiniband/core/restrack.c      | 100 ++++++++++++++++++++++++++++++++
 drivers/infiniband/core/restrack.h      |   6 ++
 drivers/infiniband/core/uverbs_cmd.c    |  14 +++++
 include/rdma/ib_verbs.h                 |   1 +
 include/uapi/rdma/ib_user_ioctl_verbs.h |  19 ++++++
 7 files changed, 205 insertions(+), 15 deletions(-)

diff --git a/drivers/infiniband/core/counters.c b/drivers/infiniband/core/counters.c
index a2c85840c501..80b0cef19879 100644
--- a/drivers/infiniband/core/counters.c
+++ b/drivers/infiniband/core/counters.c
@@ -459,14 +459,15 @@ u64 rdma_counter_get_hwstat_value(struct ib_device *dev, u32 port, u32 index)
 	return sum;
 }
 
-static struct ib_qp *rdma_counter_get_qp(struct ib_device *dev, u32 qp_num)
+static struct ib_qp *rdma_counter_get_qp(struct ib_device *dev, u32 port,
+					 u32 qp_num)
 {
 	struct rdma_restrack_entry *res = NULL;
 	struct ib_qp *qp = NULL;
 
-	res = rdma_restrack_get_byid(dev, RDMA_RESTRACK_QP, qp_num);
+	res = rdma_restrack_get_qp(dev, qp_num, port);
 	if (IS_ERR(res))
-		return NULL;
+		return ERR_CAST(res);
 
 	qp = container_of(res, struct ib_qp, res);
 	if (qp->qp_type == IB_QPT_RAW_PACKET && !rdma_dev_has_raw_cap(dev))
@@ -476,7 +477,7 @@ static struct ib_qp *rdma_counter_get_qp(struct ib_device *dev, u32 qp_num)
 
 err:
 	rdma_restrack_put(res);
-	return NULL;
+	return ERR_PTR(-ENOENT);
 }
 
 static struct rdma_counter *rdma_get_counter_by_id(struct ib_device *dev,
@@ -512,9 +513,9 @@ int rdma_counter_bind_qpn(struct ib_device *dev, u32 port,
 	if (port_counter->mode.mode == RDMA_COUNTER_MODE_AUTO)
 		return -EINVAL;
 
-	qp = rdma_counter_get_qp(dev, qp_num);
-	if (!qp)
-		return -ENOENT;
+	qp = rdma_counter_get_qp(dev, port, qp_num);
+	if (IS_ERR(qp))
+		return PTR_ERR(qp);
 
 	counter = rdma_get_counter_by_id(dev, counter_id);
 	if (!counter) {
@@ -568,9 +569,9 @@ int rdma_counter_bind_qpn_alloc(struct ib_device *dev, u32 port,
 	if (port_counter->mode.mode == RDMA_COUNTER_MODE_AUTO)
 		return -EINVAL;
 
-	qp = rdma_counter_get_qp(dev, qp_num);
-	if (!qp)
-		return -ENOENT;
+	qp = rdma_counter_get_qp(dev, port, qp_num);
+	if (IS_ERR(qp))
+		return PTR_ERR(qp);
 
 	if (rdma_is_port_valid(dev, qp->port) && (qp->port != port)) {
 		ret = -EINVAL;
@@ -607,9 +608,9 @@ int rdma_counter_unbind_qpn(struct ib_device *dev, u32 port,
 	if (!rdma_is_port_valid(dev, port))
 		return -EINVAL;
 
-	qp = rdma_counter_get_qp(dev, qp_num);
-	if (!qp)
-		return -ENOENT;
+	qp = rdma_counter_get_qp(dev, port, qp_num);
+	if (IS_ERR(qp))
+		return PTR_ERR(qp);
 
 	if (rdma_is_port_valid(dev, qp->port) && (qp->port != port)) {
 		ret = -EINVAL;
diff --git a/drivers/infiniband/core/nldev.c b/drivers/infiniband/core/nldev.c
index 91b7be84b15f..1d8387cf0e23 100644
--- a/drivers/infiniband/core/nldev.c
+++ b/drivers/infiniband/core/nldev.c
@@ -846,6 +846,47 @@ static int fill_res_range_qp_entry(struct sk_buff *msg, uint32_t min_range,
 	return -EMSGSIZE;
 }
 
+/* the reliable unconnected QPs of an SRQ, one entry each */
+static int fill_res_srq_ru_qps(struct sk_buff *msg, struct ib_srq *srq)
+{
+	struct rdma_restrack_root *rt = &srq->device->res[RDMA_RESTRACK_QP];
+	struct rdma_restrack_entry *res;
+	struct nlattr *entry_attr;
+	unsigned long id;
+	struct ib_qp *qp;
+	int ret = 0;
+
+	xa_lock(&rt->xa);
+	xa_for_each_range(&rt->xa, id, res,
+			  rdma_restrack_ru_qp_id_min(srq->device),
+			  RESTRACK_RU_QP_ID_MAX) {
+		if (!rdma_restrack_get(res))
+			continue;
+
+		qp = container_of(res, struct ib_qp, res);
+		if (qp->qp_type != IB_QPT_RU || !qp->srq ||
+		    qp->srq->res.id != srq->res.id) {
+			rdma_restrack_put(res);
+			continue;
+		}
+
+		entry_attr = nla_nest_start(msg, RDMA_NLDEV_ATTR_RES_QP_ENTRY);
+		if (!entry_attr ||
+		    nla_put_u32(msg, RDMA_NLDEV_ATTR_RES_LQPN, qp->qp_num)) {
+			if (entry_attr)
+				nla_nest_cancel(msg, entry_attr);
+			rdma_restrack_put(res);
+			ret = -EMSGSIZE;
+			break;
+		}
+		nla_nest_end(msg, entry_attr);
+		rdma_restrack_put(res);
+	}
+	xa_unlock(&rt->xa);
+
+	return ret;
+}
+
 static int fill_res_srq_qps(struct sk_buff *msg, struct ib_srq *srq)
 {
 	uint32_t min_range = 0, prev = 0;
@@ -866,7 +907,9 @@ static int fill_res_srq_qps(struct sk_buff *msg, struct ib_srq *srq)
 			continue;
 
 		qp = container_of(res, struct ib_qp, res);
-		if (!qp->srq || (qp->srq->res.id != srq->res.id)) {
+		/* RU QP numbers aren't in ID order and may repeat */
+		if (!qp->srq || qp->srq->res.id != srq->res.id ||
+		    qp->qp_type == IB_QPT_RU) {
 			rdma_restrack_put(res);
 			continue;
 		}
@@ -892,6 +935,9 @@ static int fill_res_srq_qps(struct sk_buff *msg, struct ib_srq *srq)
 	if (fill_res_range_qp_entry(msg, min_range, prev))
 		goto err;
 
+	if (fill_res_srq_ru_qps(msg, srq))
+		goto err;
+
 	nla_nest_end(msg, table_attr);
 	return 0;
 
@@ -1573,7 +1619,10 @@ res_get_common_doit(struct sk_buff *skb, struct nlmsghdr *nlh,
 	}
 
 	id = nla_get_u32(tb[fe->id]);
-	res = rdma_restrack_get_byid(device, res_type, id);
+	if (res_type == RDMA_RESTRACK_QP)
+		res = rdma_restrack_get_qp(device, id, port);
+	else
+		res = rdma_restrack_get_byid(device, res_type, id);
 	if (IS_ERR(res)) {
 		ret = PTR_ERR(res);
 		goto err;
diff --git a/drivers/infiniband/core/restrack.c b/drivers/infiniband/core/restrack.c
index a8b838fdc7b5..37e231b85f03 100644
--- a/drivers/infiniband/core/restrack.c
+++ b/drivers/infiniband/core/restrack.c
@@ -131,6 +131,23 @@ static void rdma_restrack_attach_task(struct rdma_restrack_entry *res,
 	res->user = true;
 }
 
+/**
+ * rdma_restrack_ru_qp_id_min() - first ID of a reliable unconnected QP
+ * @dev: IB device
+ *
+ * Every other QP is tracked under its 24-bit number, an SMI or GSI one
+ * with its port in the bits above, so the IDs above the last port's are
+ * free.
+ *
+ * Return: the first of them
+ */
+u32 rdma_restrack_ru_qp_id_min(struct ib_device *dev)
+{
+	u32 port = rdma_end_port(dev);
+
+	return port < U8_MAX ? (port + 1) << 24 : U32_MAX;
+}
+
 static struct rdma_restrack_root *res_to_rt(struct rdma_restrack_entry *res)
 {
 	struct ib_device *dev = res_to_dev(res);
@@ -241,6 +258,22 @@ void rdma_restrack_add(struct rdma_restrack_entry *res)
 		/* Special case to ensure that LQPN points to right QP */
 		struct ib_qp *qp = container_of(res, struct ib_qp, res);
 
+		/* A reliable unconnected QP number may be 32 bits wide, and
+		 * may repeat, as one per job. Such a QP gets an ID from a
+		 * range no other QP uses, and rdma_restrack_get_qp() finds it
+		 * by its number.
+		 */
+		if (qp->qp_type == IB_QPT_RU) {
+			u32 min = rdma_restrack_ru_qp_id_min(qp->device);
+
+			ret = xa_alloc_cyclic(&rt->xa, &res->id, res,
+					      XA_LIMIT(min,
+						       RESTRACK_RU_QP_ID_MAX),
+					      &rt->next_id, GFP_KERNEL);
+			ret = (ret < 0) ? ret : 0;
+			goto out;
+		}
+
 		WARN_ONCE(qp->qp_num >> 24 || qp->port >> 8,
 			  "QP number 0x%0X and port 0x%0X", qp->qp_num,
 			  qp->port);
@@ -324,6 +357,73 @@ rdma_restrack_get_byid(struct ib_device *dev,
 }
 EXPORT_SYMBOL(rdma_restrack_get_byid);
 
+/**
+ * rdma_restrack_get_qp() - translate from QP number to restrack object
+ * @dev: IB device
+ * @qp_num: QP number
+ * @port: port of the QP, or 0 for any
+ *
+ * A QP is tracked under its number, except a reliable unconnected one,
+ * whose number may repeat. Those are searched as well, under the lock a
+ * QP dump walks every QP with. A QP's port is read as the counter code
+ * reads it, without the QP's lock, so a modify racing the lookup can only
+ * make it answer as of before or after that modify. A QP that isn't on a
+ * port yet matches any port, as the counter code treats it.
+ *
+ * Return: Pointer to restrack entry, -ENOENT if there is none, or
+ * -ENOTUNIQ if more than one QP on the port has the number. A QP tracked
+ * under its number and a reliable unconnected one with the same number
+ * count as two, as the number alone can't tell them apart. Telling them
+ * apart needs a key the lookup doesn't take yet.
+ */
+struct rdma_restrack_entry *rdma_restrack_get_qp(struct ib_device *dev,
+						 u32 qp_num, u32 port)
+{
+	struct rdma_restrack_root *rt = &dev->res[RDMA_RESTRACK_QP];
+	struct rdma_restrack_entry *res, *e, *ru = NULL;
+	unsigned long id;
+	struct ib_qp *qp;
+	bool clash;
+	u32 qport;
+
+	xa_lock(&rt->xa);
+	res = xa_load(&rt->xa, qp_num);
+	qp = res ? container_of(res, struct ib_qp, res) : NULL;
+	/* an RU QP's ID isn't its number */
+	if (qp && qp->qp_type == IB_QPT_RU)
+		res = NULL;
+
+	/* The QP tracked under the number conflicts only if it has the
+	 * number, as SMI and GSI are tracked under number and port, and only
+	 * on the same port or on none yet.
+	 */
+	qport = res ? READ_ONCE(qp->port) : 0;
+	clash = res && qp->qp_num == qp_num &&
+		(!port || !qport || qport == port);
+
+	xa_for_each_range(&rt->xa, id, e, rdma_restrack_ru_qp_id_min(dev),
+			  RESTRACK_RU_QP_ID_MAX) {
+		qp = container_of(e, struct ib_qp, res);
+		qport = READ_ONCE(qp->port);
+		if (qp->qp_type != IB_QPT_RU || qp->qp_num != qp_num ||
+		    (port && qport && qport != port))
+			continue;
+		if (ru || clash) {
+			ru = ERR_PTR(-ENOTUNIQ);
+			break;
+		}
+		ru = e;
+	}
+	if (ru)
+		res = ru;
+
+	if (!res || (!IS_ERR(res) && !rdma_restrack_get(res)))
+		res = ERR_PTR(-ENOENT);
+	xa_unlock(&rt->xa);
+
+	return res;
+}
+
 static void restrack_release(struct kref *kref)
 {
 	struct rdma_restrack_entry *res;
diff --git a/drivers/infiniband/core/restrack.h b/drivers/infiniband/core/restrack.h
index 2df78e084e10..cbb2e567f535 100644
--- a/drivers/infiniband/core/restrack.h
+++ b/drivers/infiniband/core/restrack.h
@@ -23,9 +23,15 @@ struct rdma_restrack_root {
 	u32 next_id;
 };
 
+/* the last ID of a reliable unconnected QP */
+#define RESTRACK_RU_QP_ID_MAX	U32_MAX
+
 int rdma_restrack_init(struct ib_device *dev);
 void rdma_restrack_clean(struct ib_device *dev);
 void rdma_restrack_add(struct rdma_restrack_entry *res);
+u32 rdma_restrack_ru_qp_id_min(struct ib_device *dev);
+struct rdma_restrack_entry *rdma_restrack_get_qp(struct ib_device *dev,
+						 u32 qp_num, u32 port);
 void rdma_restrack_abort_del(struct rdma_restrack_entry *res);
 void rdma_restrack_del(struct rdma_restrack_entry *res);
 void rdma_restrack_sync(struct rdma_restrack_entry *res);
diff --git a/drivers/infiniband/core/uverbs_cmd.c b/drivers/infiniband/core/uverbs_cmd.c
index 95f8c2ff53ab..c35c5a3069ea 100644
--- a/drivers/infiniband/core/uverbs_cmd.c
+++ b/drivers/infiniband/core/uverbs_cmd.c
@@ -2063,6 +2063,12 @@ static int ib_uverbs_post_send(struct uverbs_attr_bundle *attrs)
 		goto out;
 	}
 
+	/* reliable unconnected work requests are posted by the provider */
+	if (qp->qp_type == IB_QPT_RU) {
+		ret = -EOPNOTSUPP;
+		goto out_put;
+	}
+
 	is_ud = qp->qp_type == IB_QPT_UD;
 	sg_ind = 0;
 	last = NULL;
@@ -2340,6 +2346,14 @@ static int ib_uverbs_post_recv(struct uverbs_attr_bundle *attrs)
 		goto out;
 	}
 
+	/* reliable unconnected work requests are posted by the provider */
+	if (qp->qp_type == IB_QPT_RU) {
+		rdma_lookup_put_uobject(&qp->uobject->uevent.uobject,
+					UVERBS_LOOKUP_READ);
+		ret = -EOPNOTSUPP;
+		goto out;
+	}
+
 	resp.bad_wr = 0;
 	ret = qp->device->ops.post_recv(qp->real_qp, wr, &bad_wr);
 
diff --git a/include/rdma/ib_verbs.h b/include/rdma/ib_verbs.h
index 18b4fd22c790..18cbb7a44eb1 100644
--- a/include/rdma/ib_verbs.h
+++ b/include/rdma/ib_verbs.h
@@ -1188,6 +1188,7 @@ enum ib_qp_type {
 	IB_QPT_RAW_PACKET = IB_UVERBS_QPT_RAW_PACKET,
 	IB_QPT_XRC_INI = IB_UVERBS_QPT_XRC_INI,
 	IB_QPT_XRC_TGT = IB_UVERBS_QPT_XRC_TGT,
+	IB_QPT_RU = IB_UVERBS_QPT_RU,
 	IB_QPT_MAX,
 	IB_QPT_DRIVER = IB_UVERBS_QPT_DRIVER,
 	/* Reserve a range for qp types internal to the low level driver.
diff --git a/include/uapi/rdma/ib_user_ioctl_verbs.h b/include/uapi/rdma/ib_user_ioctl_verbs.h
index 7ba27399ca50..eedabb89fe14 100644
--- a/include/uapi/rdma/ib_user_ioctl_verbs.h
+++ b/include/uapi/rdma/ib_user_ioctl_verbs.h
@@ -93,6 +93,7 @@ enum ib_uverbs_qp_type {
 	IB_UVERBS_QPT_RAW_PACKET = 8,
 	IB_UVERBS_QPT_XRC_INI,
 	IB_UVERBS_QPT_XRC_TGT,
+	IB_UVERBS_QPT_RU,
 	IB_UVERBS_QPT_DRIVER = 0xFF,
 };
 
@@ -304,6 +305,24 @@ struct ib_uverbs_buffer_desc {
 	__aligned_u64 length;
 };
 
+/* A UET reliable unconnected queue pair number uses all 32 bits:
+ *
+ *	[ absolute 1b | reserved 7b | resource index 12b | PIDonFEP 12b ]
+ *
+ * An absolute pair is named by its number alone. A relative one is named
+ * within a job, so it must carry a job key when it is created, and a number
+ * the device picks is relative only for a pair that has one. The reserved
+ * bits are zero. A reliable unconnected pair isn't specific to UET, so the
+ * UET driver validates a number it is given, not the core. Pairs in
+ * different jobs may share a relative number.
+ */
+#define IB_UVERBS_QPN_UET_PID_ON_FEP_MASK	0x00000fff
+#define IB_UVERBS_QPN_UET_PID_ON_FEP_SHIFT	0
+#define IB_UVERBS_QPN_UET_RI_MASK		0x00fff000
+#define IB_UVERBS_QPN_UET_RI_SHIFT		12
+#define IB_UVERBS_QPN_UET_RESERVED_MASK		0x7f000000
+#define IB_UVERBS_QPN_UET_ABSOLUTE_ADDR_BIT	0x80000000
+
 enum ib_uverbs_comp_cntr_entry {
 	IB_UVERBS_COMP_CNTR_ENTRY_COMP,
 	IB_UVERBS_COMP_CNTR_ENTRY_ERR,

-- 
2.56.1

