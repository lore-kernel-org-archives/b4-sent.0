From: Andriy Kot <andriy.kot@cornelisnetworks.com>
Date: Wed, 23 Dec 2026 07:19:14 -0500
Subject: [PATCH] iommu/amd: Attach v2 paging domains to a device PASID
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261223-amd-v2-set-dev-pasid-v1-1-fc59c2acf03b@cornelisnetworks.com>
X-B4-Tracking: v=1; b=H4sIAEG8K2sC/yXMTQqDQAxA4atI1g04cVqkV5EuRhPbCP4wmQ4F8
 e5O2+W3eG8Hk6hicK92iJLVdF0K3KWC4RWWp6ByMVBNN0fUYJgZM6FJQpaMWzBl5ObqfKCxZe+
 hpFuUUT+/bff42979JEP6vuA4TtkAYkF4AAAA
X-Change-ID: 20261223-amd-v2-set-dev-pasid-d3514a2f8d44
To: "Joerg Roedel (AMD)" <joro@8bytes.org>, 
 Vasant Hegde <vasant.hegde@amd.com>, 
 Suravee Suthikulpanit <suravee.suthikulpanit@amd.com>, 
 Will Deacon <will@kernel.org>, Robin Murphy <robin.murphy@arm.com>
Cc: iommu@lists.linux.dev, linux-kernel@vger.kernel.org, 
 Jason Gunthorpe <jgg@ziepe.ca>, 
 Andriy Kot <andriy.kot@cornelisnetworks.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798028354; l=12730;
 i=andriy.kot@cornelisnetworks.com; s=default; h=from:subject:message-id;
 bh=GK5NoxP4OoC3XQda2AGDabK5p4YVUPXvwnbuLrq8wJU=;
 b=7i4Fl/GWOhHIHf0k/yRTro+5J41Eb6MxD/cLFLIFb/ytaWqNHFOGhfFEHEQhGJs30QP/n6reL
 pnQvPNSPXXfA+59haxUq3VjxyO2rs5boGC+RoNZZ+W7qAM/r8S/eA+s
X-Developer-Key: i=andriy.kot@cornelisnetworks.com; a=ed25519;
 pk=Cprp8OGaGsYLxyvpDTXPsiBJGMQx3c2De7PKi7lXVHM=
X-Endpoint-Received: by B4 Relay for andriy.kot@cornelisnetworks.com/default with auth_id=1977
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

amd_iommu_domain_alloc_paging_flags() already accepts
IOMMU_HWPT_ALLOC_PASID and configures the v2 x86_64 page table without
PT_FEAT_SIGN_EXTEND so the same table works for both PASID 0 and
non-zero PASIDs. However, amdv2_ops does not wire .set_dev_pasid,
causing iommu_attach_device_pasid() on a v2 paging domain to fail with
-EOPNOTSUPP in the IOMMU core.

Wire amdv2_ops.set_dev_pasid to amd_iommu_v2_set_dev_pasid() so drivers
using PASID-tagged DMA without ATS/PRI or targeting non-mm memory
(kernel buffers, GPU dma-buf BAR ranges) and iommufd can attach v2
paging domains to non-zero PASIDs on AMD-Vi, matching Intel VT-d and
ARM SMMU v3.

Specifically:
- Share set_dev_pasid() in pasid.c between iommu_sva_set_dev_pasid()
  and amd_iommu_v2_set_dev_pasid(), retrieving the v2 root via
  pt_iommu_x86_64_hw_info() and __sme_set() as in
  set_default_gcr3_entry().
- Preserve the old->type != IOMMU_DOMAIN_BLOCKED check so
  pci_dev_reset_iommu_done() restores PASIDs; replacing one attached
  domain with another remains -EOPNOTSUPP.
- Reference-count pdom->iommu_array on v2 paging PASID attach/detach
  so domain_flush_complete() waits for IOMMUs with PASID-only domains.
