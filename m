From: Jialin Yang <zeshimengxin71453@gmail.com>
To: Srinivas Kandagatla <srini@kernel.org>, 
 Greg Kroah-Hartman <gregkh@linuxfoundation.org>, 
 linux-arm-msm@vger.kernel.org, dri-devel@lists.freedesktop.org, 
 linux-kernel@vger.kernel.org
Cc: Ekansh Gupta <ekansh.gupta@oss.qualcomm.com>, 
 Arnd Bergmann <arnd@arndb.de>, Jianping Li <jianping.li@oss.qualcomm.com>, 
 Jialin Yang <zeshimengxin71453@gmail.com>, stable@vger.kernel.org
Subject: [PATCH v2 1/2] misc: fastrpc: allocate reserved DMA pool before
 SCM assign
Date: Fri, 18 Dec 2026 18:21:19 +0800
Message-Id: <20261218-fastrpc-reusable-cma-v2-1-e7a1a8d46eef@gmail.com>
In-Reply-To: <20261218-fastrpc-reusable-cma-v2-0-e7a1a8d46eef@gmail.com>
References: <20261218-fastrpc-reusable-cma-v2-0-e7a1a8d46eef@gmail.com>
X-Mailer: b4 0.16.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
MIME-Version: 1.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797589278; l=10126;
 i=zeshimengxin71453@gmail.com; s=20261218; h=from:subject:message-id;
 bh=Eh6rR5tD/Z9jhBfEWMzi42fxVGe9/75Pr1CE+zxba+8=;
 b=k4Uqvk6G4XzVTRf+gnqv7RMBGuCJG3RgBhq8OpaopFe2cypwvqnRs+q/bNZQ/DUctmWumVVH9
 d0+P81KPfjPCttCAco/FQTQwi8Qlb2NsruH1+rARFBFuGbR/VDyHrjr
X-Developer-Key: i=zeshimengxin71453@gmail.com; a=ed25519;
 pk=xGA/zC6CKBm/ULj4hGbl9eLGeKlmdx5kfHaEtEOCjVI=
