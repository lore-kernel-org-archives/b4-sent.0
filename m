From: Eric Davis <eric.davis@broadcom.com>
Date: Thu, 17 Dec 2026 10:49:09 -0800
Subject: [PATCH rdma-next v4 11/14] RDMA/core: queue pair attributes for
 unconnected transports
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261217-uet-ib-core-v4-11-e4e3e9075b44@broadcom.com>
References: <20261217-uet-ib-core-v4-0-e4e3e9075b44@broadcom.com>
In-Reply-To: <20261217-uet-ib-core-v4-0-e4e3e9075b44@broadcom.com>
To: Jason Gunthorpe <jgg@ziepe.ca>, Leon Romanovsky <leon@kernel.org>
Cc: Michael Margolin <mrgolin@amazon.com>, linux-rdma@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Eric Davis <eric.davis@broadcom.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797533358; l=13917;
 i=eric.davis@broadcom.com; s=20261014; h=from:subject:message-id;
 bh=/B2o+pAfTNmGa7v5vMQK7Si0PteLKctKhdU2UB6hi1Q=;
 b=rHokN4Bb5dS/2U/9Dj400/TFwfv/BuBfoS3286BU7G8nIPAkF4AWgwDuVCWX7VmDeh35NshSl
 0ZIjgyiuq9bCWjzrmsd/JUNqaYhDGo2bODS0Po1XHJI+OQuyrRpTo2Z
X-Developer-Key: i=eric.davis@broadcom.com; a=ed25519;
 pk=uy3oCTOYBipIPjryXGMynBmtPvbO6qN2FOrduzpiI4A=
X-Endpoint-Received: by B4 Relay for eric.davis@broadcom.com/20261014 with auth_id=1186
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A queue pair on an unconnected transport is created with more than the
connected attributes. A job key authorizing it to act within a job, the
initiator identity it sends under, and the ordering guarantees the caller
wants it to keep.

A create that doesn't select an immediate data mode gets the one
consuming a posted receive if the device reports it, else the one it
reports, so a queue pair has at most one. Asking for the posted receive
mode by setting neither flag reaches the driver as IMM_DATA_RQ.

The QP holds a reference to its job key for as long as it lives, so the
job cannot go away underneath it.

Signed-off-by: Eric Davis <eric.davis@broadcom.com>
---
 drivers/infiniband/core/uverbs_std_types_qp.c | 191 ++++++++++++++++++++++++++
 drivers/infiniband/core/verbs.c               |   5 +
 include/rdma/ib_verbs.h                       |  21 +++
 include/uapi/rdma/ib_user_ioctl_cmds.h        |   3 +
 include/uapi/rdma/ib_user_ioctl_verbs.h       |   5 +-
 5 files changed, 224 insertions(+), 1 deletion(-)

diff --git a/drivers/infiniband/core/uverbs_std_types_qp.c b/drivers/infiniband/core/uverbs_std_types_qp.c
index 17c082828b69..de1b56e7de0f 100644
--- a/drivers/infiniband/core/uverbs_std_types_qp.c
+++ b/drivers/infiniband/core/uverbs_std_types_qp.c
@@ -79,6 +79,175 @@ static void set_caps(struct ib_qp_init_attr *attr,
 	}
 }
 
