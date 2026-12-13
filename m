From: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
Date: Sun, 13 Dec 2026 14:04:12 +0530
Subject: [PATCH 4/4] iommu/mediatek: Add MT6983 support
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-aries-iommu-v1-4-707362ad3b10@yahoo.com>
References: <20261213-aries-iommu-v1-0-707362ad3b10@yahoo.com>
In-Reply-To: <20261213-aries-iommu-v1-0-707362ad3b10@yahoo.com>
To: Yong Wu <yong.wu@mediatek.com>, Krzysztof Kozlowski <krzk@kernel.org>, 
 Rob Herring <robh@kernel.org>, Conor Dooley <conor+dt@kernel.org>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 "Joerg Roedel (AMD)" <joro@8bytes.org>, Will Deacon <will@kernel.org>, 
 Robin Murphy <robin.murphy@arm.com>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>
Cc: linux-mediatek@lists.infradead.org, linux-kernel@vger.kernel.org, 
 devicetree@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 iommu@lists.linux.dev, phone-devel@vger.kernel.org, 
 Venkat Yadlapati <venkat.yadlapati@yahoo.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797150849; l=20936;
 i=venkat.yadlapati@yahoo.com; s=20261023; h=from:subject:message-id;
 bh=NZzFmesIiPHMYM4NJpX8LyUmo2GCw/lcXLDrsfchesk=;
 b=lvRe7Y/9ij+BFOr0tLomvp3m1ptIHFMYrCQuPyrLUqniZh2rk1lB6Oja67udLzkE6pddiREPD
 mhI6JvINqiDBEbTzBCl39ffqAASqZVHKt/3WUQ3UObYQdHhE8eTHxxW
X-Developer-Key: i=venkat.yadlapati@yahoo.com; a=ed25519;
 pk=e8KStCtEMvUP1Se/riB/KVnDAQFEVR2Dw2PcuA8/eME=
X-Endpoint-Received: by B4 Relay for venkat.yadlapati@yahoo.com/20261023 with auth_id=1303
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add the display and MDP IOMMUs of the MediaTek MT6983 (Dimensity 9000).

On this SoC the secure world owns part of the IOMMU setup:

 - a firmware call initialises the secure bank before the normal one is
   used, as the VCP firmware loader relies on it;
 - when the firmware reports the "type 2" hypervisor MMU mode, it
   mirrors the multimedia page tables, so the driver has to tell it about
   each range it maps or unmaps, and the page table walk is coherent;
 - the four VCP ports, connected without a LARB, use fixed IOVA
   apertures, which have to be registered with the firmware, or shared
   with it when it doesn't mirror the tables.

The IOMMUs also use the synchronous TLB invalidation of newer SoCs,
whose completion has to be polled for full flushes too, and the flush
skips IOMMUs that are runtime suspended.

The firmware call IDs come from the MediaTek downstream driver.

Signed-off-by: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
---
 drivers/iommu/mtk_iommu.c | 295 +++++++++++++++++++++++++++++++++++++++++++---
 1 file changed, 277 insertions(+), 18 deletions(-)

diff --git a/drivers/iommu/mtk_iommu.c b/drivers/iommu/mtk_iommu.c
index 0e039593e520..0b66579d9cf8 100644
--- a/drivers/iommu/mtk_iommu.c
+++ b/drivers/iommu/mtk_iommu.c
@@ -33,6 +33,7 @@
 #include <asm/barrier.h>
 #include <soc/mediatek/smi.h>
 
+#include <dt-bindings/memory/mediatek,mt6983-memory-port.h>
 #include <dt-bindings/memory/mtk-memory-port.h>
 
 #define REG_MMU_PT_BASE_ADDR			0x000
@@ -60,6 +61,7 @@
 #define F_MMU_WR_THROT_DIS_MASK			(BIT(5) | BIT(21))
 
 #define REG_MMU_CTRL_REG			0x110
