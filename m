From: Roman Vivchar <rva333@protonmail.com>
Date: Wed, 16 Dec 2026 22:31:14 +0200
Subject: [PATCH 3/3] pmdomain: mediatek: add mt6768 support
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261216-6768-pd-v1-3-290fc3556bfb@protonmail.com>
References: <20261216-6768-pd-v1-0-290fc3556bfb@protonmail.com>
In-Reply-To: <20261216-6768-pd-v1-0-290fc3556bfb@protonmail.com>
To: Lee Jones <lee@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 Ulf Hansson <ulfh@kernel.org>
Cc: mfd@lists.linux.dev, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-mediatek@lists.infradead.org, Matthias Brugger <mbrugger@suse.com>, 
 linux-pm@vger.kernel.org, Roman Vivchar <rva333@protonmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797453089; l=10409;
 i=rva333@protonmail.com; s=20260510; h=from:subject:message-id;
 bh=Qrnb4BQ27gZWk7x4uq1h25oHEaM/QuNl904VKkztyGA=;
 b=jk1CpPcdMOl5c5aotTcwGbZErp+hC/YTTtCh0tzMBl7MSbV8Equ8JqSxKCB0hyB1QmnTlE0kE
 vAR1S42fNpmCmYMP5lPpJlBsIu33doOSAYzAf+RTqy7+rhrsRmTvP6u
X-Developer-Key: i=rva333@protonmail.com; a=ed25519;
 pk=zww/nWjBGoQ4POXCG0BV6fx2iuXK6jx77rsKPA5YK5Y=
X-Endpoint-Received: by B4 Relay for rva333@protonmail.com/20260510 with auth_id=777
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add support for mt6768 SoC power domains. IFR (INFRA) and DPY (DDRPHY)
domains are not included since Linux must never touch them.

Signed-off-by: Roman Vivchar <rva333@protonmail.com>
---
 drivers/pmdomain/mediatek/mt6768-pm-domains.h | 265 ++++++++++++++++++++++++++
 drivers/pmdomain/mediatek/mtk-pm-domains.c    |   5 +
 2 files changed, 270 insertions(+)

