From: Eric Davis <eric.davis@broadcom.com>
Date: Thu, 17 Dec 2026 10:49:10 -0800
Subject: [PATCH rdma-next v4 12/14] RDMA/core: extended memory registration
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261217-uet-ib-core-v4-12-e4e3e9075b44@broadcom.com>
References: <20261217-uet-ib-core-v4-0-e4e3e9075b44@broadcom.com>
In-Reply-To: <20261217-uet-ib-core-v4-0-e4e3e9075b44@broadcom.com>
To: Jason Gunthorpe <jgg@ziepe.ca>, Leon Romanovsky <leon@kernel.org>
Cc: Michael Margolin <mrgolin@amazon.com>, linux-rdma@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Eric Davis <eric.davis@broadcom.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797533358; l=15438;
 i=eric.davis@broadcom.com; s=20261014; h=from:subject:message-id;
 bh=7lUXPMUjXPJRg/EQvCMQ+B9d6GHrNbcsJwV+1hqnbz4=;
 b=5PLzHn5qrN+flwCJFpkSPdJcOTuA24OqG6fzMJsCLxnhz43dTW3X8bkhfmOGvPnAXVynk4BI8
 sftehvYJcr+CnZf8mjV6wxNmXFjtmtC0tyFzCe1/Ir757150JWbX70y
X-Developer-Key: i=eric.davis@broadcom.com; a=ed25519;
 pk=uy3oCTOYBipIPjryXGMynBmtPvbO6qN2FOrduzpiI4A=
X-Endpoint-Received: by B4 Relay for eric.davis@broadcom.com/20261014 with auth_id=1186
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Memory registration for an unconnected transport may take more than an
address and an access mask. A job to bind the region to, a key the caller
chose, or a region carved out of another. None of it fits the write()
command, so add a device method that takes the wider set of attributes
and reach it when the ioctl carries any of these new fields.

A region bound to a job holds a reference to its job key until it is
deregistered.

Core now records a region's address and length on the ioctl paths as the
write() command does, so QUERY_MR reports them for every driver and a
derived region can be checked against its parent. Keys wider than 32
bits are returned by the following patch.

Signed-off-by: Eric Davis <eric.davis@broadcom.com>
---
 drivers/infiniband/core/device.c              |   1 +
 drivers/infiniband/core/uverbs_cmd.c          |   6 +-
 drivers/infiniband/core/uverbs_std_types_mr.c | 191 +++++++++++++++++++++++++-
 drivers/infiniband/core/verbs.c               |   6 +
 include/rdma/ib_verbs.h                       |  36 +++++
 include/uapi/rdma/ib_user_ioctl_cmds.h        |   5 +
 include/uapi/rdma/ib_user_ioctl_verbs.h       |  10 ++
 7 files changed, 250 insertions(+), 5 deletions(-)

diff --git a/drivers/infiniband/core/device.c b/drivers/infiniband/core/device.c
index 7eb252098ad1..3569a8e4eb60 100644
--- a/drivers/infiniband/core/device.c
+++ b/drivers/infiniband/core/device.c
@@ -3037,6 +3037,7 @@ void ib_set_device_ops(struct ib_device *dev, const struct ib_device_ops *ops)
 	SET_DEVICE_OP(dev_ops, reg_dm_mr);
 	SET_DEVICE_OP(dev_ops, reg_user_mr);
 	SET_DEVICE_OP(dev_ops, reg_user_mr_dmabuf);
+	SET_DEVICE_OP(dev_ops, reg_user_mr_ex);
 	SET_DEVICE_OP(dev_ops, req_notify_cq);
 	SET_DEVICE_OP(dev_ops, rereg_user_mr);
 	SET_DEVICE_OP(dev_ops, resize_user_cq);