X-Endpoint-Received: by B4 Relay for zeshimengxin71453@gmail.com/20261218 with auth_id=1923
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Since commit 9e47ad9c562e ("misc: fastrpc: Allocate entire reserved
memory for Audio PD in probe"), fastrpc assigns the reserved-memory
region to the DSP at probe time without allocating it from the device's
DMA pool.  For a reusable shared-dma-pool region, the pages remain free
in the buddy allocator as MIGRATE_CMA while ownership has already been
transferred to the DSP.  The HLOS can then allocate, migrate or map
those pages through CMA, dma-heap or page migration and touch
XPU-protected memory, which hangs the CPU.

If the region is backed by a DMA pool, allocate the entire region with
dma_alloc_attrs(..., DMA_ATTR_NO_KERNEL_MAPPING) before calling
qcom_scm_assign_mem(), and verify that the returned DMA address matches
the reserved-memory range.  Cache the region and its DMA cookie only
after the SCM assignment succeeds, and free them on probe errors and on
remove after returning the region to the HLOS.

The probe derives whether the region is backed by a DMA pool from the
return value of devm_of_reserved_mem_device_init(), avoiding #ifdefs on
conditionally compiled struct device fields: plain no-map regions or
kernels without the DMA pool allocators fail initialization and keep the
previous handling.  Set the DMA mask and initialize the channel lock
before the reserved-memory init so a coherent pool is validated against
the real mask and the release path can use the lock.  Keep the
devres-managed reserved-memory lifetime instead of calling
of_reserved_mem_device_release() manually.

Fixes: 9e47ad9c562e ("misc: fastrpc: Allocate entire reserved memory for Audio PD in probe")
Cc: stable@vger.kernel.org
Signed-off-by: Jialin Yang <zeshimengxin71453@gmail.com>
---
Changes in v2:
- Removed the new bool and all #ifdef guards; added only
  remote_heap_cookie after remote_heap_size.
- Derive has_dma_pool from devm_of_reserved_mem_device_init(), cache the
  region only after qcom_scm_assign_mem() succeeds, and free the cookie
  if SCM assignment fails.
- Kept the Fixes tag on a single unbroken line; v1:
  https://lore.kernel.org/r/CAJ5MVFLC4jO_y3jLg2GEfLiUfBrrajr1hdxc_zKnzdx+v8UNPA@mail.gmail.com/

 drivers/misc/fastrpc.c | 164 +++++++++++++++++++++++++++++++----------
 1 file changed, 126 insertions(+), 38 deletions(-)

diff --git a/drivers/misc/fastrpc.c b/drivers/misc/fastrpc.c
index ca5af64..65ab9b8 100644
--- a/drivers/misc/fastrpc.c
+++ b/drivers/misc/fastrpc.c
@@ -324,6 +324,7 @@ struct fastrpc_channel_ctx {
 	/* Audio PD reserved remote heap region */
 	phys_addr_t remote_heap_addr;
 	u64 remote_heap_size;
+	void *remote_heap_cookie;
 	u32 dsp_attributes[FASTRPC_MAX_DSP_ATTRIBUTES];
 	struct fastrpc_device *secure_fdevice;
 	struct fastrpc_device *fdevice;
@@ -2625,11 +2626,63 @@ static const struct of_device_id fastrpc_poll_supported_machines[] __maybe_unuse
 	{},
 };
 
+static void fastrpc_release_reserved_mem(struct fastrpc_channel_ctx *cctx,
+					 struct device *rdev)
+{
+	unsigned long flags;
+	void *cookie;
+	phys_addr_t addr;
+	u64 size;
+
+	spin_lock_irqsave(&cctx->lock, flags);
+	addr = cctx->remote_heap_addr;
+	size = cctx->remote_heap_size;
+	cookie = cctx->remote_heap_cookie;
+	cctx->remote_heap_addr = 0;
+	cctx->remote_heap_size = 0;
+	cctx->remote_heap_cookie = NULL;
+	spin_unlock_irqrestore(&cctx->lock, flags);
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
+	if (cookie)
+		dma_free_attrs(rdev, size, cookie, addr,
+			       DMA_ATTR_NO_KERNEL_MAPPING);
+}
+
 static int fastrpc_init_reserved_mem(struct fastrpc_channel_ctx *cctx,
-				     struct device *rdev, u32 domain_id)
+				     struct device *rdev, u32 domain_id,
+				     bool has_dma_pool)
 {
 	struct resource res;
 	u64 src_perms;
+	void *cookie = NULL;
 	int err;
 
 	/* Only SDSP and ADSP domains use a reserved remote heap region */
@@ -2647,21 +2700,58 @@ static int fastrpc_init_reserved_mem(struct fastrpc_channel_ctx *cctx,
 	}
 
 	/*
-	 * Audio PD (ADSP) is a static PD: cache the region so its lifetime
-	 * is tied to the rpmsg channel instead of being controlled by
-	 * userspace.
+	 * If the region is backed by a DMA pool, allocate it before assigning
+	 * it to remote processors. Reusable CMA pages are still in the buddy
+	 * allocator as MIGRATE_CMA until allocated, so assigning them to
+	 * another VMID while they remain allocatable lets the HLOS touch
+	 * memory owned by the DSP and hangs the CPU.
 	 */
-	if (domain_id == ADSP_DOMAIN_ID) {
-		cctx->remote_heap_addr = res.start;
-		cctx->remote_heap_size = resource_size(&res);
+	if (has_dma_pool) {
+		dma_addr_t dma_addr;
+
+		cookie = dma_alloc_attrs(rdev, resource_size(&res), &dma_addr,
+					 GFP_KERNEL,
+					 DMA_ATTR_NO_KERNEL_MAPPING);
+		if (!cookie) {
+			dev_err(rdev, "failed to allocate reserved heap %pR\n",
+				&res);
+			return -ENOMEM;
+		}
+
+		if (dma_addr != res.start) {
+			dev_err(rdev,
+				"reserved heap allocated at %pad, expected %pa\n",
+				&dma_addr, &res.start);
+			dma_free_attrs(rdev, resource_size(&res), cookie,
+				       dma_addr, DMA_ATTR_NO_KERNEL_MAPPING);
+			return -ENOMEM;
+		}
 	}
 
-	if (!cctx->vmcount)
-		return 0;
+	if (cctx->vmcount) {
+		src_perms = BIT(QCOM_SCM_VMID_HLOS);
+		err = qcom_scm_assign_mem(res.start, resource_size(&res),
+					  &src_perms, cctx->vmperms,
+					  cctx->vmcount);
+		if (err) {
+			if (cookie)
+				dma_free_attrs(rdev, resource_size(&res),
+					       cookie, res.start,
+					       DMA_ATTR_NO_KERNEL_MAPPING);
+			return err;
+		}
+	}
+
+	/*
+	 * Cache the region so its lifetime is tied to the rpmsg channel
+	 * instead of being controlled by userspace. Both ADSP and SDSP
+	 * regions are cached for teardown.
+	 */
+	cctx->remote_heap_addr = res.start;
+	cctx->remote_heap_size = resource_size(&res);
+	cctx->remote_heap_cookie = cookie;
 
-	src_perms = BIT(QCOM_SCM_VMID_HLOS);
-	return qcom_scm_assign_mem(res.start, resource_size(&res), &src_perms,
-				  cctx->vmperms, cctx->vmcount);
+	return 0;
 }
 
 static void fastrpc_notify_users(struct fastrpc_user *user)
@@ -2693,6 +2783,7 @@ static int fastrpc_rpmsg_probe(struct rpmsg_device *rpdev)
 	int i, err, domain_id = -1, vmcount;
 	const char *domain;
 	bool secure_dsp;
+	bool has_dma_pool;
 	unsigned int vmids[FASTRPC_MAX_VMIDS];
 	const struct fastrpc_soc_data *soc_data;
 	struct fastrpc_user *user;
@@ -2713,9 +2804,6 @@ static int fastrpc_rpmsg_probe(struct rpmsg_device *rpdev)
 		return -EINVAL;
 	}
 