- Extend domain_flush_pages_v2() and __domain_flush_pages() to flush
  IOMMU TLB entries and ATS device IOTLBs for pdom->dev_data_list.
- Add WARN_ON checks for dev_data_list and iommu_array in
  amd_iommu_domain_free().

Signed-off-by: Andriy Kot <andriy.kot@cornelisnetworks.com>
---
Testing:
- Compile-tested drivers/iommu/amd/ with W=1 (0 warnings, 0 errors) on
  iommu/linux.git next (7.4.0-rc7) across CONFIG_IOMMUFD={y,n},
  CONFIG_AMD_IOMMU_IOMMUFD=y, and CONFIG_AMD_MEM_ENCRYPT=n.
- Boot-tested on a multi-IOMMU AMD EPYC system (CONFIG_PROVE_LOCKING=y,
  CONFIG_DEBUG_ATOMIC_SLEEP=y) under both iommu=pt (identity RID) and
  iommu.passthrough=0 (v2 DMA-FQ RID) with PASID+ATS+PRI endpoints across
  three separate AMD-Vi IOMMUs, exercising:
  * iommu_paging_domain_alloc_flags(IOMMU_HWPT_ALLOC_PASID) and
    iommu_attach_device_pasid()
  * iommu_map() / iommu_iova_to_phys() / iommu_unmap() /
    iommu_flush_iotlb_all()
  * multi-PASID and cross-IOMMU attachment to a single v2 domain
    (iommu_array refcounting and partial detach)
  * duplicate attach (-EBUSY)
  * pci_dev_reset_iommu_prepare() / pci_dev_reset_iommu_done()
    (old == IOMMU_DOMAIN_BLOCKED) followed by map/unmap
  * clean iommu_detach_device_pasid() and iommu_domain_free() with zero
    AMD-Vi events, WARN_ONs, or lockdep warnings.

Note on AI assistance (per Documentation/process/coding-assistants.rst):
An AI coding assistant helped rebase this change onto 7.4-rc7 and audit
locking/flush paths; the final patch was reviewed, built, and verified on
hardware before sign-off.
---
 drivers/iommu/amd/amd_iommu.h |  7 +++++
 drivers/iommu/amd/iommu.c     | 42 ++++++++++++++++++++-----
 drivers/iommu/amd/pasid.c     | 73 ++++++++++++++++++++++++++++++++-----------
 3 files changed, 95 insertions(+), 27 deletions(-)

diff --git a/drivers/iommu/amd/amd_iommu.h b/drivers/iommu/amd/amd_iommu.h
index 76cb2f99f9c8..9b59670ae643 100644
--- a/drivers/iommu/amd/amd_iommu.h
+++ b/drivers/iommu/amd/amd_iommu.h
@@ -57,6 +57,13 @@ struct protection_domain *protection_domain_alloc(void);
 struct iommu_domain *amd_iommu_domain_alloc_sva(struct device *dev,
 						struct mm_struct *mm);
 void amd_iommu_domain_free(struct iommu_domain *dom);
+int amd_iommu_pdom_attach_iommu(struct amd_iommu *iommu,
+				struct protection_domain *pdom);
+void amd_iommu_pdom_detach_iommu(struct amd_iommu *iommu,
+				 struct protection_domain *pdom);
+int amd_iommu_v2_set_dev_pasid(struct iommu_domain *domain,
+			       struct device *dev, ioasid_t pasid,
+			       struct iommu_domain *old);
 void amd_iommu_remove_dev_pasid(struct device *dev, ioasid_t pasid,
 				struct iommu_domain *domain);
 