diff --git a/drivers/infiniband/core/uverbs_cmd.c b/drivers/infiniband/core/uverbs_cmd.c
index 09d421309bf1..8d2cae3ece4d 100644
--- a/drivers/infiniband/core/uverbs_cmd.c
+++ b/drivers/infiniband/core/uverbs_cmd.c
@@ -795,7 +795,11 @@ static int ib_uverbs_rereg_mr(struct uverbs_attr_bundle *attrs)
 
 	mr = uobj->object;
 
-	if (mr->dm) {
+	/* A region bound to a job or to another region can't be re-registered,
+	 * so those bindings can't be lost or bypassed. Userspace deregisters
+	 * it and registers it again instead.
+	 */
+	if (mr->dm || mr->jkey || mr->parent || atomic_read(&mr->usecnt)) {
 		ret = -EINVAL;
 		goto put_uobjs;
 	}
diff --git a/drivers/infiniband/core/uverbs_std_types_mr.c b/drivers/infiniband/core/uverbs_std_types_mr.c
index ce6c9aaea95d..265e74dc4d28 100644
--- a/drivers/infiniband/core/uverbs_std_types_mr.c
+++ b/drivers/infiniband/core/uverbs_std_types_mr.c
@@ -40,8 +40,13 @@ static int uverbs_free_mr(struct ib_uobject *uobject,
 			  enum rdma_remove_reason why,
 			  struct uverbs_attr_bundle *attrs)
 {
-	return ib_dereg_mr_user((struct ib_mr *)uobject->object,
-				&attrs->driver_udata);
+	struct ib_mr *mr = uobject->object;
+
+	/* regions derived from this one still use it */
+	if (atomic_read(&mr->usecnt))
+		return -EBUSY;
+
+	return ib_dereg_mr_user(mr, &attrs->driver_udata);
 }
 
 static int UVERBS_HANDLER(UVERBS_METHOD_ADVISE_MR)(
@@ -246,6 +251,11 @@ static int UVERBS_HANDLER(UVERBS_METHOD_REG_DMABUF_MR)(
 	mr->device = pd->device;
 	mr->pd = pd;
 	mr->type = IB_MR_TYPE_USER;
+	/* as the write() command does, and a derived region is checked
+	 * against them
+	 */
+	mr->iova = iova;
+	mr->length = length;
 	mr->uobject = uobj;
 	atomic_inc(&pd->usecnt);
 
@@ -266,6 +276,119 @@ static int UVERBS_HANDLER(UVERBS_METHOD_REG_DMABUF_MR)(
 	return ret;
 }
 
+/* Attributes that an extended MR registration uses. */
+static const u16 reg_mr_ext_attrs[] = {
+	UVERBS_ATTR_REG_MR_FLAGS,
+	UVERBS_ATTR_REG_MR_JKEY_HANDLE,
+	UVERBS_ATTR_REG_MR_PARENT_MR_HANDLE,
+	UVERBS_ATTR_REG_MR_DERIVE_CNT,
+	UVERBS_ATTR_REG_MR_REQ_RKEY64,
+};
+
+static bool reg_mr_has_ext_attrs(struct uverbs_attr_bundle *attrs)
+{
+	unsigned int i;
+
+	for (i = 0; i < ARRAY_SIZE(reg_mr_ext_attrs); i++)
+		if (uverbs_attr_is_valid(attrs, reg_mr_ext_attrs[i]))
+			return true;
+
+	return false;
+}
+
+static int reg_mr_ex_attr(struct uverbs_attr_bundle *attrs, struct ib_pd *pd,
+			  struct ib_mr_ex_attr *ex)
+{
+	u64 caps = pd->device->attrs.device_cap_flags;
+	int ret;
+
+	ret = uverbs_get_flags32(&ex->flags, attrs, UVERBS_ATTR_REG_MR_FLAGS,
+				 (IB_UVERBS_REG_MR_USER_RKEY |
+				  IB_UVERBS_REG_MR_IDEMPOTENT_SAFE));
+	if (ret)
+		return ret;
+
+	if (uverbs_attr_is_valid(attrs, UVERBS_ATTR_REG_MR_JKEY_HANDLE)) {
+		struct ib_jkey *jkey = uverbs_attr_get_obj(
+			attrs, UVERBS_ATTR_REG_MR_JKEY_HANDLE);
+
+		if (IS_ERR(jkey))
+			return PTR_ERR(jkey);
+
+		/* a key acts within the PD it was made on */
+		if (jkey->pd != pd)
+			return -EINVAL;
+
+		if (!(caps & (IB_DEVICE_MR_JOB_RESTRICTED |
+			      IB_DEVICE_MR_QP_JOB_RESTRICTED)))
+			return -EOPNOTSUPP;
+
+		ex->jkey = jkey;
+	}
+
+	/* a region carved out of another, execute the range check */
+	if (uverbs_attr_is_valid(attrs, UVERBS_ATTR_REG_MR_PARENT_MR_HANDLE)) {
+		struct ib_mr *parent = uverbs_attr_get_obj(
+			attrs, UVERBS_ATTR_REG_MR_PARENT_MR_HANDLE);
+
+		if (IS_ERR(parent))
+			return PTR_ERR(parent);
+
+		if (parent->pd != pd || parent->type != IB_MR_TYPE_USER)
+			return -EINVAL;
+
+		/* a window stays within its parent's job */
+		if (parent->jkey &&
+		    (!ex->jkey || ex->jkey->job != parent->jkey->job))
+			return -EINVAL;
+
+		if ((ex->iova < parent->iova) ||
+		    (ex->length > parent->length) ||
+		    ((ex->iova - parent->iova) >
+		     (parent->length - ex->length)))
+			return -EINVAL;
+
+		ex->parent_mr = parent;
+	}
+
+	if (uverbs_attr_is_valid(attrs, UVERBS_ATTR_REG_MR_DERIVE_CNT)) {
+		ret = uverbs_copy_from(&ex->derive_cnt, attrs,
+				       UVERBS_ATTR_REG_MR_DERIVE_CNT);
+		if (ret)
+			return ret;
+	}
+
+	if (ex->flags & IB_UVERBS_REG_MR_USER_RKEY) {
+		if (!(caps & IB_DEVICE_USER_RKEY))
+			return -EOPNOTSUPP;
+
+		ret = uverbs_copy_from(&ex->req_rkey64, attrs,
+				       UVERBS_ATTR_REG_MR_REQ_RKEY64);
+		if (ret)
+			return ret;
+
+		/* zero names no key, so it can't be one */
+		if (!ex->req_rkey64)
+			return -EINVAL;
+
+		if (ex->req_rkey64 > U32_MAX && !(caps & IB_DEVICE_KEY64))
+			return -EOPNOTSUPP;
+	} else if (uverbs_attr_is_valid(attrs,
+					UVERBS_ATTR_REG_MR_REQ_RKEY64)) {
+		/* a key with no flag to say it is the caller's */
+		return -EINVAL;
+	}
+
+	/* Idempotent-safe is a property of the key so it can only be asked
+	 * for on a key the caller chose.
+	 */
+	if ((ex->flags & IB_UVERBS_REG_MR_IDEMPOTENT_SAFE) &&
+	    !(ex->flags & IB_UVERBS_REG_MR_USER_RKEY))
+		return -EINVAL;
+
+	return 0;
+}
+
 static int UVERBS_HANDLER(UVERBS_METHOD_REG_MR)(
 	struct uverbs_attr_bundle *attrs)
 {
@@ -276,10 +399,12 @@ static int UVERBS_HANDLER(UVERBS_METHOD_REG_MR)(
 	u32 valid_access_flags = IB_ACCESS_SUPPORTED;
 	u64 length, iova, fd_offset = 0, addr = 0;
 	struct ib_device *ib_dev = pd->device;
+	struct ib_mr_ex_attr ex = { .fd = -1 };
 	struct ib_dmah *dmah = NULL;
 	bool has_fd_offset = false;
 	bool has_addr = false;
 	bool has_fd = false;
+	bool has_ext;
 	u32 access_flags;
 	struct ib_mr *mr;
 	int fd;
@@ -293,6 +418,10 @@ static int UVERBS_HANDLER(UVERBS_METHOD_REG_MR)(
 	if (ret)
 		return ret;
 
+	has_ext = reg_mr_has_ext_attrs(attrs);
+	if (has_ext && !ib_dev->ops.reg_user_mr_ex)
+		return -EOPNOTSUPP;
+
 	if (uverbs_attr_is_valid(attrs, UVERBS_ATTR_REG_MR_ADDR)) {
 		ret = uverbs_copy_from(&addr, attrs,
 				       UVERBS_ATTR_REG_MR_ADDR);
@@ -318,7 +447,8 @@ static int UVERBS_HANDLER(UVERBS_METHOD_REG_MR)(
 	}
 
 	if (has_fd) {
-		if (!ib_dev->ops.reg_user_mr_dmabuf)
+		/* an extended registration hands the fd to reg_user_mr_ex */
+		if (!has_ext && !ib_dev->ops.reg_user_mr_dmabuf)
 			return -EOPNOTSUPP;
 
 		/* FD requires offset and can't come with addr */
@@ -358,7 +488,27 @@ static int UVERBS_HANDLER(UVERBS_METHOD_REG_MR)(
 	if (ret)
 		return ret;
 
-	if (has_fd)
+	if (has_ext) {
+		ex.addr = addr;
+		ex.length = length;
+		ex.iova = iova;
+		ex.access_flags = access_flags;
+		ex.dmah = dmah;
+		if (has_fd) {
+			/* -1 already names host memory to the driver */
+			if (fd < 0)
+				return -EBADF;
+			ex.fd = fd;
+			ex.fd_offset = fd_offset;
+		}
+
+		ret = reg_mr_ex_attr(attrs, pd, &ex);
+		if (ret)
+			return ret;
+
+		mr = pd->device->ops.reg_user_mr_ex(pd, &ex,
+						    &attrs->driver_udata);
+	} else if (has_fd)
 		mr = pd->device->ops.reg_user_mr_dmabuf(pd, fd_offset, length,
 							iova, fd, access_flags,
 							dmah, attrs);
@@ -373,12 +523,28 @@ static int UVERBS_HANDLER(UVERBS_METHOD_REG_MR)(
 	mr->device = pd->device;
 	mr->pd = pd;
 	mr->type = IB_MR_TYPE_USER;
+	/* as the write() command does, and a derived region is checked
+	 * against them
+	 */
+	mr->iova = iova;
+	mr->length = length;
 	mr->uobject = uobj;
 	atomic_inc(&pd->usecnt);
 	if (dmah) {
 		mr->dmah = dmah;
 		atomic_inc(&dmah->usecnt);
 	}
+
+	/* hold a reference to the job key, deregistration will drop it */
+	mr->jkey = ex.jkey;
+	if (ex.jkey)
+		atomic_inc(&ex.jkey->usecnt);
+
+	/* and to the region this one was derived from */
+	mr->parent = ex.parent_mr;
+	if (ex.parent_mr)
+		atomic_inc(&ex.parent_mr->usecnt);
+
 	rdma_restrack_new(&mr->res, RDMA_RESTRACK_MR);
 	rdma_restrack_set_name(&mr->res, NULL);
 	rdma_restrack_add(&mr->res);
@@ -529,6 +695,23 @@ DECLARE_UVERBS_NAMED_METHOD(
 	UVERBS_ATTR_PTR_OUT(UVERBS_ATTR_REG_MR_RESP_RKEY,
 			    UVERBS_ATTR_TYPE(u32),
 			    UA_MANDATORY),
+	UVERBS_ATTR_FLAGS_IN(UVERBS_ATTR_REG_MR_FLAGS,
+			     enum ib_uverbs_reg_mr_flags,
+			     UA_OPTIONAL),
+	UVERBS_ATTR_IDR(UVERBS_ATTR_REG_MR_JKEY_HANDLE,
+			UVERBS_OBJECT_JKEY,
+			UVERBS_ACCESS_READ,
+			UA_OPTIONAL),
+	UVERBS_ATTR_IDR(UVERBS_ATTR_REG_MR_PARENT_MR_HANDLE,
+			UVERBS_OBJECT_MR,
+			UVERBS_ACCESS_READ,
+			UA_OPTIONAL),
+	UVERBS_ATTR_PTR_IN(UVERBS_ATTR_REG_MR_DERIVE_CNT,
+			   UVERBS_ATTR_TYPE(u32),
+			   UA_OPTIONAL),
+	UVERBS_ATTR_PTR_IN(UVERBS_ATTR_REG_MR_REQ_RKEY64,
+			   UVERBS_ATTR_TYPE(u64),
+			   UA_OPTIONAL),
 	UVERBS_ATTR_UHW());
 
 DECLARE_UVERBS_NAMED_METHOD_DESTROY(
diff --git a/drivers/infiniband/core/verbs.c b/drivers/infiniband/core/verbs.c
index b74fa9049403..d7957f095eb5 100644
--- a/drivers/infiniband/core/verbs.c
+++ b/drivers/infiniband/core/verbs.c
@@ -2393,6 +2393,8 @@ int ib_dereg_mr_user(struct ib_mr *mr, struct ib_udata *udata)
 	struct ib_pd *pd = mr->pd;
 	struct ib_dm *dm = mr->dm;
 	struct ib_dmah *dmah = mr->dmah;
+	struct ib_jkey *jkey = mr->jkey;
+	struct ib_mr *parent = mr->parent;
 	struct ib_sig_attrs *sig_attrs = mr->sig_attrs;
 	int ret;
 
@@ -2405,6 +2407,10 @@ int ib_dereg_mr_user(struct ib_mr *mr, struct ib_udata *udata)
 			atomic_dec(&dm->usecnt);
 		if (dmah)
 			atomic_dec(&dmah->usecnt);
+		if (jkey)
+			atomic_dec(&jkey->usecnt);
+		if (parent)
+			atomic_dec(&parent->usecnt);
 		kfree(sig_attrs);
 	}
 
diff --git a/include/rdma/ib_verbs.h b/include/rdma/ib_verbs.h
index 4676102a74d0..6f664c28b8ae 100644
--- a/include/rdma/ib_verbs.h
+++ b/include/rdma/ib_verbs.h
@@ -2085,6 +2085,13 @@ struct ib_mr {
 		struct list_head	qp_entry;	/* FR */
 	};
 
+	/* the job this region is restricted to, NULL if it is unrestricted */
+	struct ib_jkey	  *jkey;
+	/* the region this one was derived from, NULL if registered fresh */
+	struct ib_mr	  *parent;
+	/* regions derived from this one that are still registered */
+	atomic_t	   usecnt;
+
 	struct ib_dm      *dm;
 	struct ib_sig_attrs *sig_attrs; /* only for IB_MR_TYPE_INTEGRITY MRs */
 	struct ib_dmah *dmah;
@@ -2099,6 +2106,28 @@ struct ib_mr {
 	struct rdma_restrack_entry res;
 };
 
+struct ib_mr_ex_attr {
+	u64			addr;
+	u64			length;
+	u64			iova;
+	u32			access_flags;	/* enum ib_access_flags */
+	u32			flags;		/* enum ib_uverbs_reg_mr_flags */
+	int			fd;		/* -1 = host memory addr */
+	u64			fd_offset;
+	struct ib_dmah		*dmah;
+	/* bind the region to a job, NULL leaves it unrestricted */
+	struct ib_jkey		*jkey;
+	/* carve/derive the region out of this one, NULL registers fresh. The
+	 * driver refuses a region outside the parent's memory, or with access
+	 * the parent lacks.
+	 */
+	struct ib_mr		*parent_mr;
+	/* how many regions the user expects to derive from this one */
+	u32			derive_cnt;
+	/* the key the user chose, valid with IB_UVERBS_REG_MR_USER_RKEY */
+	u64			req_rkey64;
+};
+
 struct ib_mw {
 	struct ib_device	*device;
 	struct ib_pd		*pd;
@@ -2810,6 +2839,10 @@ struct ib_device_ops {
 	int (*query_comp_cntr_caps)(struct ib_device *dev,
 				    struct ib_comp_cntr_caps *caps,
 				    struct uverbs_attr_bundle *attrs);
+	/* Every op that returns an ib_mr, reg_dm_mr included, returns it
+	 * zeroed. Core sets only the fields a registration uses and reads
+	 * the rest, such as dmah and jkey, back on deregistration.
+	 */
 	struct ib_mr *(*get_dma_mr)(struct ib_pd *pd, int mr_access_flags);
 	struct ib_mr *(*reg_user_mr)(struct ib_pd *pd, u64 start, u64 length,
 				     u64 virt_addr, int mr_access_flags,
@@ -2824,6 +2857,9 @@ struct ib_device_ops {
 				       u64 length, u64 virt_addr,
 				       int mr_access_flags, struct ib_pd *pd,
 				       struct ib_udata *udata);
+	struct ib_mr *(*reg_user_mr_ex)(struct ib_pd *pd,
+					struct ib_mr_ex_attr *attr,
+					struct ib_udata *udata);
 	int (*dereg_mr)(struct ib_mr *mr, struct ib_udata *udata);
 	/* Report what a QP of the type guarantees, setting comp_mask for each
 	 * field filled in. Called in process context and may sleep. The core
diff --git a/include/uapi/rdma/ib_user_ioctl_cmds.h b/include/uapi/rdma/ib_user_ioctl_cmds.h
index 539919a70e75..0b3a8d5b63da 100644
--- a/include/uapi/rdma/ib_user_ioctl_cmds.h
+++ b/include/uapi/rdma/ib_user_ioctl_cmds.h
@@ -374,6 +374,11 @@ enum uverbs_attrs_reg_mr_cmd_attr_ids {
 	UVERBS_ATTR_REG_MR_FD_OFFSET,
 	UVERBS_ATTR_REG_MR_RESP_LKEY,
 	UVERBS_ATTR_REG_MR_RESP_RKEY,
+	UVERBS_ATTR_REG_MR_FLAGS,
+	UVERBS_ATTR_REG_MR_JKEY_HANDLE,
+	UVERBS_ATTR_REG_MR_PARENT_MR_HANDLE,
+	UVERBS_ATTR_REG_MR_DERIVE_CNT,
+	UVERBS_ATTR_REG_MR_REQ_RKEY64,
 };
 
 enum uverbs_attrs_create_counters_cmd_attr_ids {
diff --git a/include/uapi/rdma/ib_user_ioctl_verbs.h b/include/uapi/rdma/ib_user_ioctl_verbs.h
index 222f126ff22a..d0011f05382f 100644
--- a/include/uapi/rdma/ib_user_ioctl_verbs.h
+++ b/include/uapi/rdma/ib_user_ioctl_verbs.h
@@ -305,6 +305,16 @@ struct ib_uverbs_buffer_desc {
 	__aligned_u64 length;
 };
 
+/* Extended memory registration, for devices whose memory keys are 64 bits
+ * wide and may be bound to a job. See UVERBS_ATTR_REG_MR_FLAGS.
+ */
+enum ib_uverbs_reg_mr_flags {
+	/* REQ_RKEY64 carries the key, rather than the device assigning one */
+	IB_UVERBS_REG_MR_USER_RKEY		= 1 << 0,
+	/* the region tolerates a replayed idempotent operation */
+	IB_UVERBS_REG_MR_IDEMPOTENT_SAFE	= 1 << 1,
+};
+
 /* A UET reliable unconnected queue pair number uses all 32 bits:
  *
  *	[ absolute 1b | reserved 7b | resource index 12b | PIDonFEP 12b ]

-- 
2.56.1