-	if (devm_of_reserved_mem_device_init(rdev))
-		dev_dbg(rdev, "no reserved DMA memory for FASTRPC\n");
-
 	vmcount = of_property_read_variable_u32_array(rdev->of_node,
 				"qcom,vmids", &vmids[0], 0, FASTRPC_MAX_VMIDS);
 	if (vmcount < 0)
@@ -2727,6 +2815,22 @@ static int fastrpc_rpmsg_probe(struct rpmsg_device *rpdev)
 	if (!data)
 		return -ENOMEM;
 
+	rdev->dma_mask = &data->dma_mask;
+	dma_set_mask_and_coherent(rdev, DMA_BIT_MASK(32));
+	spin_lock_init(&data->lock);
+
+	err = devm_of_reserved_mem_device_init(rdev);
+	if (err)
+		dev_dbg(rdev, "no reserved DMA memory for FASTRPC\n");
+
+	/*
+	 * A successful init means the region has usable reserved-memory
+	 * DMA pool ops; no-map or unsupported regions fail with an error.
+	 * A disabled memory-region is rejected later when looking up the
+	 * resource.
+	 */
+	has_dma_pool = !err;
+
 	if (vmcount) {
 		data->vmcount = vmcount;
 		for (i = 0; i < data->vmcount; i++) {
@@ -2735,7 +2839,7 @@ static int fastrpc_rpmsg_probe(struct rpmsg_device *rpdev)
 		}
 	}
 
-	err = fastrpc_init_reserved_mem(data, rdev, domain_id);
+	err = fastrpc_init_reserved_mem(data, rdev, domain_id, has_dma_pool);
 	if (err)
 		goto err_free_data;
 
@@ -2748,10 +2852,7 @@ static int fastrpc_rpmsg_probe(struct rpmsg_device *rpdev)
 	kref_init(&data->refcount);
 	atomic_set(&data->ctx_seq, 0);
 
-	rdev->dma_mask = &data->dma_mask;
-	dma_set_mask_and_coherent(rdev, DMA_BIT_MASK(32));
 	INIT_LIST_HEAD(&data->users);
-	spin_lock_init(&data->lock);
 	idr_init(&data->ctx_idr);
 	data->domain_id = domain_id;
 	data->rpdev = rpdev;
@@ -2809,10 +2910,15 @@ err_depopulate:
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
@@ -2836,25 +2942,7 @@ static void fastrpc_rpmsg_remove(struct rpmsg_device *rpdev)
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