+/* A QP may relax what its type guarantees on this device, but not ask for
+ * more than the device advertises for it.
+ */
+static int create_qp_semantics_check(struct ib_device *device,
+				     enum ib_qp_type qp_type,
+				     const struct ib_qp_semantics *req)
+{
+	struct ib_qp_semantics adv = {}, eff;
+	u32 m = req->comp_mask;
+	int ret;
+
+	if (!device->ops.query_qp_semantics)
+		return -EOPNOTSUPP;
+
+	ret = device->ops.query_qp_semantics(device, qp_type, &adv);
+	if (ret)
+		return ret;
+
+	/* check against what the query reports */
+	qp_semantics_reported(&adv);
+
+	if (m & ~adv.comp_mask)
+		return -EINVAL;
+
+	if (((m & IB_UVERBS_QP_SEMANTICS_MASK_MSG_ORDER) &&
+	     (req->msg_order & ~adv.msg_order)) ||
+	    ((m & IB_UVERBS_QP_SEMANTICS_MASK_RAW) &&
+	     req->max_rdma_raw_size > adv.max_rdma_raw_size) ||
+	    ((m & IB_UVERBS_QP_SEMANTICS_MASK_WAR) &&
+	     req->max_rdma_war_size > adv.max_rdma_war_size) ||
+	    ((m & IB_UVERBS_QP_SEMANTICS_MASK_WAW) &&
+	     req->max_rdma_waw_size > adv.max_rdma_waw_size) ||
+	    ((m & IB_UVERBS_QP_SEMANTICS_MASK_PDU) &&
+	     req->max_pdu > adv.max_pdu) ||
+	    ((m & IB_UVERBS_QP_SEMANTICS_MASK_IMM) &&
+	     req->imm_data_size > adv.imm_data_size) ||
+	    ((m & IB_UVERBS_QP_SEMANTICS_MASK_USAGE) &&
+	     (req->usage_flags & ~adv.usage_flags)))
+		return -EINVAL;
+
+	/* Selecting neither immediate data mode asks for the one consuming a
+	 * posted receive, which the device has to report. A create that
+	 * doesn't select usage_flags gets that mode if the device reports it,
+	 * else the one it reports.
+	 */
+	if ((m & IB_UVERBS_QP_SEMANTICS_MASK_USAGE) && !req->usage_flags &&
+	    !(adv.usage_flags & IB_UVERBS_QP_USAGE_IMM_DATA_RQ))
+		return -EINVAL;
+
+	/* The driver keeps its advertised value for an ordering field not
+	 * selected, so check the ordering the QP ends up with: none whose
+	 * data-ordering size is 0.
+	 */
+	eff = adv;
+	if (m & IB_UVERBS_QP_SEMANTICS_MASK_MSG_ORDER)
+		eff.msg_order = req->msg_order;
+	if (m & IB_UVERBS_QP_SEMANTICS_MASK_RAW)
+		eff.max_rdma_raw_size = req->max_rdma_raw_size;
+	if (m & IB_UVERBS_QP_SEMANTICS_MASK_WAR)
+		eff.max_rdma_war_size = req->max_rdma_war_size;
+	if (m & IB_UVERBS_QP_SEMANTICS_MASK_WAW)
+		eff.max_rdma_waw_size = req->max_rdma_waw_size;
+
+	if ((!eff.max_rdma_raw_size && (eff.msg_order & QP_ORDER_RAW_SIZED)) ||
+	    (!eff.max_rdma_war_size && (eff.msg_order & QP_ORDER_WAR_SIZED)) ||
+	    (!eff.max_rdma_waw_size && (eff.msg_order & QP_ORDER_WAW_SIZED)))
+		return -EINVAL;
+
+	return 0;
+}
+
+/* Process the optional creation attributes. A job to act within, a source
+ * identity, a set of ordering guarantees to ask for. They belong to a
+ * reliable unconnected QP. A requested QP number is validated by the
+ * driver.
+ */
+static int create_qp_opt_attrs(struct uverbs_attr_bundle *attrs,
+			       struct ib_device *device, struct ib_pd *pd,
+			       struct ib_qp_init_attr *attr,
+			       struct ib_qp_semantics *sem)
+{
+	struct ib_uverbs_qp_semantics usem = {};
+	struct ib_jkey *jkey;
+	bool has_semantics;
+	u32 m;
+	int ret;
+
+	has_semantics = uverbs_attr_is_valid(attrs,
+					     UVERBS_ATTR_CREATE_QP_SEMANTICS);
+
+	if (attr->qp_type != IB_QPT_RU) {
+		if (has_semantics ||
+		    uverbs_attr_is_valid(attrs, UVERBS_ATTR_CREATE_QP_SRC_ID) ||
+		    uverbs_attr_is_valid(attrs, UVERBS_ATTR_CREATE_QP_JOB_KEY))
+			return -EOPNOTSUPP;
+
+		return 0;
+	}
+
+	if (uverbs_attr_is_valid(attrs, UVERBS_ATTR_CREATE_QP_SRC_ID)) {
+		ret = uverbs_copy_from(&attr->src_id, attrs,
+				       UVERBS_ATTR_CREATE_QP_SRC_ID);
+		if (ret)
+			return ret;
+	}
+
+	if (uverbs_attr_is_valid(attrs, UVERBS_ATTR_CREATE_QP_JOB_KEY)) {
+		jkey = uverbs_attr_get_obj(attrs,
+					   UVERBS_ATTR_CREATE_QP_JOB_KEY);
+		if (IS_ERR(jkey))
+			return PTR_ERR(jkey);
+
+		/* a key acts within the PD it was made on */
+		if (jkey->pd != pd)
+			return -EINVAL;
+
+		attr->jkey = jkey;
+	}
+
+	if (has_semantics) {
+		ret = uverbs_copy_from_or_zero(&usem, attrs,
+					       UVERBS_ATTR_CREATE_QP_SEMANTICS);
+		if (ret)
+			return ret;
+
+		m = usem.comp_mask;
+		if ((m & ~QP_SEMANTICS_MASK_ALL) ||
+		    ((m & IB_UVERBS_QP_SEMANTICS_MASK_MSG_ORDER) &&
+		     (usem.msg_order & ~QP_ORDER_ALL)) ||
+		    ((m & IB_UVERBS_QP_SEMANTICS_MASK_USAGE) &&
+		     ((usem.usage_flags & ~QP_USAGE_ALL) ||
+		      /* at most one immediate data mode */
+		      (usem.usage_flags & QP_USAGE_IMM_MODES) ==
+		      QP_USAGE_IMM_MODES)) ||
+		    memchr_inv(usem.reserved, 0, sizeof(usem.reserved)))
+			return -EINVAL;
+
+		/* only the fields comp_mask selects reach the driver */
+		sem->comp_mask = m;
+		if (m & IB_UVERBS_QP_SEMANTICS_MASK_MSG_ORDER)
+			sem->msg_order = qp_order_expand(usem.msg_order);
+		if (m & IB_UVERBS_QP_SEMANTICS_MASK_RAW)
+			sem->max_rdma_raw_size = usem.max_rdma_raw_size;
+		if (m & IB_UVERBS_QP_SEMANTICS_MASK_WAR)
+			sem->max_rdma_war_size = usem.max_rdma_war_size;
+		if (m & IB_UVERBS_QP_SEMANTICS_MASK_WAW)
+			sem->max_rdma_waw_size = usem.max_rdma_waw_size;
+		if (m & IB_UVERBS_QP_SEMANTICS_MASK_PDU)
+			sem->max_pdu = usem.max_pdu;
+		if (m & IB_UVERBS_QP_SEMANTICS_MASK_USAGE)
+			sem->usage_flags = usem.usage_flags;
+		if (m & IB_UVERBS_QP_SEMANTICS_MASK_IMM)
+			sem->imm_data_size = usem.imm_data_size;
+
+		ret = create_qp_semantics_check(device, attr->qp_type, sem);
+		if (ret)
+			return ret;
+
+		/* the posted receive mode reaches the driver as its flag */
+		if ((m & IB_UVERBS_QP_SEMANTICS_MASK_USAGE) &&
+		    !(sem->usage_flags & QP_USAGE_IMM_MODES))
+			sem->usage_flags |= IB_UVERBS_QP_USAGE_IMM_DATA_RQ;
+
+		attr->qp_semantics = sem;
+	}
+
+	return 0;
+}
+
 /* The attributes the QP would be modified with via modify_qp calls. Used for
  * implementations that support having QPs be in RTS immediately after QP
  * creation. These attributes arrive in the same format the modify command
@@ -144,6 +313,7 @@ static int UVERBS_HANDLER(UVERBS_METHOD_QP_CREATE)(
 	struct ib_qp_init_attr attr = {};
 	struct ib_qp_attr qp_attr = {};
 	u32 qp_attr_mask;
+	struct ib_qp_semantics qp_semantics = {};
 	struct ib_uverbs_qp_cap cap = {};
 	struct ib_rwq_ind_table *rwq_ind_tbl = NULL;
 	struct ib_qp *qp;
@@ -198,6 +368,7 @@ static int UVERBS_HANDLER(UVERBS_METHOD_QP_CREATE)(
 	case IB_UVERBS_QPT_UC:
 	case IB_UVERBS_QPT_UD:
 	case IB_UVERBS_QPT_XRC_INI:
+	case IB_UVERBS_QPT_RU:
 	case IB_UVERBS_QPT_DRIVER:
 		if (uverbs_attr_is_valid(attrs,
 					 UVERBS_ATTR_CREATE_QP_XRCD_HANDLE) ||
@@ -249,6 +420,11 @@ static int UVERBS_HANDLER(UVERBS_METHOD_QP_CREATE)(
 		return -EINVAL;
 	}
 
+	/* only a device that implements the transport takes an RU QP */
+	if (attr.qp_type == IB_QPT_RU &&
+	    !(device->attrs.device_cap_flags & IB_DEVICE_RU))
+		return -EOPNOTSUPP;
+
 	ret = uverbs_get_flags32(&attr.create_flags, attrs,
 			 UVERBS_ATTR_CREATE_QP_FLAGS,
 			 IB_UVERBS_QP_CREATE_BLOCK_MULTICAST_LOOPBACK |
@@ -272,6 +448,10 @@ static int UVERBS_HANDLER(UVERBS_METHOD_QP_CREATE)(
 		attr.create_flags |= IB_QP_CREATE_SOURCE_QPN;
 	}
 
+	ret = create_qp_opt_attrs(attrs, device, pd, &attr, &qp_semantics);
+	if (ret)
+		return ret;
+
 	ret = create_qp_attr_set(attrs, device, &attr, &qp_attr,
 				 &qp_attr_mask);
 	if (ret)
@@ -403,6 +583,17 @@ DECLARE_UVERBS_NAMED_METHOD(
 	UVERBS_ATTR_FLAGS_IN(UVERBS_ATTR_CREATE_QP_FLAGS,
 			     enum ib_uverbs_qp_create_flags,
 			     UA_OPTIONAL),
+	UVERBS_ATTR_PTR_IN(UVERBS_ATTR_CREATE_QP_SRC_ID,
+			   UVERBS_ATTR_TYPE(u32),
+			   UA_OPTIONAL),
+	UVERBS_ATTR_PTR_IN(UVERBS_ATTR_CREATE_QP_SEMANTICS,
+			   UVERBS_ATTR_STRUCT(struct ib_uverbs_qp_semantics,
+					      imm_data_size),
+			   UA_OPTIONAL),
+	UVERBS_ATTR_IDR(UVERBS_ATTR_CREATE_QP_JOB_KEY,
+			UVERBS_OBJECT_JKEY,
+			UVERBS_ACCESS_READ,
+			UA_OPTIONAL),
 	UVERBS_ATTR_PTR_IN(UVERBS_ATTR_CREATE_QP_ATTR,
 			   UVERBS_ATTR_STRUCT(struct ib_uverbs_ex_modify_qp,
 					      reserved),
diff --git a/drivers/infiniband/core/verbs.c b/drivers/infiniband/core/verbs.c
index 641826f15b6e..b74fa9049403 100644
--- a/drivers/infiniband/core/verbs.c
+++ b/drivers/infiniband/core/verbs.c
@@ -1343,6 +1343,7 @@ static struct ib_qp *create_qp(struct ib_device *dev, struct ib_pd *pd,
 	qp->qp_type = attr->qp_type;
 	qp->rwq_ind_tbl = attr->rwq_ind_tbl;
 	qp->srq = attr->srq;
+	qp->jkey = attr->jkey;
 	qp->event_handler = __ib_qp_event_handler;
 	qp->registered_event_handler = attr->event_handler;
 	qp->port = attr->port_num;
@@ -1438,11 +1439,15 @@ void ib_qp_usecnt_inc(struct ib_qp *qp)
 		atomic_inc(&qp->srq->usecnt);
 	if (qp->rwq_ind_tbl)
 		atomic_inc(&qp->rwq_ind_tbl->usecnt);
+	if (qp->jkey)
+		atomic_inc(&qp->jkey->usecnt);
 }
 EXPORT_SYMBOL(ib_qp_usecnt_inc);
 
 void ib_qp_usecnt_dec(struct ib_qp *qp)
 {
+	if (qp->jkey)
+		atomic_dec(&qp->jkey->usecnt);
 	if (qp->rwq_ind_tbl)
 		atomic_dec(&qp->rwq_ind_tbl->usecnt);
 	if (qp->srq)
diff --git a/include/rdma/ib_verbs.h b/include/rdma/ib_verbs.h
index dcb895bcc642..4676102a74d0 100644
--- a/include/rdma/ib_verbs.h
+++ b/include/rdma/ib_verbs.h
@@ -1243,6 +1243,9 @@ enum ib_qp_create_flags {
  * callback to destroy the passed in QP.
  */
 
+struct ib_jkey;
+struct ib_qp_semantics;
+
 struct ib_qp_init_attr {
 	/* This callback occurs in workqueue context */
 	void                  (*event_handler)(struct ib_event *, void *);
@@ -1263,6 +1266,15 @@ struct ib_qp_init_attr {
 	u32			port_num;
 	struct ib_rwq_ind_table *rwq_ind_tbl;
 	u32			source_qpn;
+
+	/* The initiator ID this QP sends with, the caller's rank in its job.
+	 * UET lets the caller choose it; the JobID is what is trusted.
+	 */
+	u32			src_id;
+	/* the job this QP belongs to */
+	struct ib_jkey		*jkey;
+	/* what the caller asked the QP to guarantee, NULL if it didn't ask */
+	struct ib_qp_semantics	*qp_semantics;
 };
 
 struct ib_qp_open_attr {
@@ -2010,6 +2022,8 @@ struct ib_qp {
 	enum ib_qp_type		qp_type;
 	struct ib_rwq_ind_table *rwq_ind_tbl;
 	struct ib_qp_security  *qp_sec;
+	/* the job key this pair was created within, NULL if none */
+	struct ib_jkey	       *jkey;
 	u32			port;
 
 	bool			integrity_en;
@@ -2753,6 +2767,13 @@ struct ib_device_ops {
 			  struct ib_udata *udata);
 	int (*query_srq)(struct ib_srq *srq, struct ib_srq_attr *srq_attr);
 	int (*destroy_srq)(struct ib_srq *srq, struct ib_udata *udata);
+	/* For an RU QP, the core checks only that a jkey is of the PD; the
+	 * driver validates a source_qpn and the jkey's job for its transport.
+	 * qp_semantics is valid only during the call, and a plain ordering
+	 * bit in it comes with its RDMA_ and ATOMIC_ bits. A field it doesn't
+	 * select gets the driver's default, for usage_flags IMM_DATA_RQ if
+	 * the device reports it.
+	 */
 	int (*create_qp)(struct ib_qp *qp, struct ib_qp_init_attr *qp_init_attr,
 			 struct ib_udata *udata);
 	int (*modify_qp)(struct ib_qp *qp, struct ib_qp_attr *qp_attr,
diff --git a/include/uapi/rdma/ib_user_ioctl_cmds.h b/include/uapi/rdma/ib_user_ioctl_cmds.h
index 711bff330448..539919a70e75 100644
--- a/include/uapi/rdma/ib_user_ioctl_cmds.h
+++ b/include/uapi/rdma/ib_user_ioctl_cmds.h
@@ -184,6 +184,9 @@ enum uverbs_attrs_create_qp_cmd_attr_ids {
 	UVERBS_ATTR_CREATE_QP_BUF_UMEM,
 	UVERBS_ATTR_CREATE_QP_RQ_BUF_UMEM,
 	UVERBS_ATTR_CREATE_QP_SQ_BUF_UMEM,
+	UVERBS_ATTR_CREATE_QP_SRC_ID,
+	UVERBS_ATTR_CREATE_QP_SEMANTICS,
+	UVERBS_ATTR_CREATE_QP_JOB_KEY,
 	UVERBS_ATTR_CREATE_QP_ATTR,
 };
 
diff --git a/include/uapi/rdma/ib_user_ioctl_verbs.h b/include/uapi/rdma/ib_user_ioctl_verbs.h
index 260626160ba9..222f126ff22a 100644
--- a/include/uapi/rdma/ib_user_ioctl_verbs.h
+++ b/include/uapi/rdma/ib_user_ioctl_verbs.h
@@ -371,7 +371,10 @@ enum ib_uverbs_qp_msg_order {
 };
 
 /* How an RDMA write with immediate is received. The query reports every
- * mode the device supports. A send always consumes a posted receive.
+ * mode the device supports. A QP is created with at most one, and with
+ * neither it consumes a posted receive. A create that doesn't select
+ * usage_flags gets that mode if the device reports it, else the one it
+ * reports. A send always consumes one.
  */
 enum ib_uverbs_qp_usage_flags {
 	/* an RDMA write with immediate consumes a posted receive */

-- 
2.56.1