diff --git a/drivers/iommu/amd/iommu.c b/drivers/iommu/amd/iommu.c
index 82217d28f12b..d812776b9ef1 100644
--- a/drivers/iommu/amd/iommu.c
+++ b/drivers/iommu/amd/iommu.c
@@ -1696,6 +1696,7 @@ static int device_flush_dte(struct iommu_dev_data *dev_data)
 static int domain_flush_pages_v2(struct protection_domain *pdom,
 				 u64 address, u64 last, u32 flags)
 {
+	struct pdom_dev_data *pdom_dev_data;
 	struct iommu_dev_data *dev_data;
 	struct iommu_cmd cmd;
 	int ret = 0;
@@ -1712,6 +1713,18 @@ static int domain_flush_pages_v2(struct protection_domain *pdom,
 		ret |= iommu_queue_command(iommu, &cmd);
 	}
 
+	for_each_pdom_dev_data(pdom_dev_data, pdom) {
+		struct amd_iommu *iommu =
+			get_amd_iommu_from_dev_data(pdom_dev_data->dev_data);
+		u16 domid = pdom_dev_data->dev_data->gcr3_info.domid;
+
+		build_inv_iommu_pages(&cmd, address, last, domid,
+				      pdom_dev_data->pasid,
+				      flags | CMD_INV_IOMMU_PAGES_GN_MASK);
+
+		ret |= iommu_queue_command(iommu, &cmd);
+	}
+
 	return ret;
 }
 
@@ -1757,6 +1770,7 @@ static int domain_flush_pages_v1(struct protection_domain *pdom,
 static void __domain_flush_pages(struct protection_domain *domain,
 				 u64 address, u64 last, u32 flags)
 {
+	struct pdom_dev_data *pdom_dev_data;
 	struct iommu_dev_data *dev_data;
 	int ret = 0;
 	ioasid_t pasid = IOMMU_NO_PASID;
@@ -1779,6 +1793,15 @@ static void __domain_flush_pages(struct protection_domain *domain,
 		ret |= device_flush_iotlb(dev_data, address, last, pasid, gn);
 	}
 
+	for_each_pdom_dev_data(pdom_dev_data, domain) {
+		dev_data = pdom_dev_data->dev_data;
+		if (!dev_data->ats_enabled)
+			continue;
+
+		ret |= device_flush_iotlb(dev_data, address, last,
+					  pdom_dev_data->pasid, gn);
+	}
+
 	WARN_ON(ret);
 }
 
@@ -2280,8 +2303,8 @@ static void clear_default_gcr3_entry(struct iommu_dev_data *dev_data)
 	update_gcr3(dev_data, 0, 0, false);
 }
 
