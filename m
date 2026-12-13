From: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
Date: Sun, 13 Dec 2026 14:04:11 +0530
Subject: [PATCH 3/4] memory: mtk-smi: Add MT6983 support
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-aries-iommu-v1-3-707362ad3b10@yahoo.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797150849; l=3697;
 i=venkat.yadlapati@yahoo.com; s=20261023; h=from:subject:message-id;
 bh=eeNS4x9/3OJdAJtH3F5UXK7/YajKiYrqtz9qfMytRXw=;
 b=UKKoT7QsiedsodkY2zB6a3j03Wyl9IofdBi5IEsKJIVZlvjAwSy7G2kcNMReuwdYjZS6d+usQ
 Dux0RSGXtOABe7YZtrdxNu2MrXd6eic2PVRUqDrWEhym1Mym4N2jvjg
X-Developer-Key: i=venkat.yadlapati@yahoo.com; a=ed25519;
 pk=e8KStCtEMvUP1Se/riB/KVnDAQFEVR2Dw2PcuA8/eME=
X-Endpoint-Received: by B4 Relay for venkat.yadlapati@yahoo.com/20261023 with auth_id=1303
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add the SMI data of the MT6983 (Dimensity 9000): the main, display and
MDP commons, whose bus selection routes each LARB to the display or MDP
IOMMU, the sub-commons, and the LARBs, with the outstanding transaction
limits of some of them.

Signed-off-by: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
---
 drivers/memory/mtk-smi.c | 30 ++++++++++++++++++++++++++++++
 1 file changed, 30 insertions(+)

diff --git a/drivers/memory/mtk-smi.c b/drivers/memory/mtk-smi.c
index 5b3c6ecb27ae..f006d4071170 100644
--- a/drivers/memory/mtk-smi.c
+++ b/drivers/memory/mtk-smi.c
@@ -604,6 +604,19 @@ static const struct mtk_smi_larb_gen mtk_smi_larb_mt8192 = {
 	.ostd			    = mtk_smi_larb_mt8192_ostd,
 };
 
+static const u8 mtk_smi_larb_mt6983_ostd[MTK_LARB_NR_MAX][SMI_LARB_PORT_NR_MAX] = {
+	[4] = {0x40, 0x28, 0x11, 1, 1, 1, 1, 2, 2, 5, 1},
+	[5] = {1, 1, 5, 1, 1, 2, 0x17, 0xc, 0x24},
+	[13] = {2, 2, 10, 10, 10, 10, 1, 1, 2, 2, 2, 2, 10, 10,
+		2, 2, 2, 2, 2, 2, 2, 2, 1, 1},
+};
+
+static const struct mtk_smi_larb_gen mtk_smi_larb_mt6983 = {
+	.config_port = mtk_smi_larb_config_port_gen2_general,
+	.flags_general = MTK_SMI_FLAG_SW_FLAG,
+	.ostd = mtk_smi_larb_mt6983_ostd,
+};
+
 static const struct mtk_smi_larb_gen mtk_smi_larb_mt8195 = {
 	.config_port                = mtk_smi_larb_config_port_gen2_general,
 	.flags_general	            = MTK_SMI_FLAG_THRT_UPDATE | MTK_SMI_FLAG_SW_FLAG |
@@ -617,6 +630,7 @@ static const struct of_device_id mtk_smi_larb_of_ids[] = {
 	{.compatible = "mediatek,mt6779-smi-larb", .data = &mtk_smi_larb_mt6779},
 	{.compatible = "mediatek,mt6795-smi-larb", .data = &mtk_smi_larb_mt8173},
 	{.compatible = "mediatek,mt6893-smi-larb", .data = &mtk_smi_larb_mt6893},
+	{.compatible = "mediatek,mt6983-smi-larb", .data = &mtk_smi_larb_mt6983},
 	{.compatible = "mediatek,mt8167-smi-larb", .data = &mtk_smi_larb_mt8167},
 	{.compatible = "mediatek,mt8173-smi-larb", .data = &mtk_smi_larb_mt8173},
 	{.compatible = "mediatek,mt8183-smi-larb", .data = &mtk_smi_larb_mt8183},
@@ -967,6 +981,18 @@ static const struct mtk_smi_common_plat mtk_smi_common_mt6893 = {
 		    F_MMU1_LARB(5) | F_MMU1_LARB(7),
 };
 
+static const struct mtk_smi_common_plat mtk_smi_common_mt6983_disp = {
+	.type	  = MTK_SMI_GEN2,
+	.bus_sel  = F_MMU1_LARB(1) | F_MMU1_LARB(2) | F_MMU1_LARB(3) | F_MMU1_LARB(5),
+	.init     = mtk_smi_common_mt8195_init,
+};
+
+static const struct mtk_smi_common_plat mtk_smi_common_mt6983_mdp = {
+	.type	  = MTK_SMI_GEN2,
+	.bus_sel  = F_MMU1_LARB(0) | F_MMU1_LARB(1) | F_MMU1_LARB(5) | F_MMU1_LARB(7),
+	.init     = mtk_smi_common_mt8195_init,
+};
+
 static const struct mtk_smi_common_plat mtk_smi_common_mt8183 = {
 	.type     = MTK_SMI_GEN2,
 	.has_gals = true,
@@ -1047,6 +1073,10 @@ static const struct of_device_id mtk_smi_common_of_ids[] = {
 	{.compatible = "mediatek,mt6795-smi-common", .data = &mtk_smi_common_mt6795},
 	{.compatible = "mediatek,mt6797-smi-common", .data = &mtk_smi_common_mt6797},
 	{.compatible = "mediatek,mt6893-smi-common", .data = &mtk_smi_common_mt6893},
+	{.compatible = "mediatek,mt6983-smi-common", .data = &mtk_smi_common_gen2},
+	{.compatible = "mediatek,mt6983-smi-common-disp", .data = &mtk_smi_common_mt6983_disp},
+	{.compatible = "mediatek,mt6983-smi-common-mdp", .data = &mtk_smi_common_mt6983_mdp},
+	{.compatible = "mediatek,mt6983-smi-sub-common", .data = &mtk_smi_sub_common_mt8195},
 	{.compatible = "mediatek,mt8167-smi-common", .data = &mtk_smi_common_gen2},
 	{.compatible = "mediatek,mt8173-smi-common", .data = &mtk_smi_common_gen2},
 	{.compatible = "mediatek,mt8183-smi-common", .data = &mtk_smi_common_mt8183},

-- 
2.56.1