+#define F_MMU_SYNC_INVLDT_EN			BIT(3)
 #define F_MMU_TF_PROT_TO_PROGRAM_ADDR		(2 << 4)
 #define F_MMU_PREFETCH_RT_REPLACE_MOD		BIT(4)
 #define F_MMU_TF_PROT_TO_PROGRAM_ADDR_MT8173	(2 << 5)
@@ -149,6 +151,18 @@
 #define INT_ID_PORT_WIDTH_6		BIT(19)
 #define CFG_IFA_MASTER_IN_ATF		BIT(20)
 #define DL_WITH_MULTI_LARB		BIT(21)
+#define HAS_HYP_MMU_TYPE2		BIT(22)
+#define TLB_SYNC_EN			BIT(23)
+
+#define MTK_HYP_MMU_SHARE_IOVA		0xbb00ffa2
+#define MTK_HYP_MMU_UNSHARE_IOVA		0xbb00ffa3
+#define MTK_HYP_MMU_TYPE2_QUERY		0xbb00ffa4
+#define MTK_HYP_MMU_TYPE2_REGISTER	0xbb00ffa5
+#define MTK_HYP_MMU_TYPE2_SYNC		0xbb00ffa7
+#define MTK_HYP_MMU_MM_TABLE		0
+#define MTK_IOMMU_ATF_INIT_BANK4		(4 << 8)
+#define MTK_IOMMU_ATF_MDP_ID		BIT(16)
+#define MT6983_VDEC_REGION		5
 
 #define MTK_IOMMU_HAS_FLAG_MASK(pdata, _x, mask)	\
 				((((pdata)->flags) & (mask)) == (_x))