-static int pdom_attach_iommu(struct amd_iommu *iommu,
-			     struct protection_domain *pdom)
+int amd_iommu_pdom_attach_iommu(struct amd_iommu *iommu,
+				struct protection_domain *pdom)
 {
 	struct pdom_iommu_info *pdom_iommu_info, *curr;
 	unsigned long flags;
@@ -2317,8 +2340,8 @@ static int pdom_attach_iommu(struct amd_iommu *iommu,
 	return ret;
 }
 
-static void pdom_detach_iommu(struct amd_iommu *iommu,
-			      struct protection_domain *pdom)
+void amd_iommu_pdom_detach_iommu(struct amd_iommu *iommu,
+				 struct protection_domain *pdom)
 {
 	struct pdom_iommu_info *pdom_iommu_info;
 	unsigned long flags;
@@ -2361,7 +2384,7 @@ static int attach_device(struct device *dev,
 	}
 
 	/* Do reference counting */
-	ret = pdom_attach_iommu(iommu, domain);
+	ret = amd_iommu_pdom_attach_iommu(iommu, domain);
 	if (ret)
 		goto out;
 
@@ -2375,13 +2398,13 @@ static int attach_device(struct device *dev,
 	if (pdom_is_v2_pgtbl_mode(domain)) {
 		ret = alloc_gcr3_table(dev_data, iommu);
 		if (ret) {
-			pdom_detach_iommu(iommu, domain);
+			amd_iommu_pdom_detach_iommu(iommu, domain);
 			goto out;
 		}
 
 		ret = set_default_gcr3_entry(dev_data, domain);
 		if (ret) {
-			pdom_detach_iommu(iommu, domain);
+			amd_iommu_pdom_detach_iommu(iommu, domain);
 			goto out;
 		}
 	}
@@ -2475,7 +2498,7 @@ static void detach_device(struct device *dev)
 	dev_data->domain = NULL;
 
 	/* decrease reference counters - needs to happen after the flushes */
-	pdom_detach_iommu(iommu, domain);
+	amd_iommu_pdom_detach_iommu(iommu, domain);
 
 out:
 	mutex_unlock(&dev_data->mutex);
@@ -2817,6 +2840,7 @@ static const struct iommu_domain_ops amdv2_ops = {
 	.flush_iotlb_all = amd_iommu_flush_iotlb_all,
 	.iotlb_sync = amd_iommu_iotlb_sync,
 	.attach_dev = amd_iommu_attach_device,
+	.set_dev_pasid = amd_iommu_v2_set_dev_pasid,
 	.free = amd_iommu_domain_free,
 	/*
 	 * Note the AMDv2 page table format does not support a Force Coherency
@@ -2964,6 +2988,8 @@ void amd_iommu_domain_free(struct iommu_domain *dom)
 	struct protection_domain *domain = to_pdomain(dom);
 
 	WARN_ON(!list_empty(&domain->dev_list));
+	WARN_ON(!list_empty(&domain->dev_data_list));
+	WARN_ON(!xa_empty(&domain->iommu_array));
 	pt_iommu_deinit(&domain->iommu);
 	amd_iommu_pdom_id_free(domain->id);
 	kfree(domain);
diff --git a/drivers/iommu/amd/pasid.c b/drivers/iommu/amd/pasid.c
index 6d126246d850..57f9f80ba6b6 100644
--- a/drivers/iommu/amd/pasid.c
+++ b/drivers/iommu/amd/pasid.c
@@ -39,7 +39,7 @@ static void remove_dev_pasid(struct pdom_dev_data *pdom_dev_data)
 }
 
 /* Clear PASID from device GCR3 table and remove pdom_dev_data from list */
-static void remove_pdom_dev_pasid(struct protection_domain *pdom,
+static bool remove_pdom_dev_pasid(struct protection_domain *pdom,
 				  struct device *dev, ioasid_t pasid)
 {
 	struct pdom_dev_data *pdom_dev_data;
@@ -51,9 +51,11 @@ static void remove_pdom_dev_pasid(struct protection_domain *pdom,
 		if (pdom_dev_data->dev_data == dev_data &&
 		    pdom_dev_data->pasid == pasid) {
 			remove_dev_pasid(pdom_dev_data);
-			break;
+			return true;
 		}
 	}
+
+	return false;
 }
 
 static void sva_arch_invalidate_secondary_tlbs(struct mmu_notifier *mn,
@@ -104,13 +106,13 @@ static const struct mmu_notifier_ops sva_mn = {
 	.release = sva_mn_release,
 };
 
-static int iommu_sva_set_dev_pasid(struct iommu_domain *domain,
-				   struct device *dev, ioasid_t pasid,
-				   struct iommu_domain *old)
+static int set_dev_pasid(struct protection_domain *pdom, struct device *dev,
+			 ioasid_t pasid, struct iommu_domain *old, u64 gcr3)
 {
 	struct pdom_dev_data *pdom_dev_data;
-	struct protection_domain *sva_pdom = to_pdomain(domain);
 	struct iommu_dev_data *dev_data = dev_iommu_priv_get(dev);
+	struct amd_iommu *iommu = get_amd_iommu_from_dev_data(dev_data);
+	bool v2_paging = pdom->pd_mode == PD_MODE_V2;
 	unsigned long flags;
 	int ret = -EINVAL;
 
@@ -138,41 +140,74 @@ static int iommu_sva_set_dev_pasid(struct iommu_domain *domain,
 	pdom_dev_data->pasid = pasid;
 	pdom_dev_data->dev_data = dev_data;
 
-	spin_lock_irqsave(&sva_pdom->lock, flags);
+	if (v2_paging) {
+		ret = amd_iommu_pdom_attach_iommu(iommu, pdom);
+		if (ret) {
+			kfree(pdom_dev_data);
+			return ret;
+		}
+	}
+
+	spin_lock_irqsave(&pdom->lock, flags);
 
 	/* Setup GCR3 table */
-	ret = amd_iommu_set_gcr3(dev_data, pasid,
-				 iommu_virt_to_phys(domain->mm->pgd));
+	ret = amd_iommu_set_gcr3(dev_data, pasid, gcr3);
 	if (ret) {
+		spin_unlock_irqrestore(&pdom->lock, flags);
+		if (v2_paging)
+			amd_iommu_pdom_detach_iommu(iommu, pdom);
 		kfree(pdom_dev_data);
-		goto out_unlock;
+		return ret;
 	}
 
-	list_add(&pdom_dev_data->list, &sva_pdom->dev_data_list);
+	list_add(&pdom_dev_data->list, &pdom->dev_data_list);
+	spin_unlock_irqrestore(&pdom->lock, flags);
+	return 0;
+}
 
-out_unlock:
-	spin_unlock_irqrestore(&sva_pdom->lock, flags);
-	return ret;
+static int iommu_sva_set_dev_pasid(struct iommu_domain *domain,
+				   struct device *dev, ioasid_t pasid,
+				   struct iommu_domain *old)
+{
+	return set_dev_pasid(to_pdomain(domain), dev, pasid, old,
+			     iommu_virt_to_phys(domain->mm->pgd));
+}
+
+int amd_iommu_v2_set_dev_pasid(struct iommu_domain *domain,
+			       struct device *dev, ioasid_t pasid,
+			       struct iommu_domain *old)
+{
+	struct protection_domain *pdom = to_pdomain(domain);
+	struct pt_iommu_x86_64_hw_info pt_info;
+
+	pt_iommu_x86_64_hw_info(&pdom->amdv2, &pt_info);
+	return set_dev_pasid(pdom, dev, pasid, old,
+			     __sme_set(pt_info.gcr3_pt));
 }
 
 void amd_iommu_remove_dev_pasid(struct device *dev, ioasid_t pasid,
 				struct iommu_domain *domain)
 {
-	struct protection_domain *sva_pdom;
+	struct protection_domain *pdom;
 	struct iommu_dev_data *dev_data = dev_iommu_priv_get(dev);
 	unsigned long flags;
+	bool removed;
 
 	if (!is_pasid_valid(dev_data, pasid))
 		return;
 
-	sva_pdom = to_pdomain(domain);
+	pdom = to_pdomain(domain);
 
-	spin_lock_irqsave(&sva_pdom->lock, flags);
+	spin_lock_irqsave(&pdom->lock, flags);
 
 	/* Remove PASID from dev_data_list */
-	remove_pdom_dev_pasid(sva_pdom, dev, pasid);
+	removed = remove_pdom_dev_pasid(pdom, dev, pasid);
 
-	spin_unlock_irqrestore(&sva_pdom->lock, flags);
+	spin_unlock_irqrestore(&pdom->lock, flags);
+
+	if (removed && pdom->pd_mode == PD_MODE_V2)
+		amd_iommu_pdom_detach_iommu(get_amd_iommu_from_dev_data(dev_data),
+					    pdom);
 
 	/*
 	 * Queued faults reference the attach handle, which the caller

---
base-commit: 3fa8ec2639bf27bab26120a2030f4bcd6073fd28
change-id: 20261223-amd-v2-set-dev-pasid-d3514a2f8d44

Best regards,
--  
Andriy Kot <andriy.kot@cornelisnetworks.com>