diff --git a/drivers/pmdomain/mediatek/mt6768-pm-domains.h b/drivers/pmdomain/mediatek/mt6768-pm-domains.h
new file mode 100644
index 000000000000..f147fc33d418
--- /dev/null
+++ b/drivers/pmdomain/mediatek/mt6768-pm-domains.h
@@ -0,0 +1,265 @@
+/* SPDX-License-Identifier: GPL-2.0-only */
+
+#ifndef __SOC_MEDIATEK_MT6768_PM_DOMAINS_H
+#define __SOC_MEDIATEK_MT6768_PM_DOMAINS_H
+
+#include <dt-bindings/power/mediatek,mt6768-power-controller.h>
+#include <linux/soc/mediatek/infracfg.h>
+#include "mtk-pm-domains.h"
+
+/* Bus protection masks */
+#define MT6768_TOP_AXI_PROT_EN_MD1_STEP1	BIT(7)
+#define MT6768_TOP_AXI_PROT_EN_MD1_STEP2	(BIT(3) | BIT(4))
+#define MT6768_TOP_AXI_PROT_EN_1_MD1_STEP2	BIT(6)
+
+#define MT6768_TOP_AXI_PROT_EN_CONN_STEP1	BIT(13)
+#define MT6768_TOP_AXI_PROT_EN_1_CONN_STEP1	BIT(18)
+#define MT6768_TOP_AXI_PROT_EN_CONN_STEP2	(BIT(14) | BIT(16))
+
+#define MT6768_TOP_AXI_PROT_EN_1_MM_STEP1	(BIT(19) | BIT(20) | BIT(30) | BIT(31))
+#define MT6768_TOP_AXI_PROT_EN_1_MM_STEP2	(BIT(16) | BIT(17))
+#define MT6768_TOP_AXI_PROT_EN_MM_STEP3		(BIT(10) | BIT(11))
+#define MT6768_TOP_AXI_PROT_EN_MM_STEP4		(BIT(1) | BIT(2))
+
+#define MT6768_TOP_AXI_PROT_EN_MFG_STEP1	BIT(25)
+#define MT6768_TOP_AXI_PROT_EN_MFG_STEP2	(BIT(21) | BIT(22))
+
+#define MT6768_TOP_AXI_PROT_EN_1_ISP_STEP1	BIT(20)
+#define MT6768_SMI_COMMON_CLAMP_ISP		BIT(2)
+
+#define MT6768_TOP_AXI_PROT_EN_1_CAM_STEP1	(BIT(19) | BIT(21))
+#define MT6768_TOP_AXI_PROT_EN_CAM_STEP2	BIT(20)
+#define MT6768_SMI_COMMON_CLAMP_CAM		BIT(3)
+
+#define MT6768_TOP_AXI_PROT_EN_1_VENC_STEP1	BIT(31)
+#define MT6768_SMI_COMMON_CLAMP_VENC		BIT(4)
+
+#define MT6768_TOP_AXI_PROT_EN_1_VDEC_STEP1	BIT(30)
+#define MT6768_SMI_COMMON_CLAMP_VDEC		BIT(1)
+
+static enum scpsys_bus_prot_block scpsys_bus_prot_blocks_mt6768[] = {
+	BUS_PROT_BLOCK_INFRA, BUS_PROT_BLOCK_SMI
+};
+
+static const struct scpsys_domain_data scpsys_domain_data_mt6768[] = {
+	[MT6768_POWER_DOMAIN_MD1] = {
+		.name = "md1",
+		.sta_mask = PWR_STATUS_MD1,
+		.ctl_offs = 0x320,
+		.ext_buck_iso_offs = 0x398,
+		.ext_buck_iso_mask = BIT(0),
+		.pwr_sta_offs = 0x180,
+		.pwr_sta2nd_offs = 0x184,
+		.sram_pdn_bits = 0,
+		.sram_pdn_ack_bits = 0,
+		.bp_cfg = {
+			BUS_PROT_WR_IGN(INFRA, MT6768_TOP_AXI_PROT_EN_MD1_STEP1,
+					MT8183_TOP_AXI_PROT_EN_SET,
+					MT8183_TOP_AXI_PROT_EN_CLR,
+					MT8183_TOP_AXI_PROT_EN_STA1),
+			BUS_PROT_WR_IGN(INFRA, MT6768_TOP_AXI_PROT_EN_MD1_STEP2,
+					MT8183_TOP_AXI_PROT_EN_SET,
+					MT8183_TOP_AXI_PROT_EN_CLR,
+					MT8183_TOP_AXI_PROT_EN_STA1),
+			BUS_PROT_WR_IGN(INFRA, MT6768_TOP_AXI_PROT_EN_1_MD1_STEP2,
+					MT8183_TOP_AXI_PROT_EN_1_SET,
+					MT8183_TOP_AXI_PROT_EN_1_CLR,
+					MT8183_TOP_AXI_PROT_EN_STA1_1),
+		},
+		.caps = MTK_SCPD_KEEP_DEFAULT_OFF | MTK_SCPD_EXT_BUCK_ISO,
+	},
+	[MT6768_POWER_DOMAIN_CONN] = {
+		.name = "conn",
+		.sta_mask = PWR_STATUS_CONN,
+		.ctl_offs = 0x32c,
+		.pwr_sta_offs = 0x180,
+		.pwr_sta2nd_offs = 0x184,
+		.sram_pdn_bits = 0,
+		.sram_pdn_ack_bits = 0,
+		.bp_cfg = {
+			BUS_PROT_WR_IGN(INFRA, MT6768_TOP_AXI_PROT_EN_CONN_STEP1,
+					MT8183_TOP_AXI_PROT_EN_SET,
+					MT8183_TOP_AXI_PROT_EN_CLR,
+					MT8183_TOP_AXI_PROT_EN_STA1),
+			BUS_PROT_WR_IGN(INFRA, MT6768_TOP_AXI_PROT_EN_1_CONN_STEP1,
+					MT8183_TOP_AXI_PROT_EN_1_SET,
+					MT8183_TOP_AXI_PROT_EN_1_CLR,
+					MT8183_TOP_AXI_PROT_EN_STA1_1),
+			BUS_PROT_WR_IGN(INFRA, MT6768_TOP_AXI_PROT_EN_CONN_STEP2,
+					MT8183_TOP_AXI_PROT_EN_SET,
+					MT8183_TOP_AXI_PROT_EN_CLR,
+					MT8183_TOP_AXI_PROT_EN_STA1),
+		},
+		.caps = MTK_SCPD_KEEP_DEFAULT_OFF,
+	},
+	[MT6768_POWER_DOMAIN_MM] = {
+		.name = "mm",
+		.sta_mask = BIT(5),
+		.ctl_offs = 0x30c,
+		.pwr_sta_offs = 0x180,
+		.pwr_sta2nd_offs = 0x184,
+		.sram_pdn_bits = BIT(8),
+		.sram_pdn_ack_bits = BIT(12),
+		.bp_cfg = {
+			BUS_PROT_WR_IGN(INFRA, MT6768_TOP_AXI_PROT_EN_1_MM_STEP1,
+					MT8183_TOP_AXI_PROT_EN_1_SET,
+					MT8183_TOP_AXI_PROT_EN_1_CLR,
+					MT8183_TOP_AXI_PROT_EN_STA1_1),
+			BUS_PROT_WR_IGN(INFRA, MT6768_TOP_AXI_PROT_EN_1_MM_STEP2,
+					MT8183_TOP_AXI_PROT_EN_1_SET,
+					MT8183_TOP_AXI_PROT_EN_1_CLR,
+					MT8183_TOP_AXI_PROT_EN_STA1_1),
+			BUS_PROT_WR_IGN(INFRA, MT6768_TOP_AXI_PROT_EN_MM_STEP3,
+					MT8183_TOP_AXI_PROT_EN_SET,
+					MT8183_TOP_AXI_PROT_EN_CLR,
+					MT8183_TOP_AXI_PROT_EN_STA1),
+			BUS_PROT_WR_IGN(INFRA, MT6768_TOP_AXI_PROT_EN_MM_STEP4,
+					MT8183_TOP_AXI_PROT_EN_SET,
+					MT8183_TOP_AXI_PROT_EN_CLR,
+					MT8183_TOP_AXI_PROT_EN_STA1),
+		},
+	},
+	[MT6768_POWER_DOMAIN_ISP] = {
+		.name = "isp",
+		.sta_mask = BIT(6),
+		.ctl_offs = 0x308,
+		.pwr_sta_offs = 0x180,
+		.pwr_sta2nd_offs = 0x184,
+		.sram_pdn_bits = BIT(8),
+		.sram_pdn_ack_bits = BIT(12),
+		.bp_cfg = {
+			BUS_PROT_WR_IGN(INFRA, MT6768_TOP_AXI_PROT_EN_1_ISP_STEP1,
+					MT8183_TOP_AXI_PROT_EN_1_SET,
+					MT8183_TOP_AXI_PROT_EN_1_CLR,
+					MT8183_TOP_AXI_PROT_EN_STA1_1),
+			BUS_PROT_WR(SMI, MT6768_SMI_COMMON_CLAMP_ISP,
+				    MT8183_SMI_COMMON_CLAMP_EN_SET,
+				    MT8183_SMI_COMMON_CLAMP_EN_CLR,
+				    MT8183_SMI_COMMON_CLAMP_EN),
+		},
+		.caps = MTK_SCPD_KEEP_DEFAULT_OFF,
+	},
+	[MT6768_POWER_DOMAIN_CAM] = {
+		.name = "cam",
+		.sta_mask = BIT(7),
+		.ctl_offs = 0x344,
+		.pwr_sta_offs = 0x180,
+		.pwr_sta2nd_offs = 0x184,
+		.sram_pdn_bits = GENMASK(9, 8),
+		.sram_pdn_ack_bits = GENMASK(13, 12),
+		.bp_cfg = {
+			BUS_PROT_WR_IGN(INFRA, MT6768_TOP_AXI_PROT_EN_1_CAM_STEP1,
+					MT8183_TOP_AXI_PROT_EN_1_SET,
+					MT8183_TOP_AXI_PROT_EN_1_CLR,
+					MT8183_TOP_AXI_PROT_EN_STA1_1),
+			BUS_PROT_WR_IGN(INFRA, MT6768_TOP_AXI_PROT_EN_CAM_STEP2,
+					MT8183_TOP_AXI_PROT_EN_SET,
+					MT8183_TOP_AXI_PROT_EN_CLR,
+					MT8183_TOP_AXI_PROT_EN_STA1),
+			BUS_PROT_WR(SMI, MT6768_SMI_COMMON_CLAMP_CAM,
+				    MT8183_SMI_COMMON_CLAMP_EN_SET,
+				    MT8183_SMI_COMMON_CLAMP_EN_CLR,
+				    MT8183_SMI_COMMON_CLAMP_EN),
+		},
+		.caps = MTK_SCPD_KEEP_DEFAULT_OFF,
+	},
+	[MT6768_POWER_DOMAIN_VDEC] = {
+		.name = "vdec",
+		.sta_mask = BIT(8),
+		.ctl_offs = 0x370,
+		.pwr_sta_offs = 0x180,
+		.pwr_sta2nd_offs = 0x184,
+		.sram_pdn_bits = BIT(8),
+		.sram_pdn_ack_bits = BIT(12),
+		.bp_cfg = {
+			BUS_PROT_WR_IGN(INFRA, MT6768_TOP_AXI_PROT_EN_1_VDEC_STEP1,
+					MT8183_TOP_AXI_PROT_EN_1_SET,
+					MT8183_TOP_AXI_PROT_EN_1_CLR,
+					MT8183_TOP_AXI_PROT_EN_STA1_1),
+			BUS_PROT_WR(SMI, MT6768_SMI_COMMON_CLAMP_VDEC,
+				    MT8183_SMI_COMMON_CLAMP_EN_SET,
+				    MT8183_SMI_COMMON_CLAMP_EN_CLR,
+				    MT8183_SMI_COMMON_CLAMP_EN),
+		},
+		.caps = MTK_SCPD_KEEP_DEFAULT_OFF,
+	},
+	[MT6768_POWER_DOMAIN_VENC] = {
+		.name = "venc",
+		.sta_mask = BIT(9),
+		.ctl_offs = 0x304,
+		.pwr_sta_offs = 0x180,
+		.pwr_sta2nd_offs = 0x184,
+		.sram_pdn_bits = BIT(8),
+		.sram_pdn_ack_bits = BIT(12),
+		.bp_cfg = {
+			BUS_PROT_WR_IGN(INFRA, MT6768_TOP_AXI_PROT_EN_1_VENC_STEP1,
+					MT8183_TOP_AXI_PROT_EN_1_SET,
+					MT8183_TOP_AXI_PROT_EN_1_CLR,
+					MT8183_TOP_AXI_PROT_EN_STA1_1),
+			BUS_PROT_WR(SMI, MT6768_SMI_COMMON_CLAMP_VENC,
+				    MT8183_SMI_COMMON_CLAMP_EN_SET,
+				    MT8183_SMI_COMMON_CLAMP_EN_CLR,
+				    MT8183_SMI_COMMON_CLAMP_EN),
+		},
+		.caps = MTK_SCPD_KEEP_DEFAULT_OFF,
+	},
+	[MT6768_POWER_DOMAIN_MFG] = {
+		.name = "mfg",
+		.sta_mask = BIT(11),
+		.ctl_offs = 0x338,
+		.pwr_sta_offs = 0x180,
+		.pwr_sta2nd_offs = 0x184,
+		.sram_pdn_bits = BIT(8),
+		.sram_pdn_ack_bits = BIT(12),
+		.bp_cfg = {
+			BUS_PROT_WR_IGN(INFRA, MT6768_TOP_AXI_PROT_EN_MFG_STEP1,
+					MT8183_TOP_AXI_PROT_EN_SET,
+					MT8183_TOP_AXI_PROT_EN_CLR,
+					MT8183_TOP_AXI_PROT_EN_STA1),
+			BUS_PROT_WR_IGN(INFRA, MT6768_TOP_AXI_PROT_EN_MFG_STEP2,
+					MT8183_TOP_AXI_PROT_EN_SET,
+					MT8183_TOP_AXI_PROT_EN_CLR,
+					MT8183_TOP_AXI_PROT_EN_STA1),
+		},
+		.caps = MTK_SCPD_DOMAIN_SUPPLY | MTK_SCPD_KEEP_DEFAULT_OFF,
+	},
+	[MT6768_POWER_DOMAIN_MFG_CORE0] = {
+		.name = "mfg_core0",
+		.sta_mask = BIT(12),
+		.ctl_offs = 0x34c,
+		.pwr_sta_offs = 0x180,
+		.pwr_sta2nd_offs = 0x184,
+		.sram_pdn_bits = BIT(8),
+		.sram_pdn_ack_bits = BIT(12),
+		.caps = MTK_SCPD_KEEP_DEFAULT_OFF,
+	},
+	[MT6768_POWER_DOMAIN_MFG_CORE1] = {
+		.name = "mfg_core1",
+		.sta_mask = BIT(13),
+		.ctl_offs = 0x310,
+		.pwr_sta_offs = 0x180,
+		.pwr_sta2nd_offs = 0x184,
+		.sram_pdn_bits = BIT(8),
+		.sram_pdn_ack_bits = BIT(12),
+		.caps = MTK_SCPD_KEEP_DEFAULT_OFF,
+	},
+	[MT6768_POWER_DOMAIN_MFG_ASYNC] = {
+		.name = "mfg_async",
+		.sta_mask = BIT(14),
+		.ctl_offs = 0x334,
+		.pwr_sta_offs = 0x180,
+		.pwr_sta2nd_offs = 0x184,
+		.sram_pdn_bits = 0,
+		.sram_pdn_ack_bits = 0,
+		.caps = MTK_SCPD_DOMAIN_SUPPLY | MTK_SCPD_KEEP_DEFAULT_OFF,
+	},
+};
+
+static const struct scpsys_soc_data mt6768_scpsys_data = {
+	.domains_data = scpsys_domain_data_mt6768,
+	.num_domains = ARRAY_SIZE(scpsys_domain_data_mt6768),
+	.bus_prot_blocks = scpsys_bus_prot_blocks_mt6768,
+	.num_bus_prot_blocks = ARRAY_SIZE(scpsys_bus_prot_blocks_mt6768),
+};
+
+#endif /* __SOC_MEDIATEK_MT6768_PM_DOMAINS_H */
diff --git a/drivers/pmdomain/mediatek/mtk-pm-domains.c b/drivers/pmdomain/mediatek/mtk-pm-domains.c
index 6ec77ed0dd66..8a544f583f89 100644
--- a/drivers/pmdomain/mediatek/mtk-pm-domains.c
+++ b/drivers/pmdomain/mediatek/mtk-pm-domains.c
@@ -19,6 +19,7 @@
 #include <linux/soc/mediatek/mtk_sip_svc.h>
 
 #include "mt6735-pm-domains.h"
+#include "mt6768-pm-domains.h"
 #include "mt6795-pm-domains.h"
 #include "mt6858-pm-domains.h"
 #include "mt6893-pm-domains.h"
@@ -1285,6 +1286,10 @@ static const struct of_device_id scpsys_of_match[] = {
 		.compatible = "mediatek,mt6735-power-controller",
 		.data = &mt6735_scpsys_data,
 	},
+	{
+		.compatible = "mediatek,mt6768-power-controller",
+		.data = &mt6768_scpsys_data,
+	},
 	{
 		.compatible = "mediatek,mt6795-power-controller",
 		.data = &mt6795_scpsys_data,

-- 
2.56.1