@@ -169,6 +183,8 @@ enum mtk_iommu_plat {
 	M4U_MT2712,
 	M4U_MT6779,
 	M4U_MT6795,
+	M4U_MT6983,
+	M4U_MT6983_MDP,
 	M4U_MT8167,
 	M4U_MT8173,
 	M4U_MT8183,
@@ -260,10 +276,12 @@ struct mtk_iommu_data {
 	struct mtk_iommu_suspend_reg	reg;
 	struct iommu_group		*m4u_group[MTK_IOMMU_GROUP_MAX];
 	bool                            enable_4GB;
+	bool				hyp_mmu_type2;
 
 	struct iommu_device		iommu;
 	const struct mtk_iommu_plat_data *plat_data;
 	struct device			*smicomm_dev;
+	bool				has_larb_components;
 
 	struct mtk_iommu_bank_data	*bank;
 	struct mtk_iommu_domain		*share_dom;
@@ -387,18 +405,36 @@ static struct mtk_iommu_domain *to_mtk_domain(struct iommu_domain *dom)
 	return container_of(dom, struct mtk_iommu_domain, domain);
 }
 
+static int mtk_iommu_tlb_sync(void __iomem *base)
+{
+	u32 status;
+	int ret;
+
+	ret = readl_poll_timeout_atomic(base + REG_MMU_CPE_DONE, status, status, 10, 1000);
+	writel_relaxed(0, base + REG_MMU_CPE_DONE);
+
+	return ret;
+}
+
 static void mtk_iommu_tlb_flush_all(struct mtk_iommu_data *data)
 {
 	/* Tlb flush all always is in bank0. */
 	struct mtk_iommu_bank_data *bank = &data->bank[0];
 	void __iomem *base = bank->base;
 	unsigned long flags;
+	int ret = 0;
 
 	spin_lock_irqsave(&bank->tlb_lock, flags);
 	writel_relaxed(F_INVLD_EN1 | F_INVLD_EN0, base + data->plat_data->inv_sel_reg);
 	writel_relaxed(F_ALL_INVLD, base + REG_MMU_INVALIDATE);
 	wmb(); /* Make sure the tlb flush all done */
+	if (MTK_IOMMU_HAS_FLAG(data->plat_data, TLB_SYNC_EN) &&
+	    (readl_relaxed(base + REG_MMU_CTRL_REG) & F_MMU_SYNC_INVLDT_EN))
+		ret = mtk_iommu_tlb_sync(base);
 	spin_unlock_irqrestore(&bank->tlb_lock, flags);
+
+	if (ret)
+		dev_warn_ratelimited(data->dev, "Full TLB flush timed out\n");
 }
 
 static void mtk_iommu_tlb_flush_range_sync(unsigned long iova, size_t size,
@@ -411,7 +447,6 @@ static void mtk_iommu_tlb_flush_range_sync(unsigned long iova, size_t size,
 	unsigned long flags;
 	void __iomem *base;
 	int ret;
-	u32 tmp;
 
 	for_each_m4u(data, head) {
 		/*
@@ -448,12 +483,7 @@ static void mtk_iommu_tlb_flush_range_sync(unsigned long iova, size_t size,
 			       base + REG_MMU_INVLD_END_A);
 		writel_relaxed(F_MMU_INV_RANGE, base + REG_MMU_INVALIDATE);
 
-		/* tlb sync */
-		ret = readl_poll_timeout_atomic(base + REG_MMU_CPE_DONE,
-						tmp, tmp != 0, 10, 1000);
-
-		/* Clear the CPE status */
-		writel_relaxed(0, base + REG_MMU_CPE_DONE);
+		ret = mtk_iommu_tlb_sync(base);
 		spin_unlock_irqrestore(&curbank->tlb_lock, flags);
 
 		if (ret) {
@@ -562,6 +592,19 @@ static unsigned int mtk_iommu_get_bank_id(struct device *dev,
 	return bankid; /* default is 0 */
 }
 
+static bool mtk_iommu_is_mt6983(const struct mtk_iommu_plat_data *data)
+{
+	return data->m4u_plat == M4U_MT6983 || data->m4u_plat == M4U_MT6983_MDP;
+}
+
+static bool mtk_iommu_is_mt6983_vcp_port(const struct mtk_iommu_plat_data *data,
+					 u32 id)
+{
+	/* The VCP has four ports on MDP M4U without an AP-controlled larb. */
+	return data->m4u_plat == M4U_MT6983_MDP &&
+	       id >= M4U_PORT_L33_VIDEO_UP_512MB1 && id <= M4U_PORT_L33_VIDEO_UP_256MB2;
+}
+
 static int mtk_iommu_get_iova_region_id(struct device *dev,
 					const struct mtk_iommu_plat_data *plat_data)
 {
@@ -574,6 +617,14 @@ static int mtk_iommu_get_iova_region_id(struct device *dev,
 		return 0;
 
 	larbid = MTK_M4U_TO_LARB(fwspec->ids[0]);
+	if (mtk_iommu_is_mt6983(plat_data)) {
+		if (mtk_iommu_is_mt6983_vcp_port(plat_data, fwspec->ids[0]))
+			return 1 + MTK_M4U_TO_PORT(fwspec->ids[0]);
+		if (larbid == 4 || larbid == 5)
+			return MT6983_VDEC_REGION;
+		return 0;
+	}
+
 	for (i = 0; i < fwspec->num_ids; i++)
 		portidmsk |= BIT(MTK_M4U_TO_PORT(fwspec->ids[i]));
 
@@ -608,6 +659,9 @@ static int mtk_iommu_config(struct mtk_iommu_data *data, struct device *dev,
 	}
 
 	if (MTK_IOMMU_IS_TYPE(data->plat_data, MTK_IOMMU_TYPE_MM)) {
+		if (mtk_iommu_is_mt6983_vcp_port(data->plat_data, fwspec->ids[0]))
+			return 0;
+
 		/* All ports should be in the same larb. just use 0 here */
 		larbid = MTK_M4U_TO_LARB(fwspec->ids[0]);
 		larb_mmu = &data->larb_imu[larbid];
@@ -651,12 +705,35 @@ static int mtk_iommu_config(struct mtk_iommu_data *data, struct device *dev,
 	return ret;
 }
 
+static int mtk_iommu_register_vcp_apertures(struct mtk_iommu_data *data)
+{
+	const struct mtk_iommu_plat_data *plat = data->plat_data;
+	struct arm_smccc_res res;
+	unsigned int i;
+
+	/* The four VCP ports use apertures 1 through 4. */
+	for (i = 1; i < MT6983_VDEC_REGION; i++) {
+		const struct mtk_iommu_iova_region *region = &plat->iova_region[i];
+
+		arm_smccc_smc(MTK_HYP_MMU_TYPE2_REGISTER,
+			      region->iova_base >> PAGE_SHIFT, region->size >> PAGE_SHIFT,
+			      MTK_HYP_MMU_MM_TABLE, 0, 0, 0, 0, &res);
+		if (res.a0)
+			return dev_err_probe(data->dev, -EIO,
+					     "could not register VCP aperture %u: %#lx\n",
+					     i, res.a0);
+	}
+
+	return 0;
+}
+
 static int mtk_iommu_domain_finalise(struct mtk_iommu_domain *dom,
 				     struct mtk_iommu_data *data,
 				     unsigned int region_id)
 {
 	struct mtk_iommu_domain	*share_dom = data->share_dom;
 	const struct mtk_iommu_iova_region *region;
+	int ret;
 
 	/* Share pgtable when 2 MM IOMMU share the pgtable or one IOMMU use multiple iova ranges */
 	if (share_dom) {
@@ -683,6 +760,13 @@ static int mtk_iommu_domain_finalise(struct mtk_iommu_domain *dom,
 	else
 		dom->cfg.oas = 35;
 
+	if (mtk_iommu_is_mt6983(data->plat_data) && data->hyp_mmu_type2) {
+		ret = mtk_iommu_register_vcp_apertures(data);
+		if (ret)
+			return ret;
+		dom->cfg.coherent_walk = true;
+	}
+
 	dom->iop = alloc_io_pgtable_ops(ARM_V7S, &dom->cfg, data);
 	if (!dom->iop) {
 		dev_err(data->dev, "Failed to alloc io pgtable\n");
@@ -813,9 +897,10 @@ static int mtk_iommu_map(struct iommu_domain *domain, unsigned long iova,
 			 int prot, gfp_t gfp, size_t *mapped)
 {
 	struct mtk_iommu_domain *dom = to_mtk_domain(domain);
+	struct mtk_iommu_data *data = dom->bank->parent_data;
 
 	/* The "4GB mode" M4U physically can not use the lower remap of Dram. */
-	if (dom->bank->parent_data->enable_4GB)
+	if (data->enable_4GB)
 		paddr |= BIT_ULL(32);
 
 	/* Synchronize with the tlb_lock */
@@ -835,9 +920,71 @@ static size_t mtk_iommu_unmap(struct iommu_domain *domain,
 static void mtk_iommu_flush_iotlb_all(struct iommu_domain *domain)
 {
 	struct mtk_iommu_domain *dom = to_mtk_domain(domain);
+	struct mtk_iommu_data *data;
+	bool check_pm_status;
+
+	if (!dom->bank)
+		return;
+
+	data = dom->bank->parent_data;
+	check_pm_status = MTK_IOMMU_HAS_FLAG(data->plat_data, TLB_SYNC_EN);
+	if (check_pm_status && pm_runtime_get_if_in_use(data->dev) <= 0)
+		return;
+
+	mtk_iommu_tlb_flush_all(data);
+	if (check_pm_status)
+		pm_runtime_put(data->dev);
+}
+
+static bool mtk_iommu_vcp_aperture_contains(struct mtk_iommu_data *data,
+					    unsigned long iova, size_t size)
+{
+	const struct mtk_iommu_plat_data *plat = data->plat_data;
+	unsigned int i;
+
+	if (plat->m4u_plat != M4U_MT6983_MDP)
+		return false;
+
+	for (i = 1; i < MT6983_VDEC_REGION; i++) {
+		const struct mtk_iommu_iova_region *region = &plat->iova_region[i];
+
+		if (iova >= region->iova_base && size <= region->size &&
+		    iova - region->iova_base <= region->size - size)
+			return true;
+	}
+
+	return false;
+}
+
+static int mtk_iommu_hyp_sync(struct mtk_iommu_data *data, unsigned long iova,
+			      size_t size, bool mapped)
+{
+	struct arm_smccc_res res;
+	u32 op;
+
+	if (!size)
+		return 0;
 
-	if (dom->bank)
-		mtk_iommu_tlb_flush_all(dom->bank->parent_data);
+	if (data->hyp_mmu_type2) {
+		/* Publish page-table writes before the firmware mirrors them. */
+		wmb();
+		arm_smccc_smc(MTK_HYP_MMU_TYPE2_SYNC, MTK_IOMMU_TLB_ADDR(iova),
+			      MTK_IOMMU_TLB_ADDR(iova + size - 1), MTK_HYP_MMU_MM_TABLE,
+			      0, 0, 0, 0, &res);
+	} else if (mtk_iommu_vcp_aperture_contains(data, iova, size)) {
+		op = mapped ? MTK_HYP_MMU_SHARE_IOVA : MTK_HYP_MMU_UNSHARE_IOVA;
+		arm_smccc_smc(op, lower_32_bits(iova), upper_32_bits(iova),
+			      size, 0, 0, 0, 0, &res);
+	} else {
+		return 0;
+	}
+
+	if (res.a0) {
+		dev_err_ratelimited(data->dev, "firmware page-table sync failed: %#lx\n",
+				    res.a0);
+		return -EIO;
+	}
+	return 0;
 }
 
 static void mtk_iommu_iotlb_sync(struct iommu_domain *domain,
@@ -846,6 +993,10 @@ static void mtk_iommu_iotlb_sync(struct iommu_domain *domain,
 	struct mtk_iommu_domain *dom = to_mtk_domain(domain);
 	size_t length = gather->end - gather->start + 1;
 
+	if (gather->start > gather->end)
+		return;
+
+	mtk_iommu_hyp_sync(dom->bank->parent_data, gather->start, length, false);
 	mtk_iommu_tlb_flush_range_sync(gather->start, length, dom->bank);
 }
 
@@ -853,7 +1004,12 @@ static int mtk_iommu_sync_map(struct iommu_domain *domain, unsigned long iova,
 			      size_t size)
 {
 	struct mtk_iommu_domain *dom = to_mtk_domain(domain);
+	struct mtk_iommu_data *data = dom->bank->parent_data;
+	int ret;
 
+	ret = mtk_iommu_hyp_sync(data, iova, size, true);
+	if (ret)
+		return ret;
 	mtk_iommu_tlb_flush_range_sync(iova, size, dom->bank);
 	return 0;
 }
@@ -885,6 +1041,15 @@ static struct iommu_device *mtk_iommu_probe_device(struct device *dev)
 	if (!MTK_IOMMU_IS_TYPE(data->plat_data, MTK_IOMMU_TYPE_MM))
 		return &data->iommu;
 
+	if (mtk_iommu_is_mt6983_vcp_port(data->plat_data, fwspec->ids[0])) {
+		if (fwspec->num_ids != 1)
+			return ERR_PTR(-EINVAL);
+
+		link = device_link_add(dev, data->smicomm_dev,
+				       DL_FLAG_PM_RUNTIME | DL_FLAG_STATELESS);
+		return link ? &data->iommu : ERR_PTR(-ENODEV);
+	}
+
 	/*
 	 * Link the consumer device with the smi-larb device(supplier).
 	 * w/DL_WITH_MULTI_LARB: the master may connect with multi larbs,
@@ -899,6 +1064,8 @@ static struct iommu_device *mtk_iommu_probe_device(struct device *dev)
 	larbid_msk |= BIT(larbid);
 
 	for (i = 1; i < fwspec->num_ids; i++) {
+		if (mtk_iommu_is_mt6983_vcp_port(data->plat_data, fwspec->ids[i]))
+			return ERR_PTR(-EINVAL);
 		larbidx = MTK_M4U_TO_LARB(fwspec->ids[i]);
 		if (MTK_IOMMU_HAS_FLAG(data->plat_data, DL_WITH_MULTI_LARB)) {
 			larbid_msk |= BIT(larbidx);
@@ -945,6 +1112,11 @@ static void mtk_iommu_release_device(struct device *dev)
 	if (!MTK_IOMMU_IS_TYPE(data->plat_data, MTK_IOMMU_TYPE_MM))
 		return;
 
+	if (mtk_iommu_is_mt6983_vcp_port(data->plat_data, fwspec->ids[0])) {
+		device_link_remove(dev, data->smicomm_dev);
+		return;
+	}
+
 	for (i = 0; i < fwspec->num_ids; i++) {
 		larbid = MTK_M4U_TO_LARB(fwspec->ids[i]);
 		larbid_msk |= BIT(larbid);
@@ -982,7 +1154,7 @@ static struct iommu_group *mtk_iommu_device_group(struct device *dev)
 	if (!data)
 		return ERR_PTR(-ENODEV);
 
-	groupid = mtk_iommu_get_group_id(dev, data->plat_data);
+	groupid = mtk_iommu_get_group_id(dev, c_data->plat_data);
 	if (groupid < 0)
 		return ERR_PTR(groupid);
 
@@ -1090,7 +1262,10 @@ static int mtk_iommu_hw_init(const struct mtk_iommu_data *data, unsigned int ban
 			 F_MMU_TF_PROT_TO_PROGRAM_ADDR_MT8173;
 	} else {
 		regval = readl_relaxed(bank0->base + REG_MMU_CTRL_REG);
-		regval |= F_MMU_TF_PROT_TO_PROGRAM_ADDR;
+		if (MTK_IOMMU_HAS_FLAG(data->plat_data, TLB_SYNC_EN))
+			regval |= F_MMU_SYNC_INVLDT_EN;
+		else
+			regval |= F_MMU_TF_PROT_TO_PROGRAM_ADDR;
 	}
 	writel_relaxed(regval, bank0->base + REG_MMU_CTRL_REG);
 
@@ -1152,6 +1327,21 @@ static int mtk_iommu_hw_init(const struct mtk_iommu_data *data, unsigned int ban
 			 upper_32_bits(data->protect_base);
 	writel_relaxed(regval, bankx->base + REG_MMU_IVRP_PADDR);
 
+	if (mtk_iommu_is_mt6983(data->plat_data)) {
+		struct arm_smccc_res res;
+		unsigned long cmd = MTK_IOMMU_ATF_INIT_BANK4;
+
+		if (data->plat_data->m4u_plat == M4U_MT6983_MDP)
+			cmd |= MTK_IOMMU_ATF_MDP_ID;
+
+		/* The VCP bootloader uses the firmware-managed multimedia bank. */
+		arm_smccc_smc(MTK_SIP_KERNEL_IOMMU_CONTROL, cmd,
+			      0, 0, 0, 0, 0, 0, &res);
+		if (res.a0)
+			return dev_err_probe(data->dev, -EIO,
+					     "initializing secure bank: %#lx\n", res.a0);
+	}
+
 	if (devm_request_irq(bankx->parent_dev, bankx->irq, mtk_iommu_isr, 0,
 			     dev_name(bankx->parent_dev), (void *)bankx)) {
 		writel_relaxed(0, bankx->base + REG_MMU_PT_BASE_ADDR);
@@ -1176,9 +1366,11 @@ static int mtk_iommu_mm_dts_parse(struct device *dev, struct component_match **m
 	int i, larb_nr, ret;
 
 	larb_nr = of_count_phandle_with_args(dev->of_node, "mediatek,larbs", NULL);
+	if (larb_nr == -ENOENT && data->plat_data->m4u_plat == M4U_MT6983_MDP)
+		larb_nr = 0;
 	if (larb_nr < 0)
 		return larb_nr;
-	if (larb_nr == 0 || larb_nr > MTK_LARB_NR_MAX)
+	if (larb_nr > MTK_LARB_NR_MAX)
 		return -EINVAL;
 
 	for (i = 0; i < larb_nr; i++) {
@@ -1258,6 +1450,9 @@ static int mtk_iommu_mm_dts_parse(struct device *dev, struct component_match **m
 		component_match_add(dev, match, component_compare_dev, &plarbdev->dev);
 	}
 
+	if (!frst_avail_smicomm_node && data->plat_data->m4u_plat == M4U_MT6983_MDP)
+		frst_avail_smicomm_node = of_parse_phandle(dev->of_node, "mediatek,smi", 0);
+
 	if (!frst_avail_smicomm_node) {
 		ret = -EINVAL;
 		goto err_larbdev_put;
@@ -1270,6 +1465,11 @@ static int mtk_iommu_mm_dts_parse(struct device *dev, struct component_match **m
 		ret = -ENODEV;
 		goto err_larbdev_put;
 	}
+	if (data->plat_data->m4u_plat == M4U_MT6983_MDP && !pcommdev->dev.driver) {
+		platform_device_put(pcommdev);
+		ret = -EPROBE_DEFER;
+		goto err_larbdev_put;
+	}
 	data->smicomm_dev = &pcommdev->dev;
 
 	link = device_link_add(data->smicomm_dev, dev,
@@ -1312,6 +1512,15 @@ static int mtk_iommu_probe(struct platform_device *pdev)
 	data->dev = dev;
 	data->plat_data = of_device_get_match_data(dev);
 
+	if (MTK_IOMMU_HAS_FLAG(data->plat_data, HAS_HYP_MMU_TYPE2)) {
+		struct arm_smccc_res res;
+
+		arm_smccc_smc(MTK_HYP_MMU_TYPE2_QUERY, 0, 0, 0, 0, 0, 0, 0, &res);
+		data->hyp_mmu_type2 = res.a0 == 1;
+		if (data->plat_data->m4u_plat == M4U_MT6983_MDP)
+			dev_dbg(dev, "MDP IOMMU firmware mode %#lx\n", res.a0);
+	}
+
 	/* Protect memory. HW will access here while translation fault.*/
 	protect = devm_kcalloc(dev, 2, MTK_PROTECT_PA_ALIGN, GFP_KERNEL);
 	if (!protect)
@@ -1437,10 +1646,11 @@ static int mtk_iommu_probe(struct platform_device *pdev)
 	if (ret)
 		goto out_sysfs_remove;
 
-	if (MTK_IOMMU_IS_TYPE(data->plat_data, MTK_IOMMU_TYPE_MM)) {
+	if (match) {
 		ret = component_master_add_with_match(dev, &mtk_iommu_com_ops, match);
 		if (ret)
 			goto out_device_unregister;
+		data->has_larb_components = true;
 	}
 	return ret;
 
@@ -1474,7 +1684,8 @@ static void mtk_iommu_remove(struct platform_device *pdev)
 
 	if (MTK_IOMMU_IS_TYPE(data->plat_data, MTK_IOMMU_TYPE_MM)) {
 		device_link_remove(data->smicomm_dev, &pdev->dev);
-		component_master_del(&pdev->dev, &mtk_iommu_com_ops);
+		if (data->has_larb_components)
+			component_master_del(&pdev->dev, &mtk_iommu_com_ops);
 
 		for (i = 0; i < MTK_LARB_NR_MAX; i++)
 			put_device(data->larb_imu[i].dev);
@@ -1528,10 +1739,11 @@ static int __maybe_unused mtk_iommu_runtime_resume(struct device *dev)
 	}
 
 	/*
-	 * Uppon first resume, only enable the clk and return, since the values of the
-	 * registers are not yet set.
+	 * Skip register restore on the first resume. On MT6983, a zero
+	 * write-length register is a valid saved value after bank 0 is set up.
 	 */
-	if (!reg->wr_len_ctrl)
+	if (MTK_IOMMU_HAS_FLAG(data->plat_data, TLB_SYNC_EN) ?
+	    !data->bank[0].m4u_dom : !reg->wr_len_ctrl)
 		return 0;
 
 	base = data->bank[i].base;
@@ -1856,6 +2068,51 @@ static const unsigned int mt8195_larb_region_msk[MT8192_MULTI_REGION_NR_MAX][MTK
 	[5] = {[18] = BIT(2) | BIT(3)},       /* Only larb18 port2/3 */
 };
 
+static const struct mtk_iommu_iova_region mt6983_mm_iova_regions[] = {
+	{ .iova_base = 0, .size = MTK_IOMMU_IOVA_SZ_4G },
+	{ .iova_base = 0x110000000ULL, .size = SZ_512M },
+	{ .iova_base = 0x130000000ULL, .size = SZ_512M },
+	{ .iova_base = 0x150000000ULL, .size = SZ_256M },
+	{ .iova_base = 0x160000000ULL, .size = SZ_256M },
+	[MT6983_VDEC_REGION] = { .iova_base = 0x20000000, .size = 0x12c00000 },
+};
+
+static const struct mtk_iommu_plat_data mt6983_data_disp = {
+	.m4u_plat	= M4U_MT6983,
+	.flags		= HAS_BCLK | HAS_SUB_COMM_3BITS | OUT_ORDER_WR_EN |
+			  IOVA_34_EN | MTK_IOMMU_TYPE_MM | HAS_HYP_MMU_TYPE2 |
+			  TLB_SYNC_EN | SHARE_PGTABLE,
+	.hw_list	= &m4ulist,
+	.inv_sel_reg	= REG_MMU_INV_SEL_GEN2,
+	.banks_num	= 1,
+	.banks_enable	= { true },
+	.iova_region	= mt6983_mm_iova_regions,
+	.iova_region_nr	= ARRAY_SIZE(mt6983_mm_iova_regions),
+	.larbid_remap	= { [6] = { 13, 25, 27, 29 } },
+};
+
+static const struct mtk_iommu_plat_data mt6983_data_mdp = {
+	.m4u_plat	= M4U_MT6983_MDP,
+	.flags		= HAS_BCLK | HAS_SUB_COMM_3BITS | OUT_ORDER_WR_EN |
+			  IOVA_34_EN | MTK_IOMMU_TYPE_MM | HAS_HYP_MMU_TYPE2 |
+			  TLB_SYNC_EN | SHARE_PGTABLE,
+	.hw_list	= &m4ulist,
+	.inv_sel_reg	= REG_MMU_INV_SEL_GEN2,
+	.banks_num	= 1,
+	.banks_enable	= { true },
+	.iova_region	= mt6983_mm_iova_regions,
+	.iova_region_nr	= ARRAY_SIZE(mt6983_mm_iova_regions),
+	.larbid_remap	= {
+		[1] = { 20 },
+		[2] = { 3 },
+		[3] = { 4 },
+		[4] = { 8 },
+		[5] = { 22, 12, 15, 18 },
+		[6] = { 14, 26, 16, 17 },
+		[7] = { 28, 19 },
+	},
+};
+
 static const struct mtk_iommu_plat_data mt8195_data_vdo = {
 	.m4u_plat	= M4U_MT8195,
 	.flags          = HAS_BCLK | HAS_SUB_COMM_2BITS | OUT_ORDER_WR_EN |
@@ -1919,6 +2176,8 @@ static const struct of_device_id mtk_iommu_of_ids[] = {
 	{ .compatible = "mediatek,mt8192-m4u", .data = &mt8192_data},
 	{ .compatible = "mediatek,mt8195-iommu-infra", .data = &mt8195_data_infra},
 	{ .compatible = "mediatek,mt8195-iommu-vdo",   .data = &mt8195_data_vdo},
+	{ .compatible = "mediatek,mt6983-disp-iommu", .data = &mt6983_data_disp},
+	{ .compatible = "mediatek,mt6983-mdp-iommu", .data = &mt6983_data_mdp},
 	{ .compatible = "mediatek,mt8195-iommu-vpp",   .data = &mt8195_data_vpp},
 	{ .compatible = "mediatek,mt8365-m4u", .data = &mt8365_data},
 	{}

-- 
2.56.1

