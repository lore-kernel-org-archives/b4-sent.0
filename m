From: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
Date: Sun, 13 Dec 2026 14:03:39 +0530
Subject: [PATCH 2/4] clk: mediatek: Add MT6983 basic clock support
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-aries-clk-v1-2-040b3aa93f07@yahoo.com>
References: <20261213-aries-clk-v1-0-040b3aa93f07@yahoo.com>
In-Reply-To: <20261213-aries-clk-v1-0-040b3aa93f07@yahoo.com>
To: Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 Stephen Boyd <sboyd@kernel.org>, Brian Masney <bmasney+clk@redhat.com>, 
 Jerome Brunet <jbrunet+clk@baylibre.com>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 Philipp Zabel <p.zabel@pengutronix.de>, Eugen Hristev <ehristev@kernel.org>, 
 Chun-Jie Chen <chun-jie.chen@mediatek.com>
Cc: devicetree@vger.kernel.org, linux-clk@vger.kernel.org, 
 linux-mediatek@lists.infradead.org, linux-kernel@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, phone-devel@vger.kernel.org, 
 Venkat Yadlapati <venkat.yadlapati@yahoo.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797150817; l=72003;
 i=venkat.yadlapati@yahoo.com; s=20261023; h=from:subject:message-id;
 bh=xgj6Sb//zxcAl9z4DyMAcDq/8LDR2zjP9Y5dJVwlWG0=;
 b=MD4n63GB7TDak8cr07KqW70girXU75RYSq/dQMsqDsGO6gitTk4cmcPYt9iqStdhMvmhne389
 VmSBuybv2HcAj6idoWbBL351Y+Cm02P4R5Z5WUXRIhVNsFe6wb5yEdj
X-Developer-Key: i=venkat.yadlapati@yahoo.com; a=ed25519;
 pk=e8KStCtEMvUP1Se/riB/KVnDAQFEVR2Dw2PcuA8/eME=
X-Endpoint-Received: by B4 Relay for venkat.yadlapati@yahoo.com/20261023 with auth_id=1303
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add the clock drivers for the MediaTek MT6983 (Dimensity 9000) PLLs
(apmixedsys), the topckgen and VLP muxes and dividers, and the
infracfg_ao and pericfg_ao gates.

The PLL, mux and gate data are based on the MediaTek downstream driver.

Signed-off-by: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
---
 drivers/clk/mediatek/Kconfig                 |   12 +
 drivers/clk/mediatek/Makefile                |    3 +
 drivers/clk/mediatek/clk-mt6983-apmixedsys.c |  130 +++
 drivers/clk/mediatek/clk-mt6983-infra_ao.c   |  162 +++
 drivers/clk/mediatek/clk-mt6983-peri_ao.c    |  170 ++++
 drivers/clk/mediatek/clk-mt6983-topckgen.c   | 1416 ++++++++++++++++++++++++++
 drivers/clk/mediatek/clk-mt6983-vlpckgen.c   |  247 +++++
 7 files changed, 2140 insertions(+)

diff --git a/drivers/clk/mediatek/Kconfig b/drivers/clk/mediatek/Kconfig
index def289c1d8c1..eddc44ea2765 100644
--- a/drivers/clk/mediatek/Kconfig
+++ b/drivers/clk/mediatek/Kconfig
@@ -373,6 +373,18 @@ config COMMON_CLK_MT6797_VENCSYS
 	help
 	  This driver supports MediaTek MT6797 vencsys clocks.
 
+config COMMON_CLK_MT6983
+	tristate "Clock driver for MediaTek MT6983"
+	depends on ARM64 || COMPILE_TEST
+	select COMMON_CLK_MEDIATEK
+	default ARCH_MEDIATEK
+	help
+	  This driver supports MediaTek MT6983 basic clocks: the PLLs, the
+	  topckgen and VLP muxes and the infracfg_ao and pericfg_ao gates.
+	  They are needed by nearly every peripheral of the SoC, so say Y
+	  here when building a kernel for an MT6983 based device.
+
+
 config COMMON_CLK_MT7622
 	tristate "Clock driver for MediaTek MT7622"
 	depends on ARCH_MEDIATEK || COMPILE_TEST
diff --git a/drivers/clk/mediatek/Makefile b/drivers/clk/mediatek/Makefile
index a0bba466bb93..502f644d737a 100644
--- a/drivers/clk/mediatek/Makefile
+++ b/drivers/clk/mediatek/Makefile
@@ -51,6 +51,9 @@ obj-$(CONFIG_COMMON_CLK_MT2712_MFGCFG) += clk-mt2712-mfg.o
 obj-$(CONFIG_COMMON_CLK_MT2712_MMSYS) += clk-mt2712-mm.o
 obj-$(CONFIG_COMMON_CLK_MT2712_VDECSYS) += clk-mt2712-vdec.o
 obj-$(CONFIG_COMMON_CLK_MT2712_VENCSYS) += clk-mt2712-venc.o
+obj-$(CONFIG_COMMON_CLK_MT6983) += clk-mt6983-apmixedsys.o clk-mt6983-topckgen.o \
+				   clk-mt6983-vlpckgen.o clk-mt6983-infra_ao.o \
+				   clk-mt6983-peri_ao.o
 obj-$(CONFIG_COMMON_CLK_MT7622) += clk-mt7622-apmixedsys.o clk-mt7622.o \
 				   clk-mt7622-infracfg.o
 obj-$(CONFIG_COMMON_CLK_MT7622_ETHSYS) += clk-mt7622-eth.o
diff --git a/drivers/clk/mediatek/clk-mt6983-apmixedsys.c b/drivers/clk/mediatek/clk-mt6983-apmixedsys.c
new file mode 100644
index 000000000000..c967a72aa164
--- /dev/null
+++ b/drivers/clk/mediatek/clk-mt6983-apmixedsys.c
@@ -0,0 +1,130 @@
+// SPDX-License-Identifier: GPL-2.0-only
+/*
+ * Copyright (c) 2026 Venkat Yadlapati <venkat.yadlapati@yahoo.com>
+ *
+ * Register layout from the MediaTek MT6983 vendor clock driver.
+ */
+
+#include <dt-bindings/clock/mediatek,mt6983-clk.h>
+#include <linux/clk-provider.h>
+#include <linux/mod_devicetable.h>
+#include <linux/module.h>
+#include <linux/platform_device.h>
+
+#include "clk-mtk.h"
+#include "clk-pll.h"
+
+#define AP_PLL_CON3			0x000c
+#define APLL1_TUNER_CON0		0x0040
+#define APLL2_TUNER_CON0		0x0044
+#define TVDPLL_CON0			0x0248
+#define TVDPLL_CON1			0x024c
+#define TVDPLL_CON3			0x0254
+#define UNIVPLL_CON0			0x0308
+#define UNIVPLL_CON1			0x030c
+#define UNIVPLL_CON3			0x0314
+#define APLL1_CON0			0x0328
+#define APLL1_CON1			0x032c
+#define APLL1_CON2			0x0330
+#define APLL1_CON4			0x0338
+#define APLL2_CON0			0x033c
+#define APLL2_CON1			0x0340
+#define APLL2_CON2			0x0344
+#define APLL2_CON4			0x034c
+#define MAINPLL_CON0			0x0350
+#define MAINPLL_CON1			0x0354
+#define MAINPLL_CON3			0x035c
+#define MSDCPLL_CON0			0x0360
+#define MSDCPLL_CON1			0x0364
+#define MSDCPLL_CON3			0x036c
+#define IMGPLL_CON0			0x0370
+#define IMGPLL_CON1			0x0374
+#define IMGPLL_CON3			0x037c
+#define ADSPPLL_CON0			0x0380
+#define ADSPPLL_CON1			0x0384
+#define ADSPPLL_CON3			0x038c
+#define MPLL_CON0			0x0390
+#define MPLL_CON1			0x0394
+#define MPLL_CON3			0x039c
+#define MMPLL_CON0			0x03a0
+#define MMPLL_CON1			0x03a4
+#define MMPLL_CON3			0x03ac
+
+#define MT6983_PLL_FMAX		(3800UL * MHZ)
+#define MT6983_PLL_FMIN		(1500UL * MHZ)
+#define MT6983_INTEGER_BITS	8
+
+#define PLL(_id, _name, _reg, _pwr_reg, _en_mask, _flags,		\
+	    _rst_bar_mask, _pcwbits, _pd_reg, _pd_shift,		\
+	    _tuner_reg, _tuner_en_reg, _tuner_en_bit,			\
+	    _pcw_reg, _pcw_shift) {					\
+		.id = _id,						\
+		.name = _name,						\
+		.reg = _reg,						\
+		.pwr_reg = _pwr_reg,					\
+		.en_mask = _en_mask,					\
+		.flags = _flags,					\
+		.rst_bar_mask = _rst_bar_mask,				\
+		.fmax = MT6983_PLL_FMAX,				\
+		.fmin = MT6983_PLL_FMIN,				\
+		.pcwbits = _pcwbits,					\
+		.pcwibits = MT6983_INTEGER_BITS,			\
+		.pd_reg = _pd_reg,					\
+		.pd_shift = _pd_shift,					\
+		.tuner_reg = _tuner_reg,				\
+		.tuner_en_reg = _tuner_en_reg,				\
+		.tuner_en_bit = _tuner_en_bit,				\
+		.pcw_reg = _pcw_reg,					\
+		.pcw_shift = _pcw_shift,				\
+		.en_reg = _reg,						\
+	}
+
+static const struct mtk_pll_data apmixed_plls[] = {
+	PLL(CLK_APMIXED_MAINPLL, "mainpll", MAINPLL_CON0, MAINPLL_CON3,
+	    0xff000000, HAVE_RST_BAR | PLL_AO, BIT(23), 22, MAINPLL_CON1, 24, 0,
+	    0, 0, MAINPLL_CON1, 0),
+	PLL(CLK_APMIXED_UNIVPLL, "univpll", UNIVPLL_CON0, UNIVPLL_CON3,
+	    0xff000000, HAVE_RST_BAR | PLL_AO, BIT(23), 22, UNIVPLL_CON1, 24, 0,
+	    0, 0, UNIVPLL_CON1, 0),
+	PLL(CLK_APMIXED_MSDCPLL, "msdcpll", MSDCPLL_CON0, MSDCPLL_CON3, 0, 0, 0,
+	    22, MSDCPLL_CON1, 24, 0, 0, 0, MSDCPLL_CON1, 0),
+	PLL(CLK_APMIXED_MMPLL, "mmpll", MMPLL_CON0, MMPLL_CON3, 0xff000000,
+	    HAVE_RST_BAR | PLL_AO, BIT(23), 22, MMPLL_CON1, 24, 0, 0, 0,
+	    MMPLL_CON1, 0),
+	PLL(CLK_APMIXED_ADSPPLL, "adsppll", ADSPPLL_CON0, ADSPPLL_CON3, 0, 0, 0,
+	    22, ADSPPLL_CON1, 24, 0, 0, 0, ADSPPLL_CON1, 0),
+	PLL(CLK_APMIXED_TVDPLL, "tvdpll", TVDPLL_CON0, TVDPLL_CON3, 0, 0, 0, 22,
+	    TVDPLL_CON1, 24, 0, 0, 0, TVDPLL_CON1, 0),
+	PLL(CLK_APMIXED_APLL1, "apll1", APLL1_CON0, APLL1_CON4, 0, 0, 0, 32,
+	    APLL1_CON1, 24, APLL1_TUNER_CON0, AP_PLL_CON3, 0, APLL1_CON2, 0),
+	PLL(CLK_APMIXED_APLL2, "apll2", APLL2_CON0, APLL2_CON4, 0, 0, 0, 32,
+	    APLL2_CON1, 24, APLL2_TUNER_CON0, AP_PLL_CON3, 5, APLL2_CON2, 0),
+	PLL(CLK_APMIXED_MPLL, "mpll", MPLL_CON0, MPLL_CON3, 0, PLL_AO, 0, 22,
+	    MPLL_CON1, 24, 0, 0, 0, MPLL_CON1, 0),
+	PLL(CLK_APMIXED_IMGPLL, "imgpll", IMGPLL_CON0, IMGPLL_CON3, 0, PLL_AO,
+	    0, 22, IMGPLL_CON1, 24, 0, 0, 0, IMGPLL_CON1, 0),
+};
+
+static const struct mtk_clk_desc apmixed_desc = {
+	.plls = apmixed_plls,
+	.num_plls = ARRAY_SIZE(apmixed_plls),
+};
+
+static const struct of_device_id of_match_clk_mt6983_apmixed[] = {
+	{ .compatible = "mediatek,mt6983-apmixedsys", .data = &apmixed_desc },
+	{ /* sentinel */ }
+};
+MODULE_DEVICE_TABLE(of, of_match_clk_mt6983_apmixed);
+
+static struct platform_driver clk_mt6983_apmixed_drv = {
+	.probe = mtk_clk_simple_probe,
+	.remove = mtk_clk_simple_remove,
+	.driver = {
+		.name = "clk-mt6983-apmixed",
+		.of_match_table = of_match_clk_mt6983_apmixed,
+	},
+};
+module_platform_driver(clk_mt6983_apmixed_drv);
+
+MODULE_DESCRIPTION("MediaTek MT6983 apmixedsys clocks driver");
+MODULE_LICENSE("GPL");
diff --git a/drivers/clk/mediatek/clk-mt6983-infra_ao.c b/drivers/clk/mediatek/clk-mt6983-infra_ao.c
new file mode 100644
index 000000000000..880eb3e6781c
--- /dev/null
+++ b/drivers/clk/mediatek/clk-mt6983-infra_ao.c
@@ -0,0 +1,162 @@
+// SPDX-License-Identifier: GPL-2.0-only
+/*
+ * Copyright (c) 2026 Venkat Yadlapati <venkat.yadlapati@yahoo.com>
+ *
+ * Register layout from the MediaTek MT6983 vendor clock driver.
+ */
+
+#include <dt-bindings/clock/mediatek,mt6983-clk.h>
+#include <dt-bindings/reset/mediatek,mt6983-resets.h>
+#include <linux/clk-provider.h>
+#include <linux/mod_devicetable.h>
+#include <linux/module.h>
+#include <linux/platform_device.h>
+
+#include "clk-gate.h"
+#include "clk-mtk.h"
+#include "reset.h"
+
+static const struct mtk_gate_regs ifrao2_cg_regs = {
+	.set_ofs = 0x80,
+	.clr_ofs = 0x84,
+	.sta_ofs = 0x90,
+};
+
+#define GATE_IFRAO2(_id, _name, _parent, _shift)			\
+	GATE_MTK(_id, _name, _parent, &ifrao2_cg_regs, _shift,	\
+		 &mtk_clk_gate_ops_setclr)
+
+static const struct mtk_gate_regs ifrao3_cg_regs = {
+	.set_ofs = 0x88,
+	.clr_ofs = 0x8c,
+	.sta_ofs = 0x94,
+};
+
+#define GATE_IFRAO3(_id, _name, _parent, _shift)			\
+	GATE_MTK(_id, _name, _parent, &ifrao3_cg_regs, _shift,	\
+		 &mtk_clk_gate_ops_setclr)
+
+#define GATE_IFRAO3_FLAGS(_id, _name, _parent, _shift, _flags)	\
+	GATE_MTK_FLAGS(_id, _name, _parent, &ifrao3_cg_regs, _shift,	\
+		       &mtk_clk_gate_ops_setclr, _flags)
+
+static const struct mtk_gate_regs ifrao4_cg_regs = {
+	.set_ofs = 0xa4,
+	.clr_ofs = 0xa8,
+	.sta_ofs = 0xac,
+};
+
+#define GATE_IFRAO4(_id, _name, _parent, _shift)			\
+	GATE_MTK(_id, _name, _parent, &ifrao4_cg_regs, _shift,	\
+		 &mtk_clk_gate_ops_setclr)
+
+static const struct mtk_gate_regs ifrao5_cg_regs = {
+	.set_ofs = 0xc0,
+	.clr_ofs = 0xc4,
+	.sta_ofs = 0xc8,
+};
+
+#define GATE_IFRAO5(_id, _name, _parent, _shift)			\
+	GATE_MTK(_id, _name, _parent, &ifrao5_cg_regs, _shift,	\
+		 &mtk_clk_gate_ops_setclr)
+
+#define GATE_IFRAO5_FLAGS(_id, _name, _parent, _shift, _flags)	\
+	GATE_MTK_FLAGS(_id, _name, _parent, &ifrao5_cg_regs, _shift,	\
+		       &mtk_clk_gate_ops_setclr, _flags)
+
+static const struct mtk_gate_regs ifrao6_cg_regs = {
+	.set_ofs = 0xe0,
+	.clr_ofs = 0xe4,
+	.sta_ofs = 0xe8,
+};
+
+#define GATE_IFRAO6(_id, _name, _parent, _shift)			\
+	GATE_MTK(_id, _name, _parent, &ifrao6_cg_regs, _shift,	\
+		 &mtk_clk_gate_ops_setclr)
+
+#define GATE_IFRAO6_FLAGS(_id, _name, _parent, _shift, _flags)	\
+	GATE_MTK_FLAGS(_id, _name, _parent, &ifrao6_cg_regs, _shift,	\
+		       &mtk_clk_gate_ops_setclr, _flags)
+
+static const struct mtk_gate ifrao_clks[] = {
+	GATE_IFRAO2(CLK_IFRAO_THERM, "ifrao_therm", "axi_sel", 10),
+	GATE_IFRAO2(CLK_IFRAO_DMA, "ifrao_dma", "axi_sel", 28),
+	GATE_IFRAO3(CLK_IFRAO_TRNG, "ifrao_trng", "axi_sel", 9),
+	GATE_IFRAO3(CLK_IFRAO_CPUM, "ifrao_cpum", "axi_sel", 11),
+	GATE_IFRAO3(CLK_IFRAO_CCIF1_AP, "ifrao_ccif1_ap", "axi_sel", 12),
+	GATE_IFRAO3(CLK_IFRAO_CCIF1_MD, "ifrao_ccif1_md", "axi_sel", 13),
+	GATE_IFRAO3(CLK_IFRAO_CCIF_AP, "ifrao_ccif_ap", "axi_sel", 23),
+	GATE_IFRAO3(CLK_IFRAO_DEBUGSYS, "ifrao_debugsys", "axi_sel", 24),
+	GATE_IFRAO3(CLK_IFRAO_CCIF_MD, "ifrao_ccif_md", "axi_sel", 26),
+	/* crypto engine, used by the secure world */
+	GATE_IFRAO3_FLAGS(CLK_IFRAO_SECORE, "ifrao_secore", "dxcc_sel", 27,
+			  CLK_IS_CRITICAL),
+	/* crypto engine, used by the secure world */
+	GATE_IFRAO3_FLAGS(CLK_IFRAO_DXCC_AO, "ifrao_dxcc_ao", "dxcc_sel", 28,
+			  CLK_IS_CRITICAL),
+	GATE_IFRAO3(CLK_IFRAO_DBG_TRACE, "ifrao_dbg_trace", "axi_sel", 29),
+	GATE_IFRAO4(CLK_IFRAO_CLDMABCLK, "ifrao_cldmabclk", "axi_sel", 3),
+	GATE_IFRAO4(CLK_IFRAO_CQ_DMA, "ifrao_cq_dma", "axi_sel", 27),
+	GATE_IFRAO5(CLK_IFRAO_CCIF5_AP, "ifrao_ccif5_ap", "axi_sel", 9),
+	GATE_IFRAO5(CLK_IFRAO_CCIF5_MD, "ifrao_ccif5_md", "axi_sel", 10),
+	GATE_IFRAO5(CLK_IFRAO_CCIF2_AP, "ifrao_ccif2_ap", "axi_sel", 16),
+	GATE_IFRAO5(CLK_IFRAO_CCIF2_MD, "ifrao_ccif2_md", "axi_sel", 17),
+	GATE_IFRAO5(CLK_IFRAO_CCIF3_AP, "ifrao_ccif3_ap", "axi_sel", 18),
+	GATE_IFRAO5(CLK_IFRAO_CCIF3_MD, "ifrao_ccif3_md", "axi_sel", 19),
+	GATE_IFRAO5(CLK_IFRAO_FBIST2FPC, "ifrao_fbist2fpc", "msdc_macro_sel",
+		    24),
+	/* device APC, used by the secure world */
+	GATE_IFRAO5_FLAGS(CLK_IFRAO_DAPC_SYNC, "ifrao_dapc_sync", "axi_sel", 25,
+			  CLK_IS_CRITICAL),
+	GATE_IFRAO5(CLK_IFRAO_DPMAIF_MAIN, "ifrao_dpmaif_main",
+		    "dpmaif_main_sel", 26),
+	GATE_IFRAO5(CLK_IFRAO_CCIF4_AP, "ifrao_ccif4_ap", "axi_sel", 28),
+	GATE_IFRAO5(CLK_IFRAO_CCIF4_MD, "ifrao_ccif4_md", "axi_sel", 29),
+	GATE_IFRAO6(CLK_IFRAO_DPMAIF_26M, "ifrao_dpmaif_26m", "clk26m", 17),
+	/* memory subsystem */
+	GATE_IFRAO6_FLAGS(CLK_IFRAO_RG_HF_FMEM_SUB_CK,
+			  "ifrao_rg_hf_fmem_sub_ck", "mem_sub_sel", 29, CLK_IS_CRITICAL),
+};
+
+static u16 infra_ao_rst_ofs[] = {
+	INFRA_RST0_SET_OFFSET,
+	INFRA_RST4_SET_OFFSET,
+};
+
+static u16 infra_ao_idx_map[] = {
+	[MT6983_INFRA_RST0_THERM_CTRL_SWRST] = 0 * RST_NR_PER_BANK + 0,
+	[MT6983_INFRA_RST4_THERM_CTRL_MCU_SWRST] = 1 * RST_NR_PER_BANK + 12,
+};
+
+static const struct mtk_clk_rst_desc infra_ao_rst_desc = {
+	.version = MTK_RST_SET_CLR,
+	.rst_bank_ofs = infra_ao_rst_ofs,
+	.rst_bank_nr = ARRAY_SIZE(infra_ao_rst_ofs),
+	.rst_idx_map = infra_ao_idx_map,
+	.rst_idx_map_nr = ARRAY_SIZE(infra_ao_idx_map),
+};
+
+static const struct mtk_clk_desc ifrao_desc = {
+	.clks = ifrao_clks,
+	.num_clks = ARRAY_SIZE(ifrao_clks),
+	.rst_desc = &infra_ao_rst_desc,
+};
+
+static const struct of_device_id of_match_clk_mt6983_infra_ao[] = {
+	{ .compatible = "mediatek,mt6983-infracfg-ao", .data = &ifrao_desc },
+	{ /* sentinel */ }
+};
+MODULE_DEVICE_TABLE(of, of_match_clk_mt6983_infra_ao);
+
+static struct platform_driver clk_mt6983_infra_ao_drv = {
+	.probe = mtk_clk_simple_probe,
+	.remove = mtk_clk_simple_remove,
+	.driver = {
+		.name = "clk-mt6983-infra-ao",
+		.of_match_table = of_match_clk_mt6983_infra_ao,
+	},
+};
+module_platform_driver(clk_mt6983_infra_ao_drv);
+
+MODULE_DESCRIPTION("MediaTek MT6983 infracfg_ao clocks driver");
+MODULE_LICENSE("GPL");
diff --git a/drivers/clk/mediatek/clk-mt6983-peri_ao.c b/drivers/clk/mediatek/clk-mt6983-peri_ao.c
new file mode 100644
index 000000000000..dae43cd32cb0
--- /dev/null
+++ b/drivers/clk/mediatek/clk-mt6983-peri_ao.c
@@ -0,0 +1,170 @@
+// SPDX-License-Identifier: GPL-2.0-only
+/*
+ * Copyright (c) 2026 Venkat Yadlapati <venkat.yadlapati@yahoo.com>
+ *
+ * Register layout from the MediaTek MT6983 vendor clock driver.
+ */
+
+#include <dt-bindings/clock/mediatek,mt6983-clk.h>
+#include <linux/clk-provider.h>
+#include <linux/mod_devicetable.h>
+#include <linux/module.h>
+#include <linux/platform_device.h>
+
+#include "clk-gate.h"
+#include "clk-mtk.h"
+
+static const struct mtk_gate_regs perao0_cg_regs = {
+	.set_ofs = 0x3c,
+	.clr_ofs = 0x3c,
+	.sta_ofs = 0x3c,
+};
+
+#define GATE_PERAO0(_id, _name, _parent, _shift)			\
+	GATE_MTK(_id, _name, _parent, &perao0_cg_regs, _shift,	\
+		 &mtk_clk_gate_ops_no_setclr)
+
+static const struct mtk_gate_regs perao1_cg_regs = {
+	.set_ofs = 0x40,
+	.clr_ofs = 0x40,
+	.sta_ofs = 0x40,
+};
+
+#define GATE_PERAO1(_id, _name, _parent, _shift)			\
+	GATE_MTK(_id, _name, _parent, &perao1_cg_regs, _shift,	\
+		 &mtk_clk_gate_ops_no_setclr)
+
+#define GATE_PERAO1_FLAGS(_id, _name, _parent, _shift, _flags)	\
+	GATE_MTK_FLAGS(_id, _name, _parent, &perao1_cg_regs, _shift,	\
+		       &mtk_clk_gate_ops_no_setclr, _flags)
+
+static const struct mtk_gate_regs perao2_cg_regs = {
+	.set_ofs = 0x44,
+	.clr_ofs = 0x44,
+	.sta_ofs = 0x44,
+};
+
+#define GATE_PERAO2(_id, _name, _parent, _shift)			\
+	GATE_MTK(_id, _name, _parent, &perao2_cg_regs, _shift,	\
+		 &mtk_clk_gate_ops_no_setclr)
+
+static const struct mtk_gate perao_clks[] = {
+	GATE_PERAO0(CLK_PERAO_UART0, "perao_uart0", "uart_sel", 0),
+	GATE_PERAO0(CLK_PERAO_UART1, "perao_uart1", "uart_sel", 1),
+	GATE_PERAO0(CLK_PERAO_UART2, "perao_uart2", "uart_sel", 2),
+	GATE_PERAO0(CLK_PERAO_UART3, "perao_uart3", "uart_sel", 3),
+	GATE_PERAO0(CLK_PERAO_PWM_HCLK, "perao_pwm_hclk", "peri_hd_faxi_sel",
+		    8),
+	GATE_PERAO0(CLK_PERAO_PWM_BCLK, "perao_pwm_bclk", "pwm_sel", 9),
+	GATE_PERAO0(CLK_PERAO_PWM_FBCLK1, "perao_pwm_fbclk1", "pwm_sel", 10),
+	GATE_PERAO0(CLK_PERAO_PWM_FBCLK2, "perao_pwm_fbclk2", "pwm_sel", 11),
+	GATE_PERAO0(CLK_PERAO_PWM_FBCLK3, "perao_pwm_fbclk3", "pwm_sel", 12),
+	GATE_PERAO0(CLK_PERAO_PWM_FBCLK4, "perao_pwm_fbclk4", "pwm_sel", 13),
+	GATE_PERAO0(CLK_PERAO_BTIF_BCLK, "perao_btif_bclk", "peri_hd_faxi_sel",
+		    14),
+	GATE_PERAO0(CLK_PERAO_DISP_PWM0, "perao_disp_pwm0", "disp_pwm_sel", 15),
+	GATE_PERAO0(CLK_PERAO_DISP_PWM1, "perao_disp_pwm1", "disp_pwm_sel", 16),
+	GATE_PERAO0(CLK_PERAO_SPI0_BCLK, "perao_spi0_bclk", "spi_sel", 17),
+	GATE_PERAO0(CLK_PERAO_SPI1_BCLK, "perao_spi1_bclk", "spi_sel", 18),
+	GATE_PERAO0(CLK_PERAO_SPI2_BCLK, "perao_spi2_bclk", "spi_sel", 19),
+	GATE_PERAO0(CLK_PERAO_SPI3_BCLK, "perao_spi3_bclk", "spi_sel", 20),
+	GATE_PERAO0(CLK_PERAO_SPI4_BCLK, "perao_spi4_bclk", "spi_sel", 21),
+	GATE_PERAO0(CLK_PERAO_SPI5_BCLK, "perao_spi5_bclk", "spi_sel", 22),
+	GATE_PERAO0(CLK_PERAO_SPI6_BCLK, "perao_spi6_bclk", "spi_sel", 23),
+	GATE_PERAO0(CLK_PERAO_SPI7_BCLK, "perao_spi7_bclk", "spi_sel", 24),
+	GATE_PERAO0(CLK_PERAO_SPI0_HCLK, "perao_spi0_hclk", "peri_hd_faxi_sel",
+		    25),
+	GATE_PERAO0(CLK_PERAO_SPI1_HCLK, "perao_spi1_hclk", "peri_hd_faxi_sel",
+		    26),
+	GATE_PERAO0(CLK_PERAO_SPI2_HCLK, "perao_spi2_hclk", "peri_hd_faxi_sel",
+		    27),
+	GATE_PERAO0(CLK_PERAO_SPI3_HCLK, "perao_spi3_hclk", "peri_hd_faxi_sel",
+		    28),
+	GATE_PERAO0(CLK_PERAO_SPI4_HCLK, "perao_spi4_hclk", "peri_hd_faxi_sel",
+		    29),
+	GATE_PERAO0(CLK_PERAO_SPI5_HCLK, "perao_spi5_hclk", "peri_hd_faxi_sel",
+		    30),
+	GATE_PERAO0(CLK_PERAO_SPI6_HCLK, "perao_spi6_hclk", "peri_hd_faxi_sel",
+		    31),
+	GATE_PERAO1(CLK_PERAO_SPI7_HCLK, "perao_spi7_hclk", "peri_hd_faxi_sel",
+		    0),
+	GATE_PERAO1(CLK_PERAO_FSFLASH, "perao_fsflash", "sflash_sel", 1),
+	GATE_PERAO1(CLK_PERAO_FSFLASH_FCLK, "perao_fsflash_fclk",
+		    "peri_hd_faxi_sel", 2),
+	GATE_PERAO1(CLK_PERAO_FSFLASH_HCLK, "perao_fsflash_hclk",
+		    "peri_hd_faxi_sel", 3),
+	/* I2C bus clock, not part of the I2C binding */
+	GATE_PERAO1_FLAGS(CLK_PERAO_IIC, "perao_iic", "peri_hd_faxi_sel", 4,
+			  CLK_IS_CRITICAL),
+	GATE_PERAO1(CLK_PERAO_APDMA, "perao_apdma", "peri_hd_faxi_sel", 5),
+	/* SSUSB APB clock, not part of the MTU3/xHCI bindings */
+	GATE_PERAO1_FLAGS(CLK_PERAO_SSUSB_PCLK, "perao_ssusb_pclk",
+			  "ssusb_xhci_sel", 6, CLK_IS_CRITICAL),
+	GATE_PERAO1(CLK_PERAO_SSUSB_REF, "perao_ssusb_ref", "ssusb_xhci_sel",
+		    7),
+	GATE_PERAO1(CLK_PERAO_SSUSB_FRMCNT, "perao_ssusb_frmcnt",
+		    "ssusb_xhci_sel", 8),
+	GATE_PERAO1(CLK_PERAO_SSUSB_PHY, "perao_ssusb_phy", "ssusb_xhci_sel",
+		    9),
+	GATE_PERAO1(CLK_PERAO_SSUSB_SYS, "perao_ssusb_sys", "usb_top_sel", 10),
+	GATE_PERAO1(CLK_PERAO_SSUSB_XHCI, "perao_ssusb_xhci", "ssusb_xhci_sel",
+		    11),
+	GATE_PERAO1(CLK_PERAO_SSUSB_DMA_BUS, "perao_ssusb_dma_bus",
+		    "peri_hd_faxi_sel", 12),
+	GATE_PERAO1(CLK_PERAO_SSUSB_MCU_BUS, "perao_ssusb_mcu_bus",
+		    "peri_hd_faxi_sel", 13),
+	GATE_PERAO1(CLK_PERAO_SSUSB1_REF, "perao_ssusb1_ref", "usb_top_1p_sel",
+		    14),
+	GATE_PERAO1(CLK_PERAO_SSUSB1_FRMCNT, "perao_ssusb1_frmcnt",
+		    "ssusb_xhci_1p_sel", 15),
+	GATE_PERAO1(CLK_PERAO_SSUSB1_PHY, "perao_ssusb1_phy", "usb_top_sel",
+		    16),
+	GATE_PERAO1(CLK_PERAO_SSUSB1_SYS, "perao_ssusb1_sys", "usb_top_1p_sel",
+		    17),
+	GATE_PERAO1(CLK_PERAO_SSUSB1_XHCI, "perao_ssusb1_xhci",
+		    "ssusb_xhci_1p_sel", 18),
+	GATE_PERAO1(CLK_PERAO_SSUSB1_DMA_BUS, "perao_ssusb1_dma_bus",
+		    "peri_hd_faxi_sel", 19),
+	GATE_PERAO1(CLK_PERAO_SSUSB1_MCU_BUS, "perao_ssusb1_mcu_bus",
+		    "peri_hd_faxi_sel", 20),
+	GATE_PERAO1(CLK_PERAO_MSDC1_S, "perao_msdc1_s", "msdc30_1_sel", 21),
+	GATE_PERAO1(CLK_PERAO_MSDC1_H, "perao_msdc1_h", "peri_hd_faxi_sel", 22),
+	GATE_PERAO1(CLK_PERAO_MSDC2_S, "perao_msdc2_s", "msdc30_2_sel", 23),
+	GATE_PERAO1(CLK_PERAO_MSDC2_H, "perao_msdc2_h", "peri_hd_faxi_sel", 24),
+	GATE_PERAO1(CLK_PERAO_PCIE0_26M, "perao_pcie0_26m", "clk26m", 25),
+	GATE_PERAO1(CLK_PERAO_PCIE0_250M, "perao_pcie0_250m", "clk26m", 26),
+	GATE_PERAO1(CLK_PERAO_PCIE0_GFMUX, "perao_pcie0_gfmux", "tl_sel", 27),
+	GATE_PERAO1(CLK_PERAO_PCIE1_26M, "perao_pcie1_26m", "clk26m", 28),
+	GATE_PERAO1(CLK_PERAO_PCIE1_250M, "perao_pcie1_250m", "clk26m", 29),
+	GATE_PERAO1(CLK_PERAO_PCIE1_GFMUX, "perao_pcie1_gfmux", "tl_sel", 30),
+	GATE_PERAO1(CLK_PERAO_PCIE0_MEM, "perao_pcie0_mem", "peri_hf_fmem_sel",
+		    31),
+	GATE_PERAO2(CLK_PERAO_PCIE1_MEM, "perao_pcie1_mem", "peri_hf_fmem_sel",
+		    0),
+	GATE_PERAO2(CLK_PERAO_PCIE0_PCIE1_HCLK, "perao_pcie0_pcie1_hclk",
+		    "peri_hd_faxi_sel", 1),
+};
+
+static const struct mtk_clk_desc perao_desc = {
+	.clks = perao_clks,
+	.num_clks = ARRAY_SIZE(perao_clks),
+};
+
+static const struct of_device_id of_match_clk_mt6983_peri_ao[] = {
+	{ .compatible = "mediatek,mt6983-pericfg-ao", .data = &perao_desc },
+	{ /* sentinel */ }
+};
+MODULE_DEVICE_TABLE(of, of_match_clk_mt6983_peri_ao);
+
+static struct platform_driver clk_mt6983_peri_ao_drv = {
+	.probe = mtk_clk_simple_probe,
+	.remove = mtk_clk_simple_remove,
+	.driver = {
+		.name = "clk-mt6983-peri-ao",
+		.of_match_table = of_match_clk_mt6983_peri_ao,
+	},
+};
+module_platform_driver(clk_mt6983_peri_ao_drv);
+
+MODULE_DESCRIPTION("MediaTek MT6983 pericfg_ao clocks driver");
+MODULE_LICENSE("GPL");
diff --git a/drivers/clk/mediatek/clk-mt6983-topckgen.c b/drivers/clk/mediatek/clk-mt6983-topckgen.c
new file mode 100644
index 000000000000..8b3a7c10db89
--- /dev/null
+++ b/drivers/clk/mediatek/clk-mt6983-topckgen.c
@@ -0,0 +1,1416 @@
+// SPDX-License-Identifier: GPL-2.0-only
+/*
+ * Copyright (c) 2026 Venkat Yadlapati <venkat.yadlapati@yahoo.com>
+ *
+ * Register layout from the MediaTek MT6983 vendor clock driver.
+ */
+
+#include <dt-bindings/clock/mediatek,mt6983-clk.h>
+#include <linux/clk-provider.h>
+#include <linux/mod_devicetable.h>
+#include <linux/module.h>
+#include <linux/platform_device.h>
+
+#include "clk-mtk.h"
+#include "clk-mux.h"
+
+#define CLK_CFG_UPDATE_0		0x0004
+#define CLK_CFG_UPDATE_1		0x0008
+#define CLK_CFG_UPDATE_2		0x000c
+#define CLK_CFG_0			0x0010
+#define CLK_CFG_0_SET			0x0014
+#define CLK_CFG_0_CLR			0x0018
+#define CLK_CFG_1			0x0020
+#define CLK_CFG_1_SET			0x0024
+#define CLK_CFG_1_CLR			0x0028
+#define CLK_CFG_2			0x0030
+#define CLK_CFG_2_SET			0x0034
+#define CLK_CFG_2_CLR			0x0038
+#define CLK_CFG_3			0x0040
+#define CLK_CFG_3_SET			0x0044
+#define CLK_CFG_3_CLR			0x0048
+#define CLK_CFG_4			0x0050
+#define CLK_CFG_4_SET			0x0054
+#define CLK_CFG_4_CLR			0x0058
+#define CLK_CFG_5			0x0060
+#define CLK_CFG_5_SET			0x0064
+#define CLK_CFG_5_CLR			0x0068
+#define CLK_CFG_6			0x0070
+#define CLK_CFG_6_SET			0x0074
+#define CLK_CFG_6_CLR			0x0078
+#define CLK_CFG_7			0x0080
+#define CLK_CFG_7_SET			0x0084
+#define CLK_CFG_7_CLR			0x0088
+#define CLK_CFG_8			0x0090
+#define CLK_CFG_8_SET			0x0094
+#define CLK_CFG_8_CLR			0x0098
+#define CLK_CFG_9			0x00a0
+#define CLK_CFG_9_SET			0x00a4
+#define CLK_CFG_9_CLR			0x00a8
+#define CLK_CFG_10			0x00b0
+#define CLK_CFG_10_SET			0x00b4
+#define CLK_CFG_10_CLR			0x00b8
+#define CLK_CFG_11			0x00c0
+#define CLK_CFG_11_SET			0x00c4
+#define CLK_CFG_11_CLR			0x00c8
+#define CLK_CFG_12			0x00d0
+#define CLK_CFG_12_SET			0x00d4
+#define CLK_CFG_12_CLR			0x00d8
+#define CLK_CFG_13			0x00e0
+#define CLK_CFG_13_SET			0x00e4
+#define CLK_CFG_13_CLR			0x00e8
+#define CLK_CFG_14			0x00f0
+#define CLK_CFG_14_SET			0x00f4
+#define CLK_CFG_14_CLR			0x00f8
+#define CLK_CFG_15			0x0100
+#define CLK_CFG_15_SET			0x0104
+#define CLK_CFG_15_CLR			0x0108
+#define CLK_CFG_16			0x0110
+#define CLK_CFG_16_SET			0x0114
+#define CLK_CFG_16_CLR			0x0118
+#define CLK_CFG_17			0x0120
+#define CLK_CFG_17_SET			0x0124
+#define CLK_CFG_17_CLR			0x0128
+#define CLK_CFG_18			0x0130
+#define CLK_CFG_18_SET			0x0134
+#define CLK_CFG_18_CLR			0x0138
+#define CLK_CFG_19			0x0140
+#define CLK_CFG_19_SET			0x0144
+#define CLK_CFG_19_CLR			0x0148
+#define CLK_CFG_20			0x0150
+#define CLK_CFG_20_SET			0x0154
+#define CLK_CFG_20_CLR			0x0158
+#define CLK_CFG_21			0x0160
+#define CLK_CFG_21_SET			0x0164
+#define CLK_CFG_21_CLR			0x0168
+#define CLK_CFG_22			0x0170
+#define CLK_CFG_22_SET			0x0174
+#define CLK_CFG_22_CLR			0x0178
+#define CLK_CFG_30			0x01f0
+#define CLK_CFG_30_SET			0x01f4
+#define CLK_CFG_30_CLR			0x01f8
+#define CLK_AUDDIV_0			0x0320
+#define CLK_AUDDIV_2			0x0328
+#define CLK_AUDDIV_3			0x0334
+#define CLK_AUDDIV_4			0x0338
+
+static DEFINE_SPINLOCK(mt6983_top_lock);
+
+static const struct mtk_fixed_factor top_divs[] = {
+	FACTOR(CLK_TOP_APLL1_D2, "apll1_d2", "apll1", 1, 2),
+	FACTOR(CLK_TOP_APLL1_D4, "apll1_d4", "apll1", 1, 4),
+	FACTOR(CLK_TOP_APLL1_D8, "apll1_d8", "apll1", 1, 8),
+	FACTOR(CLK_TOP_APLL2_D2, "apll2_d2", "apll2", 1, 2),
+	FACTOR(CLK_TOP_APLL2_D4, "apll2_d4", "apll2", 1, 4),
+	FACTOR(CLK_TOP_APLL2_D8, "apll2_d8", "apll2", 1, 8),
+	FACTOR(CLK_TOP_IMGPLL_D2, "imgpll_d2", "imgpll", 1, 2),
+	FACTOR(CLK_TOP_IMGPLL_D5, "imgpll_d5", "imgpll", 1, 5),
+	FACTOR(CLK_TOP_MAINPLL_D3, "mainpll_d3", "mainpll", 1, 3),
+	FACTOR(CLK_TOP_MAINPLL_D4, "mainpll_d4", "mainpll", 1, 4),
+	FACTOR(CLK_TOP_MAINPLL_D4_D16, "mainpll_d4_d16", "mainpll", 1, 64),
+	FACTOR(CLK_TOP_MAINPLL_D4_D2, "mainpll_d4_d2", "mainpll", 1, 8),
+	FACTOR(CLK_TOP_MAINPLL_D4_D4, "mainpll_d4_d4", "mainpll", 1, 16),
+	FACTOR(CLK_TOP_MAINPLL_D4_D8, "mainpll_d4_d8", "mainpll", 1, 32),
+	FACTOR(CLK_TOP_MAINPLL_D5, "mainpll_d5", "mainpll", 1, 5),
+	FACTOR(CLK_TOP_MAINPLL_D5_D2, "mainpll_d5_d2", "mainpll", 1, 10),
+	FACTOR(CLK_TOP_MAINPLL_D5_D4, "mainpll_d5_d4", "mainpll", 1, 20),
+	FACTOR(CLK_TOP_MAINPLL_D5_D8, "mainpll_d5_d8", "mainpll", 1, 40),
+	FACTOR(CLK_TOP_MAINPLL_D6, "mainpll_d6", "mainpll", 1, 6),
+	FACTOR(CLK_TOP_MAINPLL_D6_D2, "mainpll_d6_d2", "mainpll", 1, 12),
+	FACTOR(CLK_TOP_MAINPLL_D6_D4, "mainpll_d6_d4", "mainpll", 1, 24),
+	FACTOR(CLK_TOP_MAINPLL_D6_D8, "mainpll_d6_d8", "mainpll", 1, 48),
+	FACTOR(CLK_TOP_MAINPLL_D7, "mainpll_d7", "mainpll", 1, 7),
+	FACTOR(CLK_TOP_MAINPLL_D7_D2, "mainpll_d7_d2", "mainpll", 1, 14),
+	FACTOR(CLK_TOP_MAINPLL_D7_D4, "mainpll_d7_d4", "mainpll", 1, 28),
+	FACTOR(CLK_TOP_MAINPLL_D7_D8, "mainpll_d7_d8", "mainpll", 1, 56),
+	FACTOR(CLK_TOP_MAINPLL_D9, "mainpll_d9", "mainpll", 1, 9),
+	FACTOR(CLK_TOP_MMPLL_D4, "mmpll_d4", "mmpll", 1, 4),
+	FACTOR(CLK_TOP_MMPLL_D4_D2, "mmpll_d4_d2", "mmpll", 1, 8),
+	FACTOR(CLK_TOP_MMPLL_D5, "mmpll_d5", "mmpll", 1, 5),
+	FACTOR(CLK_TOP_MMPLL_D5_D2, "mmpll_d5_d2", "mmpll", 1, 10),
+	FACTOR(CLK_TOP_MMPLL_D6, "mmpll_d6", "mmpll", 1, 6),
+	FACTOR(CLK_TOP_MMPLL_D6_D2, "mmpll_d6_d2", "mmpll", 1, 12),
+	FACTOR(CLK_TOP_MMPLL_D7, "mmpll_d7", "mmpll", 1, 7),
+	FACTOR(CLK_TOP_MMPLL_D9, "mmpll_d9", "mmpll", 1, 9),
+	FACTOR(CLK_TOP_MSDCPLL_D2, "msdcpll_d2", "msdcpll", 1, 2),
+	FACTOR(CLK_TOP_TVDPLL_D16, "tvdpll_d16", "tvdpll", 1, 16),
+	FACTOR(CLK_TOP_TVDPLL_D2, "tvdpll_d2", "tvdpll", 1, 2),
+	FACTOR(CLK_TOP_TVDPLL_D4, "tvdpll_d4", "tvdpll", 1, 4),
+	FACTOR(CLK_TOP_TVDPLL_D8, "tvdpll_d8", "tvdpll", 1, 8),
+	FACTOR(CLK_TOP_UNIVPLL_192M_D10, "univpll_192m_d10", "univpll", 1, 130),
+	FACTOR(CLK_TOP_UNIVPLL_192M_D16, "univpll_192m_d16", "univpll", 1, 208),
+	FACTOR(CLK_TOP_UNIVPLL_192M_D2, "univpll_192m_d2", "univpll", 1, 26),
+	FACTOR(CLK_TOP_UNIVPLL_192M_D32, "univpll_192m_d32", "univpll", 1, 416),
+	FACTOR(CLK_TOP_UNIVPLL_192M_D8, "univpll_192m_d8", "univpll", 1, 104),
+	FACTOR(CLK_TOP_UNIVPLL_D3, "univpll_d3", "univpll", 1, 3),
+	FACTOR(CLK_TOP_UNIVPLL_D4, "univpll_d4", "univpll", 1, 4),
+	FACTOR(CLK_TOP_UNIVPLL_D4_D2, "univpll_d4_d2", "univpll", 1, 8),
+	FACTOR(CLK_TOP_UNIVPLL_D4_D4, "univpll_d4_d4", "univpll", 1, 16),
+	FACTOR(CLK_TOP_UNIVPLL_D4_D8, "univpll_d4_d8", "univpll", 1, 32),
+	FACTOR(CLK_TOP_UNIVPLL_D5, "univpll_d5", "univpll", 1, 5),
+	FACTOR(CLK_TOP_UNIVPLL_D5_D2, "univpll_d5_d2", "univpll", 1, 10),
+	FACTOR(CLK_TOP_UNIVPLL_D5_D4, "univpll_d5_d4", "univpll", 1, 20),
+	FACTOR(CLK_TOP_UNIVPLL_D6, "univpll_d6", "univpll", 1, 6),
+	FACTOR(CLK_TOP_UNIVPLL_D6_D16, "univpll_d6_d16", "univpll", 1, 96),
+	FACTOR(CLK_TOP_UNIVPLL_D6_D2, "univpll_d6_d2", "univpll", 1, 12),
+	FACTOR(CLK_TOP_UNIVPLL_D6_D4, "univpll_d6_d4", "univpll", 1, 24),
+	FACTOR(CLK_TOP_UNIVPLL_D6_D8, "univpll_d6_d8", "univpll", 1, 48),
+	FACTOR(CLK_TOP_UNIVPLL_D7, "univpll_d7", "univpll", 1, 7),
+	FACTOR(CLK_TOP_OSC_D10, "osc_d10", "ulposc", 1, 10),
+	FACTOR(CLK_TOP_OSC_D16, "osc_d16", "ulposc", 1, 16),
+	FACTOR(CLK_TOP_OSC_D2, "osc_d2", "ulposc", 1, 2),
+	FACTOR(CLK_TOP_OSC_D4, "osc_d4", "ulposc", 1, 4),
+	FACTOR(CLK_TOP_OSC_D7, "osc_d7", "ulposc", 1, 7),
+	FACTOR(CLK_TOP_OSC_D8, "osc_d8", "ulposc", 1, 8),
+};
+
+static const char * const peri_hd_faxi_parents[] = {
+	"clk26m",
+	"mainpll_d4_d4",
+	"mainpll_d7_d2",
+	"mainpll_d4_d2",
+	"mainpll_d5_d2",
+	"mainpll_d6_d2",
+	"osc_d4",
+};
+
+static const char * const ufs_hd_haxi_parents[] = {
+	"clk13m",
+	"mainpll_d4_d8",
+	"mainpll_d7_d4",
+	"mainpll_d4_d4",
+	"mainpll_d5_d4",
+	"mainpll_d6_d4",
+	"osc_d8",
+};
+
+static const char * const bus_aximem_parents[] = {
+	"clk26m",
+	"mainpll_d7_d2",
+	"mainpll_d5_d2",
+	"mainpll_d4_d2",
+	"mainpll_d6",
+};
+
+static const char * const axi_parents[] = {
+	"clk26m",
+	"mainpll_d4_d4",
+	"mainpll_d7_d2",
+	"mainpll_d4_d2",
+	"mainpll_d5_d2",
+	"mainpll_d6_d2",
+	"osc_d4",
+};
+
+static const char * const disp0_parents[] = {
+	"clk26m",
+	"univpll_d6_d2",
+	"mainpll_d5_d2",
+	"mmpll_d6_d2",
+	"univpll_d5_d2",
+	"univpll_d4_d2",
+	"mmpll_d7",
+	"univpll_d6",
+	"mainpll_d5",
+	"mainpll_d4",
+	"tvdpll",
+	"univpll_d4",
+	"mmpll_d4",
+	"mmpll_d5_d2",
+};
+
+static const char * const disp1_parents[] = {
+	"clk26m",
+	"univpll_d6_d2",
+	"mainpll_d5_d2",
+	"mmpll_d6_d2",
+	"univpll_d5_d2",
+	"univpll_d4_d2",
+	"mmpll_d7",
+	"univpll_d6",
+	"mainpll_d5",
+	"mainpll_d4",
+	"tvdpll",
+	"univpll_d4",
+	"mmpll_d4",
+	"mmpll_d5_d2",
+};
+
+static const char * const mdp0_parents[] = {
+	"clk26m",
+	"mainpll_d5_d2",
+	"mmpll_d6_d2",
+	"mainpll_d4_d2",
+	"mmpll_d4_d2",
+	"mainpll_d6",
+	"univpll_d6",
+	"mainpll_d5",
+	"mainpll_d4",
+	"tvdpll",
+	"univpll_d4",
+	"mmpll_d4",
+	"mmpll_d5_d2",
+};
+
+static const char * const mdp1_parents[] = {
+	"clk26m",
+	"mainpll_d5_d2",
+	"mmpll_d6_d2",
+	"mainpll_d4_d2",
+	"mmpll_d4_d2",
+	"mainpll_d6",
+	"univpll_d6",
+	"mainpll_d5",
+	"mainpll_d4",
+	"tvdpll",
+	"univpll_d4",
+	"mmpll_d4",
+	"mmpll_d5_d2",
+};
+
+static const char * const mminfra_parents[] = {
+	"clk26m",
+	"osc_d2",
+	"mainpll_d5_d2",
+	"mmpll_d6_d2",
+	"mainpll_d4_d2",
+	"mmpll_d4_d2",
+	"univpll_d6",
+	"mainpll_d5",
+	"univpll_d5",
+	"mainpll_d4",
+	"univpll_d4",
+	"mmpll_d4",
+	"mmpll_d5_d2",
+};
+
+static const char * const mmup_parents[] = {
+	"clk26m",
+	"mainpll_d5_d2",
+	"mmpll_d4_d2",
+	"univpll_d4",
+	"mmpll_d4",
+	"mainpll_d3",
+};
+
+static const char * const dsp_parents[] = {
+	"clk26m",
+	"univpll_d6_d2",
+	"univpll_d4_d2",
+	"univpll_d5",
+	"univpll_d4",
+	"mmpll_d4",
+	"mainpll_d3",
+	"univpll_d3",
+};
+
+static const char * const dsp1_parents[] = {
+	"clk26m",
+	"univpll_d6_d2",
+	"mainpll_d4_d2",
+	"univpll_d5",
+	"mmpll_d5",
+	"univpll_d4",
+	"mainpll_d3",
+	"univpll_d3",
+};
+
+static const char * const dsp2_parents[] = {
+	"clk26m",
+	"univpll_d6_d2",
+	"mainpll_d4_d2",
+	"univpll_d5",
+	"mmpll_d5",
+	"univpll_d4",
+	"mainpll_d3",
+	"univpll_d3",
+};
+
+static const char * const dsp3_parents[] = {
+	"clk26m",
+	"univpll_d6_d2",
+	"mainpll_d4_d2",
+	"univpll_d5",
+	"mmpll_d5",
+	"univpll_d4",
+	"mainpll_d3",
+	"univpll_d3",
+};
+
+static const char * const dsp4_parents[] = {
+	"clk26m",
+	"univpll_d6_d2",
+	"univpll_d4_d2",
+	"mainpll_d4",
+	"univpll_d4",
+	"mmpll_d4",
+	"mainpll_d3",
+	"univpll_d3",
+};
+
+static const char * const dsp5_parents[] = {
+	"clk26m",
+	"univpll_d6_d2",
+	"univpll_d4_d2",
+	"mainpll_d4",
+	"univpll_d4",
+	"mmpll_d4",
+	"mainpll_d3",
+	"univpll_d3",
+};
+
+static const char * const dsp6_parents[] = {
+	"clk26m",
+	"univpll_d6_d2",
+	"univpll_d4_d2",
+	"mainpll_d4",
+	"univpll_d4",
+	"mmpll_d4",
+	"mainpll_d3",
+	"univpll_d3",
+};
+
+static const char * const dsp7_parents[] = {
+	"clk26m",
+	"univpll_d6_d2",
+	"univpll_d4_d2",
+	"univpll_d5",
+	"univpll_d4",
+	"mmpll_d4",
+	"mainpll_d3",
+	"univpll_d3",
+};
+
+static const char * const ipu_if_parents[] = {
+	"clk26m",
+	"univpll_d6_d2",
+	"univpll_d5_d2",
+	"mainpll_d4_d2",
+	"mainpll_d6",
+	"univpll_d5",
+	"univpll_d4",
+	"mmpll_d4",
+};
+
+static const char * const mfg_ref_parents[] = {
+	"clk26m",
+	"univpll_d6",
+	"mainpll_d5_d2",
+};
+
+static const char * const mfgsc_ref_parents[] = {
+	"clk26m",
+	"univpll_d6",
+	"mainpll_d5_d2",
+};
+
+static const char * const camtg_parents[] = {
+	"clk26m",
+	"univpll_192m_d8",
+	"univpll_d6_d8",
+	"osc_d10",
+	"univpll_d6_d16",
+	"clk13m",
+	"univpll_192m_d16",
+	"univpll_192m_d32",
+	"univpll_192m_d10",
+};
+
+static const char * const camtg2_parents[] = {
+	"clk26m",
+	"univpll_192m_d8",
+	"univpll_d6_d8",
+	"osc_d10",
+	"univpll_d6_d16",
+	"clk13m",
+	"univpll_192m_d16",
+	"univpll_192m_d32",
+	"univpll_192m_d10",
+};
+
+static const char * const camtg3_parents[] = {
+	"clk26m",
+	"univpll_192m_d8",
+	"univpll_d6_d8",
+	"osc_d10",
+	"univpll_d6_d16",
+	"clk13m",
+	"univpll_192m_d16",
+	"univpll_192m_d32",
+	"univpll_192m_d10",
+};
+
+static const char * const camtg4_parents[] = {
+	"clk26m",
+	"univpll_192m_d8",
+	"univpll_d6_d8",
+	"osc_d10",
+	"univpll_d6_d16",
+	"clk13m",
+	"univpll_192m_d16",
+	"univpll_192m_d32",
+	"univpll_192m_d10",
+};
+
+static const char * const camtg5_parents[] = {
+	"clk26m",
+	"univpll_192m_d8",
+	"univpll_d6_d8",
+	"osc_d10",
+	"univpll_d6_d16",
+	"clk13m",
+	"univpll_192m_d16",
+	"univpll_192m_d32",
+	"univpll_192m_d10",
+};
+
+static const char * const camtg6_parents[] = {
+	"clk26m",
+	"univpll_192m_d8",
+	"univpll_d6_d8",
+	"osc_d10",
+	"univpll_d6_d16",
+	"clk13m",
+	"univpll_192m_d16",
+	"univpll_192m_d32",
+	"univpll_192m_d10",
+};
+
+static const char * const camtg7_parents[] = {
+	"clk26m",
+	"univpll_192m_d8",
+	"univpll_d6_d8",
+	"osc_d10",
+	"univpll_d6_d16",
+	"clk13m",
+	"univpll_192m_d16",
+	"univpll_192m_d32",
+	"univpll_192m_d10",
+};
+
+static const char * const camtg8_parents[] = {
+	"clk26m",
+	"univpll_192m_d8",
+	"univpll_d6_d8",
+	"osc_d10",
+	"univpll_d6_d16",
+	"clk13m",
+	"univpll_192m_d16",
+	"univpll_192m_d32",
+	"univpll_192m_d10",
+};
+
+static const char * const uart_parents[] = {
+	"clk26m",
+	"univpll_d6_d8",
+};
+
+static const char * const spi_parents[] = {
+	"clk26m",
+	"univpll_d6_d2",
+	"mainpll_d6_d2",
+	"univpll_d4_d4",
+	"mainpll_d4_d4",
+	"univpll_d5_d4",
+	"univpll_d6_d4",
+	"mainpll_d7_d4",
+};
+
+static const char * const msdc50_0_hclk_parents[] = {
+	"clk26m",
+	"mainpll_d4_d2",
+	"mainpll_d6_d2",
+};
+
+static const char * const msdc_macro_parents[] = {
+	"clk26m",
+	"msdcpll",
+	"univpll_d4_d2",
+};
+
+static const char * const msdc30_1_parents[] = {
+	"clk26m",
+	"univpll_d6_d2",
+	"mainpll_d6_d2",
+	"mainpll_d7_d2",
+	"msdcpll_d2",
+};
+
+static const char * const msdc30_2_parents[] = {
+	"clk26m",
+	"univpll_d6_d2",
+	"mainpll_d6_d2",
+	"mainpll_d7_d2",
+	"msdcpll_d2",
+};
+
+static const char * const audio_parents[] = {
+	"clk26m",
+	"mainpll_d5_d8",
+	"mainpll_d7_d8",
+	"mainpll_d4_d16",
+};
+
+static const char * const aud_intbus_parents[] = {
+	"clk26m",
+	"mainpll_d4_d4",
+	"mainpll_d7_d4",
+};
+
+static const char * const pwrap_ulposc_parents[] = {
+	"osc_d10",
+	"clk26m",
+	"osc_d4",
+	"osc_d7",
+	"osc_d8",
+	"osc_d16",
+};
+
+static const char * const atb_parents[] = {
+	"clk26m",
+	"mainpll_d4_d2",
+	"mainpll_d5_d2",
+};
+
+static const char * const dp_parents[] = {
+	"clk26m",
+	"tvdpll_d2",
+	"tvdpll_d4",
+	"tvdpll_d8",
+	"tvdpll_d16",
+};
+
+static const char * const disp_pwm_parents[] = {
+	"clk26m",
+	"univpll_d6_d4",
+	"osc_d2",
+	"osc_d4",
+	"osc_d16",
+	"univpll_d5_d4",
+	"mainpll_d4_d4",
+};
+
+static const char * const usb_top_parents[] = {
+	"clk26m",
+	"univpll_d5_d4",
+	"univpll_d6_d4",
+	"univpll_d5_d2",
+};
+
+static const char * const ssusb_xhci_parents[] = {
+	"clk26m",
+	"univpll_d5_d4",
+	"univpll_d6_d4",
+	"univpll_d5_d2",
+};
+
+static const char * const usb_top_1p_parents[] = {
+	"clk26m",
+	"univpll_d5_d4",
+	"univpll_d6_d4",
+	"univpll_d5_d2",
+};
+
+static const char * const ssusb_xhci_1p_parents[] = {
+	"clk26m",
+	"univpll_d5_d4",
+	"univpll_d6_d4",
+	"univpll_d5_d2",
+};
+
+static const char * const i2c_parents[] = {
+	"clk26m",
+	"mainpll_d4_d8",
+	"univpll_d5_d4",
+	"mainpll_d4_d4",
+};
+
+static const char * const seninf_parents[] = {
+	"clk26m",
+	"osc_d2",
+	"univpll_d6_d2",
+	"mainpll_d4_d2",
+	"univpll_d4_d2",
+	"univpll_d7",
+	"mmpll_d6",
+	"univpll_d5",
+};
+
+static const char * const seninf1_parents[] = {
+	"clk26m",
+	"osc_d2",
+	"univpll_d6_d2",
+	"mainpll_d4_d2",
+	"univpll_d4_d2",
+	"univpll_d7",
+	"mmpll_d6",
+	"univpll_d5",
+};
+
+static const char * const seninf2_parents[] = {
+	"clk26m",
+	"osc_d2",
+	"univpll_d6_d2",
+	"mainpll_d4_d2",
+	"univpll_d4_d2",
+	"univpll_d7",
+	"mmpll_d6",
+	"univpll_d5",
+};
+
+static const char * const seninf3_parents[] = {
+	"clk26m",
+	"osc_d2",
+	"univpll_d6_d2",
+	"mainpll_d4_d2",
+	"univpll_d4_d2",
+	"univpll_d7",
+	"mmpll_d6",
+	"univpll_d5",
+};
+
+static const char * const seninf4_parents[] = {
+	"clk26m",
+	"osc_d2",
+	"univpll_d6_d2",
+	"mainpll_d4_d2",
+	"univpll_d4_d2",
+	"univpll_d7",
+	"mmpll_d6",
+	"univpll_d5",
+};
+
+static const char * const seninf5_parents[] = {
+	"clk26m",
+	"osc_d2",
+	"univpll_d6_d2",
+	"mainpll_d4_d2",
+	"univpll_d4_d2",
+	"univpll_d7",
+	"mmpll_d6",
+	"univpll_d5",
+};
+
+static const char * const dxcc_parents[] = {
+	"clk26m",
+	"mainpll_d4_d2",
+	"mainpll_d4_d4",
+	"mainpll_d4_d8",
+};
+
+static const char * const aud_engen1_parents[] = {
+	"clk26m",
+	"apll1_d2",
+	"apll1_d4",
+	"apll1_d8",
+};
+
+static const char * const aud_engen2_parents[] = {
+	"clk26m",
+	"apll2_d2",
+	"apll2_d4",
+	"apll2_d8",
+};
+
+static const char * const aes_ufsfde_parents[] = {
+	"clk26m",
+	"mainpll_d4",
+	"mainpll_d4_d2",
+	"mainpll_d6",
+	"mainpll_d4_d4",
+	"univpll_d4_d2",
+	"univpll_d6",
+};
+
+static const char * const ufs_parents[] = {
+	"clk26m",
+	"mainpll_d4_d4",
+	"mainpll_d4_d8",
+	"univpll_d4_d4",
+	"mainpll_d6_d2",
+	"mainpll_d5_d2",
+	"msdcpll_d2",
+	"univpll_d6_d2",
+};
+
+static const char * const ufs_mbist_parents[] = {
+	"clk26m",
+	"mainpll_d4_d2",
+	"univpll_d4_d2",
+	"tvdpll_d2",
+};
+
+static const char * const pextp_mbist_parents[] = {
+	"clk26m",
+	"mmpll_d6_d2",
+	"mainpll_d9",
+	"univpll_d5_d2",
+};
+
+static const char * const aud_1_parents[] = {
+	"clk26m",
+	"apll1",
+};
+
+static const char * const venc_parents[] = {
+	"clk26m",
+	"mmpll_d4_d2",
+	"mainpll_d6",
+	"univpll_d4_d2",
+	"mainpll_d4_d2",
+	"univpll_d6",
+	"mmpll_d6",
+	"mainpll_d5_d2",
+	"mainpll_d6_d2",
+	"mmpll_d9",
+	"mmpll_d4",
+	"mainpll_d4",
+	"univpll_d4",
+	"univpll_d5",
+	"univpll_d5_d2",
+	"mainpll_d5",
+};
+
+static const char * const aud_2_parents[] = {
+	"clk26m",
+	"apll2",
+};
+
+static const char * const adsp_parents[] = {
+	"clk26m",
+	"mainpll_d6",
+	"mainpll_d5_d2",
+	"univpll_d4_d4",
+	"univpll_d4",
+	"univpll_d6",
+	"ulposc",
+	"adsppll",
+};
+
+static const char * const dpmaif_main_parents[] = {
+	"clk26m",
+	"mainpll_d5",
+	"univpll_d6",
+	"univpll_d4_d4",
+	"mainpll_d6",
+	"mainpll_d4_d2",
+	"univpll_d4_d2",
+};
+
+static const char * const vdec_parents[] = {
+	"clk26m",
+	"univpll_192m_d2",
+	"univpll_d5_d4",
+	"mainpll_d5",
+	"mainpll_d5_d2",
+	"mmpll_d6_d2",
+	"mainpll_d4_d2",
+	"univpll_d5_d2",
+	"univpll_d7",
+	"mmpll_d7",
+	"mmpll_d6",
+	"univpll_d6",
+	"tvdpll",
+	"imgpll_d2",
+	"mmpll_d4_d2",
+};
+
+static const char * const pwm_parents[] = {
+	"clk26m",
+	"univpll_d4_d8",
+};
+
+static const char * const audio_h_parents[] = {
+	"clk26m",
+	"univpll_d7",
+	"apll1",
+	"apll2",
+};
+
+static const char * const mcupm_parents[] = {
+	"clk26m",
+	"mainpll_d5_d2",
+	"mainpll_d6_d2",
+};
+
+static const char * const spmi_p_mst_parents[] = {
+	"clk26m",
+	"clk13m",
+	"osc_d8",
+	"osc_d10",
+	"osc_d16",
+	"osc_d7",
+	"clk32k",
+	"mainpll_d7_d8",
+	"mainpll_d6_d8",
+	"mainpll_d5_d8",
+};
+
+static const char * const spmi_m_mst_parents[] = {
+	"clk26m",
+	"clk13m",
+	"osc_d8",
+	"osc_d10",
+	"osc_d16",
+	"osc_d7",
+	"clk32k",
+	"mainpll_d7_d8",
+	"mainpll_d6_d8",
+	"mainpll_d5_d8",
+};
+
+static const char * const tl_parents[] = {
+	"clk26m",
+	"univpll_d5_d4",
+	"mainpll_d4_d4",
+};
+
+static const char * const mem_sub_parents[] = {
+	"clk26m",
+	"univpll_d4_d4",
+	"osc_d2",
+	"mainpll_d5_d2",
+	"mainpll_d4_d2",
+	"mainpll_d6",
+	"mmpll_d7",
+	"mainpll_d5",
+	"univpll_d5",
+	"mainpll_d4",
+	"univpll_d4",
+};
+
+static const char * const peri_hf_fmem_parents[] = {
+	"clk26m",
+	"univpll_d4_d4",
+	"mainpll_d5_d2",
+	"mainpll_d4_d2",
+	"mainpll_d6",
+	"univpll_d6",
+	"univpll_d5",
+	"mainpll_d4",
+};
+
+static const char * const ufs_hf_fmem_parents[] = {
+	"clk26m",
+	"univpll_d4_d4",
+	"mainpll_d5_d2",
+	"mainpll_d4_d2",
+	"mainpll_d6",
+	"univpll_d6",
+	"univpll_d5",
+	"mainpll_d4",
+};
+
+static const char * const aes_msdcfde_parents[] = {
+	"clk26m",
+	"mainpll_d4_d2",
+	"mainpll_d6",
+	"mainpll_d4_d4",
+	"univpll_d4_d2",
+	"univpll_d6",
+};
+
+static const char * const dsi_occ_parents[] = {
+	"clk26m",
+	"mainpll_d6_d2",
+	"univpll_d5_d2",
+	"univpll_d4_d2",
+};
+
+static const char * const dptx_parents[] = {
+	"clk26m",
+	"mainpll_d7_d4",
+	"mainpll_d7_d2",
+};
+
+static const char * const ccu_ahb_parents[] = {
+	"clk26m",
+	"osc_d2",
+	"tvdpll",
+	"mainpll_d4",
+	"univpll_d5",
+	"univpll_d6",
+	"univpll_d4_d2",
+	"mainpll_d4_d2",
+};
+
+static const char * const ap2conn_host_parents[] = {
+	"clk26m",
+	"mainpll_d7_d4",
+};
+
+static const char * const img1_parents[] = {
+	"clk26m",
+	"imgpll_d2",
+	"univpll_d4",
+	"mainpll_d4",
+	"mmpll_d6",
+	"univpll_d6",
+	"mmpll_d7",
+	"mmpll_d4_d2",
+	"univpll_d4_d2",
+	"mainpll_d4_d2",
+	"imgpll_d5",
+	"mmpll_d6_d2",
+};
+
+static const char * const ipe_parents[] = {
+	"clk26m",
+	"imgpll_d2",
+	"mainpll_d4",
+	"mmpll_d6",
+	"univpll_d6",
+	"mainpll_d6",
+	"mmpll_d4_d2",
+	"univpll_d4_d2",
+	"mainpll_d4_d2",
+	"mmpll_d6_d2",
+};
+
+static const char * const cam_parents[] = {
+	"clk26m",
+	"mainpll_d4",
+	"mmpll_d4",
+	"univpll_d4",
+	"mmpll_d6",
+	"univpll_d6",
+	"mmpll_d7",
+	"univpll_d4_d2",
+	"mainpll_d4_d2",
+	"osc_d2",
+};
+
+static const char * const ccusys_parents[] = {
+	"clk26m",
+	"osc_d2",
+	"mmpll_d6",
+	"mainpll_d4",
+	"univpll_d5",
+	"univpll_d6",
+	"univpll_d4_d2",
+	"mainpll_d4_d2",
+};
+
+static const char * const camtm_parents[] = {
+	"clk26m",
+	"osc_d2",
+	"univpll_d6_d2",
+	"univpll_d6_d4",
+};
+
+static const char * const sflash_parents[] = {
+	"clk26m",
+	"mainpll_d7_d8",
+	"univpll_d6_d8",
+};
+
+static const char * const mcu_acp_parents[] = {
+	"clk26m",
+	"mainpll_d7_d2",
+	"mmpll_d5_d2",
+	"mmpll_d7",
+	"mainpll_d4",
+	"univpll_d4",
+};
+
+static const char * const tl_ck_parents[] = {
+	"clk26m",
+	"univpll_d5_d4",
+	"mainpll_d4_d4",
+};
+
+static const char * const mfg_0_parents[] = {
+	"mfg_ref_sel",
+	"mfgpll",
+};
+
+static const char * const mfg_1_parents[] = {
+	"mfgsc_ref_sel",
+	"mfgscpll",
+};
+
+static const char * const apll_i2s0_mck_parents[] = {
+	"aud_1_sel",
+	"aud_2_sel",
+};
+
+static const char * const apll_i2s1_mck_parents[] = {
+	"aud_1_sel",
+	"aud_2_sel",
+};
+
+static const char * const apll_i2s2_mck_parents[] = {
+	"aud_1_sel",
+	"aud_2_sel",
+};
+
+static const char * const apll_i2s3_mck_parents[] = {
+	"aud_1_sel",
+	"aud_2_sel",
+};
+
+static const char * const apll_i2s4_mck_parents[] = {
+	"aud_1_sel",
+	"aud_2_sel",
+};
+
+static const char * const apll_i2s5_mck_parents[] = {
+	"aud_1_sel",
+	"aud_2_sel",
+};
+
+static const char * const apll_i2s6_mck_parents[] = {
+	"aud_1_sel",
+	"aud_2_sel",
+};
+
+static const char * const apll_i2s7_mck_parents[] = {
+	"aud_1_sel",
+	"aud_2_sel",
+};
+
+static const char * const apll_i2s8_mck_parents[] = {
+	"aud_1_sel",
+	"aud_2_sel",
+};
+
+static const char * const apll_i2s9_mck_parents[] = {
+	"aud_1_sel",
+	"aud_2_sel",
+};
+
+static const struct mtk_mux top_muxes[] = {
+	/* peripheral bus */
+	MUX_GATE_CLR_SET_UPD_FLAGS(CLK_TOP_PERI_HD_FAXI, "peri_hd_faxi_sel",
+				   peri_hd_faxi_parents, CLK_CFG_0, CLK_CFG_0_SET, CLK_CFG_0_CLR,
+				   8, 3, 15, CLK_CFG_UPDATE_0, 1,
+				   CLK_IS_CRITICAL | CLK_SET_RATE_PARENT),
+	MUX_GATE_CLR_SET_UPD(CLK_TOP_UFS_HD_HAXI, "ufs_hd_haxi_sel",
+			     ufs_hd_haxi_parents, CLK_CFG_0, CLK_CFG_0_SET, CLK_CFG_0_CLR,
+			     16, 3, 23, CLK_CFG_UPDATE_0, 2),
+	/* main bus */
+	MUX_GATE_CLR_SET_UPD_FLAGS(CLK_TOP_BUS_AXIMEM, "bus_aximem_sel",
+				   bus_aximem_parents, CLK_CFG_0, CLK_CFG_0_SET, CLK_CFG_0_CLR, 24,
+				   3, 31, CLK_CFG_UPDATE_0, 3,
+				   CLK_IS_CRITICAL | CLK_SET_RATE_PARENT),
+	/* main bus */
+	MUX_GATE_CLR_SET_UPD_FLAGS(CLK_TOP_AXI, "axi_sel", axi_parents,
+				   CLK_CFG_0, CLK_CFG_0_SET, CLK_CFG_0_CLR, 0, 3, 7,
+				   CLK_CFG_UPDATE_0, 0, CLK_IS_CRITICAL | CLK_SET_RATE_PARENT),
+	MUX_GATE_CLR_SET_UPD(CLK_TOP_DISP0, "disp0_sel", disp0_parents,
+			     CLK_CFG_1, CLK_CFG_1_SET, CLK_CFG_1_CLR, 0, 4, 7,
+			     CLK_CFG_UPDATE_0, 4),
+	MUX_GATE_CLR_SET_UPD(CLK_TOP_DISP1, "disp1_sel", disp1_parents,
+			     CLK_CFG_1, CLK_CFG_1_SET, CLK_CFG_1_CLR, 8, 4, 15,
+			     CLK_CFG_UPDATE_0, 5),
+	MUX_GATE_CLR_SET_UPD(CLK_TOP_MDP0, "mdp0_sel", mdp0_parents, CLK_CFG_1,
+			     CLK_CFG_1_SET, CLK_CFG_1_CLR, 16, 4, 23, CLK_CFG_UPDATE_0, 6),
+	MUX_GATE_CLR_SET_UPD(CLK_TOP_MDP1, "mdp1_sel", mdp1_parents, CLK_CFG_1,
+			     CLK_CFG_1_SET, CLK_CFG_1_CLR, 24, 4, 31, CLK_CFG_UPDATE_0, 7),
+	/*
+	 * Multimedia infrastructure bus: every display, camera and video
+	 * register goes through it. Not modelled as a power domain yet.
+	 */
+	MUX_GATE_CLR_SET_UPD_FLAGS(CLK_TOP_MMINFRA, "mminfra_sel", mminfra_parents,
+				   CLK_CFG_2, CLK_CFG_2_SET, CLK_CFG_2_CLR, 0, 4, 7,
+				   CLK_CFG_UPDATE_0, 8, CLK_IS_CRITICAL),
+	MUX_GATE_CLR_SET_UPD(CLK_TOP_MMUP, "mmup_sel", mmup_parents, CLK_CFG_2,
+			     CLK_CFG_2_SET, CLK_CFG_2_CLR, 8, 3, 15, CLK_CFG_UPDATE_0, 9),
+	MUX_GATE_CLR_SET_UPD(CLK_TOP_DSP, "dsp_sel", dsp_parents, CLK_CFG_2,
+			     CLK_CFG_2_SET, CLK_CFG_2_CLR, 16, 3, 23, CLK_CFG_UPDATE_0, 10),
+	MUX_GATE_CLR_SET_UPD(CLK_TOP_DSP1, "dsp1_sel", dsp1_parents, CLK_CFG_2,
+			     CLK_CFG_2_SET, CLK_CFG_2_CLR, 24, 3, 31, CLK_CFG_UPDATE_0, 11),
+	MUX_GATE_CLR_SET_UPD(CLK_TOP_DSP2, "dsp2_sel", dsp2_parents, CLK_CFG_3,
+			     CLK_CFG_3_SET, CLK_CFG_3_CLR, 0, 3, 7, CLK_CFG_UPDATE_0, 12),
+	MUX_GATE_CLR_SET_UPD(CLK_TOP_DSP3, "dsp3_sel", dsp3_parents, CLK_CFG_3,
+			     CLK_CFG_3_SET, CLK_CFG_3_CLR, 8, 3, 15, CLK_CFG_UPDATE_0, 13),
+	MUX_GATE_CLR_SET_UPD(CLK_TOP_DSP4, "dsp4_sel", dsp4_parents, CLK_CFG_3,
+			     CLK_CFG_3_SET, CLK_CFG_3_CLR, 16, 3, 23, CLK_CFG_UPDATE_0, 14),
+	MUX_GATE_CLR_SET_UPD(CLK_TOP_DSP5, "dsp5_sel", dsp5_parents, CLK_CFG_3,
+			     CLK_CFG_3_SET, CLK_CFG_3_CLR, 24, 3, 31, CLK_CFG_UPDATE_0, 15),
+	MUX_GATE_CLR_SET_UPD(CLK_TOP_DSP6, "dsp6_sel", dsp6_parents, CLK_CFG_4,
+			     CLK_CFG_4_SET, CLK_CFG_4_CLR, 0, 3, 7, CLK_CFG_UPDATE_0, 16),
+	MUX_GATE_CLR_SET_UPD(CLK_TOP_DSP7, "dsp7_sel", dsp7_parents, CLK_CFG_4,
+			     CLK_CFG_4_SET, CLK_CFG_4_CLR, 8, 3, 15, CLK_CFG_UPDATE_0, 17),
+	MUX_GATE_CLR_SET_UPD(CLK_TOP_IPU_IF, "ipu_if_sel", ipu_if_parents,
+			     CLK_CFG_4, CLK_CFG_4_SET, CLK_CFG_4_CLR, 16, 3, 23,
+			     CLK_CFG_UPDATE_0, 18),
+	MUX_GATE_CLR_SET_UPD(CLK_TOP_MFG_REF, "mfg_ref_sel", mfg_ref_parents,
+			     CLK_CFG_4, CLK_CFG_4_SET, CLK_CFG_4_CLR, 24, 2, 31,
+			     CLK_CFG_UPDATE_0, 19),
+	MUX_GATE_CLR_SET_UPD(CLK_TOP_MFGSC_REF, "mfgsc_ref_sel",
+			     mfgsc_ref_parents, CLK_CFG_5, CLK_CFG_5_SET, CLK_CFG_5_CLR, 0,
+			     2, 7, CLK_CFG_UPDATE_0, 20),
+	MUX_GATE_CLR_SET_UPD(CLK_TOP_CAMTG, "camtg_sel", camtg_parents,
+			     CLK_CFG_5, CLK_CFG_5_SET, CLK_CFG_5_CLR, 8, 4, 15,
+			     CLK_CFG_UPDATE_0, 21),
+	MUX_GATE_CLR_SET_UPD(CLK_TOP_CAMTG2, "camtg2_sel", camtg2_parents,
+			     CLK_CFG_5, CLK_CFG_5_SET, CLK_CFG_5_CLR, 16, 4, 23,
+			     CLK_CFG_UPDATE_0, 22),
+	MUX_GATE_CLR_SET_UPD(CLK_TOP_CAMTG3, "camtg3_sel", camtg3_parents,
+			     CLK_CFG_5, CLK_CFG_5_SET, CLK_CFG_5_CLR, 24, 4, 31,
+			     CLK_CFG_UPDATE_0, 23),
+	MUX_GATE_CLR_SET_UPD(CLK_TOP_CAMTG4, "camtg4_sel", camtg4_parents,
+			     CLK_CFG_6, CLK_CFG_6_SET, CLK_CFG_6_CLR, 0, 4, 7,
+			     CLK_CFG_UPDATE_0, 24),
+	MUX_GATE_CLR_SET_UPD(CLK_TOP_CAMTG5, "camtg5_sel", camtg5_parents,
+			     CLK_CFG_6, CLK_CFG_6_SET, CLK_CFG_6_CLR, 8, 4, 15,
+			     CLK_CFG_UPDATE_0, 25),
+	MUX_GATE_CLR_SET_UPD(CLK_TOP_CAMTG6, "camtg6_sel", camtg6_parents,
+			     CLK_CFG_6, CLK_CFG_6_SET, CLK_CFG_6_CLR, 16, 4, 23,
+			     CLK_CFG_UPDATE_0, 26),
+	MUX_GATE_CLR_SET_UPD(CLK_TOP_CAMTG7, "camtg7_sel", camtg7_parents,
+			     CLK_CFG_6, CLK_CFG_6_SET, CLK_CFG_6_CLR, 24, 4, 31,
+			     CLK_CFG_UPDATE_0, 27),
+	MUX_GATE_CLR_SET_UPD(CLK_TOP_CAMTG8, "camtg8_sel", camtg8_parents,
+			     CLK_CFG_7, CLK_CFG_7_SET, CLK_CFG_7_CLR, 0, 4, 7,
+			     CLK_CFG_UPDATE_0, 28),
+	MUX_GATE_CLR_SET_UPD(CLK_TOP_UART, "uart_sel", uart_parents, CLK_CFG_7,
+			     CLK_CFG_7_SET, CLK_CFG_7_CLR, 8, 1, 15, CLK_CFG_UPDATE_0, 29),
+	MUX_GATE_CLR_SET_UPD(CLK_TOP_SPI, "spi_sel", spi_parents, CLK_CFG_7,
+			     CLK_CFG_7_SET, CLK_CFG_7_CLR, 16, 3, 23, CLK_CFG_UPDATE_0, 30),
+	MUX_GATE_CLR_SET_UPD(CLK_TOP_MSDC50_0_HCLK, "msdc50_0_hclk_sel",
+			     msdc50_0_hclk_parents, CLK_CFG_7, CLK_CFG_7_SET, CLK_CFG_7_CLR,
+			     24, 2, 31, CLK_CFG_UPDATE_1, 0),
+	MUX_GATE_CLR_SET_UPD(CLK_TOP_MSDC_MACRO, "msdc_macro_sel",
+			     msdc_macro_parents, CLK_CFG_8, CLK_CFG_8_SET, CLK_CFG_8_CLR, 0,
+			     2, 7, CLK_CFG_UPDATE_1, 1),
+	MUX_GATE_CLR_SET_UPD(CLK_TOP_MSDC30_1, "msdc30_1_sel", msdc30_1_parents,
+			     CLK_CFG_8, CLK_CFG_8_SET, CLK_CFG_8_CLR, 8, 3, 15,
+			     CLK_CFG_UPDATE_1, 2),
+	MUX_GATE_CLR_SET_UPD(CLK_TOP_MSDC30_2, "msdc30_2_sel", msdc30_2_parents,
+			     CLK_CFG_8, CLK_CFG_8_SET, CLK_CFG_8_CLR, 16, 3, 23,
+			     CLK_CFG_UPDATE_1, 3),
+	MUX_GATE_CLR_SET_UPD(CLK_TOP_AUDIO, "audio_sel", audio_parents,
+			     CLK_CFG_8, CLK_CFG_8_SET, CLK_CFG_8_CLR, 24, 2, 31,
+			     CLK_CFG_UPDATE_1, 4),
+	MUX_GATE_CLR_SET_UPD(CLK_TOP_AUD_INTBUS, "aud_intbus_sel",
+			     aud_intbus_parents, CLK_CFG_9, CLK_CFG_9_SET, CLK_CFG_9_CLR, 0,
+			     2, 7, CLK_CFG_UPDATE_1, 5),
+	/* PMIF, also used by the co-processors */
+	MUX_GATE_CLR_SET_UPD_FLAGS(CLK_TOP_PWRAP_ULPOSC, "pwrap_ulposc_sel",
+				   pwrap_ulposc_parents, CLK_CFG_9, CLK_CFG_9_SET, CLK_CFG_9_CLR,
+				   8, 3, 15, CLK_CFG_UPDATE_1, 6,
+				   CLK_IS_CRITICAL | CLK_SET_RATE_PARENT),
+	MUX_GATE_CLR_SET_UPD(CLK_TOP_ATB, "atb_sel", atb_parents, CLK_CFG_9,
+			     CLK_CFG_9_SET, CLK_CFG_9_CLR, 16, 2, 23, CLK_CFG_UPDATE_1, 7),
+	MUX_GATE_CLR_SET_UPD(CLK_TOP_DP, "dp_sel", dp_parents, CLK_CFG_9,
+			     CLK_CFG_9_SET, CLK_CFG_9_CLR, 24, 3, 31, CLK_CFG_UPDATE_1, 8),
+	MUX_GATE_CLR_SET_UPD(CLK_TOP_DISP_PWM, "disp_pwm_sel", disp_pwm_parents,
+			     CLK_CFG_10, CLK_CFG_10_SET, CLK_CFG_10_CLR, 0, 3, 7,
+			     CLK_CFG_UPDATE_1, 9),
+	MUX_GATE_CLR_SET_UPD(CLK_TOP_USB_TOP, "usb_top_sel", usb_top_parents,
+			     CLK_CFG_10, CLK_CFG_10_SET, CLK_CFG_10_CLR, 8, 2, 15,
+			     CLK_CFG_UPDATE_1, 10),
+	MUX_GATE_CLR_SET_UPD(CLK_TOP_SSUSB_XHCI, "ssusb_xhci_sel",
+			     ssusb_xhci_parents, CLK_CFG_10, CLK_CFG_10_SET, CLK_CFG_10_CLR,
+			     16, 2, 23, CLK_CFG_UPDATE_1, 11),
+	MUX_GATE_CLR_SET_UPD(CLK_TOP_USB_TOP_1P, "usb_top_1p_sel",
+			     usb_top_1p_parents, CLK_CFG_10, CLK_CFG_10_SET, CLK_CFG_10_CLR,
+			     24, 2, 31, CLK_CFG_UPDATE_1, 12),
+	MUX_GATE_CLR_SET_UPD(CLK_TOP_SSUSB_XHCI_1P, "ssusb_xhci_1p_sel",
+			     ssusb_xhci_1p_parents, CLK_CFG_11, CLK_CFG_11_SET,
+			     CLK_CFG_11_CLR, 0, 2, 7, CLK_CFG_UPDATE_1, 13),
+	MUX_GATE_CLR_SET_UPD(CLK_TOP_I2C, "i2c_sel", i2c_parents, CLK_CFG_11,
+			     CLK_CFG_11_SET, CLK_CFG_11_CLR, 8, 2, 15, CLK_CFG_UPDATE_1, 14),
+	MUX_GATE_CLR_SET_UPD(CLK_TOP_SENINF, "seninf_sel", seninf_parents,
+			     CLK_CFG_11, CLK_CFG_11_SET, CLK_CFG_11_CLR, 16, 3, 23,
+			     CLK_CFG_UPDATE_1, 15),
+	MUX_GATE_CLR_SET_UPD(CLK_TOP_SENINF1, "seninf1_sel", seninf1_parents,
+			     CLK_CFG_11, CLK_CFG_11_SET, CLK_CFG_11_CLR, 24, 3, 31,
+			     CLK_CFG_UPDATE_1, 16),
+	MUX_GATE_CLR_SET_UPD(CLK_TOP_SENINF2, "seninf2_sel", seninf2_parents,
+			     CLK_CFG_12, CLK_CFG_12_SET, CLK_CFG_12_CLR, 0, 3, 7,
+			     CLK_CFG_UPDATE_1, 17),
+	MUX_GATE_CLR_SET_UPD(CLK_TOP_SENINF3, "seninf3_sel", seninf3_parents,
+			     CLK_CFG_12, CLK_CFG_12_SET, CLK_CFG_12_CLR, 8, 3, 15,
+			     CLK_CFG_UPDATE_1, 18),
+	MUX_GATE_CLR_SET_UPD(CLK_TOP_SENINF4, "seninf4_sel", seninf4_parents,
+			     CLK_CFG_12, CLK_CFG_12_SET, CLK_CFG_12_CLR, 16, 3, 23,
+			     CLK_CFG_UPDATE_1, 19),
+	MUX_GATE_CLR_SET_UPD(CLK_TOP_SENINF5, "seninf5_sel", seninf5_parents,
+			     CLK_CFG_12, CLK_CFG_12_SET, CLK_CFG_12_CLR, 24, 3, 31,
+			     CLK_CFG_UPDATE_1, 20),
+	/* crypto engine, used by the secure world */
+	MUX_GATE_CLR_SET_UPD_FLAGS(CLK_TOP_DXCC, "dxcc_sel", dxcc_parents,
+				   CLK_CFG_13, CLK_CFG_13_SET, CLK_CFG_13_CLR, 0, 2, 7,
+				   CLK_CFG_UPDATE_1, 21, CLK_IS_CRITICAL | CLK_SET_RATE_PARENT),
+	MUX_GATE_CLR_SET_UPD(CLK_TOP_AUD_ENGEN1, "aud_engen1_sel",
+			     aud_engen1_parents, CLK_CFG_13, CLK_CFG_13_SET, CLK_CFG_13_CLR,
+			     8, 2, 15, CLK_CFG_UPDATE_1, 22),
+	MUX_GATE_CLR_SET_UPD(CLK_TOP_AUD_ENGEN2, "aud_engen2_sel",
+			     aud_engen2_parents, CLK_CFG_13, CLK_CFG_13_SET, CLK_CFG_13_CLR,
+			     16, 2, 23, CLK_CFG_UPDATE_1, 23),
+	MUX_GATE_CLR_SET_UPD(CLK_TOP_AES_UFSFDE, "aes_ufsfde_sel",
+			     aes_ufsfde_parents, CLK_CFG_13, CLK_CFG_13_SET, CLK_CFG_13_CLR,
+			     24, 3, 31, CLK_CFG_UPDATE_1, 24),
+	MUX_GATE_CLR_SET_UPD(CLK_TOP_UFS, "ufs_sel", ufs_parents, CLK_CFG_14,
+			     CLK_CFG_14_SET, CLK_CFG_14_CLR, 0, 3, 7, CLK_CFG_UPDATE_1, 25),
+	MUX_GATE_CLR_SET_UPD(CLK_TOP_UFS_MBIST, "ufs_mbist_sel",
+			     ufs_mbist_parents, CLK_CFG_14, CLK_CFG_14_SET, CLK_CFG_14_CLR,
+			     8, 2, 15, CLK_CFG_UPDATE_1, 26),
+	MUX_GATE_CLR_SET_UPD(CLK_TOP_PEXTP_MBIST, "pextp_mbist_sel",
+			     pextp_mbist_parents, CLK_CFG_14, CLK_CFG_14_SET, CLK_CFG_14_CLR,
+			     16, 2, 23, CLK_CFG_UPDATE_1, 27),
+	MUX_GATE_CLR_SET_UPD(CLK_TOP_AUD_1, "aud_1_sel", aud_1_parents,
+			     CLK_CFG_14, CLK_CFG_14_SET, CLK_CFG_14_CLR, 24, 1, 31,
+			     CLK_CFG_UPDATE_1, 28),
+	MUX_GATE_CLR_SET_UPD(CLK_TOP_VENC, "venc_sel", venc_parents, CLK_CFG_15,
+			     CLK_CFG_15_SET, CLK_CFG_15_CLR, 24, 4, 31, CLK_CFG_UPDATE_2, 1),
+	MUX_GATE_CLR_SET_UPD(CLK_TOP_AUD_2, "aud_2_sel", aud_2_parents,
+			     CLK_CFG_15, CLK_CFG_15_SET, CLK_CFG_15_CLR, 0, 1, 7,
+			     CLK_CFG_UPDATE_1, 29),
+	MUX_GATE_CLR_SET_UPD(CLK_TOP_ADSP, "adsp_sel", adsp_parents, CLK_CFG_15,
+			     CLK_CFG_15_SET, CLK_CFG_15_CLR, 8, 3, 15, CLK_CFG_UPDATE_1, 30),
+	MUX_GATE_CLR_SET_UPD(CLK_TOP_DPMAIF_MAIN, "dpmaif_main_sel",
+			     dpmaif_main_parents, CLK_CFG_15, CLK_CFG_15_SET, CLK_CFG_15_CLR,
+			     16, 3, 23, CLK_CFG_UPDATE_2, 0),
+	MUX_GATE_CLR_SET_UPD(CLK_TOP_VDEC, "vdec_sel", vdec_parents, CLK_CFG_16,
+			     CLK_CFG_16_SET, CLK_CFG_16_CLR, 0, 4, 7, CLK_CFG_UPDATE_2, 2),
+	MUX_GATE_CLR_SET_UPD(CLK_TOP_PWM, "pwm_sel", pwm_parents, CLK_CFG_16,
+			     CLK_CFG_16_SET, CLK_CFG_16_CLR, 8, 1, 15, CLK_CFG_UPDATE_2, 3),
+	MUX_GATE_CLR_SET_UPD(CLK_TOP_AUDIO_H, "audio_h_sel", audio_h_parents,
+			     CLK_CFG_16, CLK_CFG_16_SET, CLK_CFG_16_CLR, 16, 2, 23,
+			     CLK_CFG_UPDATE_2, 4),
+	/* MCUPM, CPU power management co-processor */
+	MUX_GATE_CLR_SET_UPD_FLAGS(CLK_TOP_MCUPM, "mcupm_sel", mcupm_parents,
+				   CLK_CFG_16, CLK_CFG_16_SET, CLK_CFG_16_CLR, 24, 2, 31,
+				   CLK_CFG_UPDATE_2, 5, CLK_IS_CRITICAL | CLK_SET_RATE_PARENT),
+	/* SPMI, also used by the co-processors */
+	MUX_GATE_CLR_SET_UPD_FLAGS(CLK_TOP_SPMI_P_MST, "spmi_p_mst_sel",
+				   spmi_p_mst_parents, CLK_CFG_17, CLK_CFG_17_SET, CLK_CFG_17_CLR,
+				   0, 4, 7, CLK_CFG_UPDATE_2, 6,
+				   CLK_IS_CRITICAL | CLK_SET_RATE_PARENT),
+	/* SPMI, also used by the co-processors */
+	MUX_GATE_CLR_SET_UPD_FLAGS(CLK_TOP_SPMI_M_MST, "spmi_m_mst_sel",
+				   spmi_m_mst_parents, CLK_CFG_17, CLK_CFG_17_SET, CLK_CFG_17_CLR,
+				   8, 4, 15, CLK_CFG_UPDATE_2, 7,
+				   CLK_IS_CRITICAL | CLK_SET_RATE_PARENT),
+	MUX_GATE_CLR_SET_UPD(CLK_TOP_TL, "tl_sel", tl_parents, CLK_CFG_17,
+			     CLK_CFG_17_SET, CLK_CFG_17_CLR, 16, 2, 23, CLK_CFG_UPDATE_2, 8),
+	/* memory subsystem */
+	MUX_GATE_CLR_SET_UPD_FLAGS(CLK_TOP_MEM_SUB, "mem_sub_sel",
+				   mem_sub_parents, CLK_CFG_17, CLK_CFG_17_SET, CLK_CFG_17_CLR, 24,
+				   4, 31, CLK_CFG_UPDATE_2, 9,
+				   CLK_IS_CRITICAL | CLK_SET_RATE_PARENT),
+	MUX_GATE_CLR_SET_UPD(CLK_TOP_PERI_HF_FMEM, "peri_hf_fmem_sel",
+			     peri_hf_fmem_parents, CLK_CFG_18, CLK_CFG_18_SET,
+			     CLK_CFG_18_CLR, 0, 3, 7, CLK_CFG_UPDATE_2, 10),
+	MUX_GATE_CLR_SET_UPD(CLK_TOP_UFS_HF_FMEM, "ufs_hf_fmem_sel",
+			     ufs_hf_fmem_parents, CLK_CFG_18, CLK_CFG_18_SET, CLK_CFG_18_CLR,
+			     8, 3, 15, CLK_CFG_UPDATE_2, 11),
+	MUX_GATE_CLR_SET_UPD(CLK_TOP_AES_MSDCFDE, "aes_msdcfde_sel",
+			     aes_msdcfde_parents, CLK_CFG_18, CLK_CFG_18_SET, CLK_CFG_18_CLR,
+			     16, 3, 23, CLK_CFG_UPDATE_2, 12),
+	MUX_GATE_CLR_SET_UPD(CLK_TOP_DSI_OCC, "dsi_occ_sel", dsi_occ_parents,
+			     CLK_CFG_19, CLK_CFG_19_SET, CLK_CFG_19_CLR, 8, 2, 15,
+			     CLK_CFG_UPDATE_2, 15),
+	MUX_GATE_CLR_SET_UPD(CLK_TOP_DPTX, "dptx_sel", dptx_parents, CLK_CFG_19,
+			     CLK_CFG_19_SET, CLK_CFG_19_CLR, 16, 2, 23, CLK_CFG_UPDATE_2,
+			     16),
+	MUX_GATE_CLR_SET_UPD(CLK_TOP_CCU_AHB, "ccu_ahb_sel", ccu_ahb_parents,
+			     CLK_CFG_19, CLK_CFG_19_SET, CLK_CFG_19_CLR, 24, 3, 31,
+			     CLK_CFG_UPDATE_2, 17),
+	MUX_GATE_CLR_SET_UPD(CLK_TOP_AP2CONN_HOST, "ap2conn_host_sel",
+			     ap2conn_host_parents, CLK_CFG_20, CLK_CFG_20_SET,
+			     CLK_CFG_20_CLR, 0, 1, 7, CLK_CFG_UPDATE_2, 18),
+	MUX_CLR_SET_UPD(CLK_TOP_IMG1, "img1_sel", img1_parents, CLK_CFG_20,
+			CLK_CFG_20_SET, CLK_CFG_20_CLR, 8, 4, CLK_CFG_UPDATE_2, 19),
+	MUX_CLR_SET_UPD(CLK_TOP_IPE, "ipe_sel", ipe_parents, CLK_CFG_20,
+			CLK_CFG_20_SET, CLK_CFG_20_CLR, 16, 4, CLK_CFG_UPDATE_2, 20),
+	MUX_CLR_SET_UPD(CLK_TOP_CAM, "cam_sel", cam_parents, CLK_CFG_20,
+			CLK_CFG_20_SET, CLK_CFG_20_CLR, 24, 4, CLK_CFG_UPDATE_2, 21),
+	MUX_CLR_SET_UPD(CLK_TOP_CCUSYS, "ccusys_sel", ccusys_parents,
+			CLK_CFG_21, CLK_CFG_21_SET, CLK_CFG_21_CLR, 0, 3,
+			CLK_CFG_UPDATE_2, 22),
+	MUX_GATE_CLR_SET_UPD(CLK_TOP_CAMTM, "camtm_sel", camtm_parents,
+			     CLK_CFG_21, CLK_CFG_21_SET, CLK_CFG_21_CLR, 8, 2, 15,
+			     CLK_CFG_UPDATE_2, 23),
+	MUX_GATE_CLR_SET_UPD(CLK_TOP_SFLASH, "sflash_sel", sflash_parents,
+			     CLK_CFG_21, CLK_CFG_21_SET, CLK_CFG_21_CLR, 16, 2, 23,
+			     CLK_CFG_UPDATE_2, 24),
+	MUX_GATE_CLR_SET_UPD(CLK_TOP_MCU_ACP, "mcu_acp_sel", mcu_acp_parents,
+			     CLK_CFG_21, CLK_CFG_21_SET, CLK_CFG_21_CLR, 24, 3, 31,
+			     CLK_CFG_UPDATE_2, 25),
+	MUX_GATE_CLR_SET_UPD(CLK_TOP_TL_CK, "tl_ck_sel", tl_ck_parents,
+			     CLK_CFG_22, CLK_CFG_22_SET, CLK_CFG_22_CLR, 0, 2, 7,
+			     CLK_CFG_UPDATE_2, 26),
+	MUX_CLR_SET_UPD(CLK_TOP_MFG_SEL_0, "mfg_sel_0", mfg_0_parents,
+			CLK_CFG_30, CLK_CFG_30_SET, CLK_CFG_30_CLR, 16, 1, 0, -1),
+	MUX_CLR_SET_UPD(CLK_TOP_MFG_SEL_1, "mfg_sel_1", mfg_1_parents,
+			CLK_CFG_30, CLK_CFG_30_SET, CLK_CFG_30_CLR, 17, 1, 0, -1),
+};
+
+static const struct mtk_composite top_composites[] = {
+	MUX(CLK_TOP_APLL_I2S0_MCK, "apll_i2s0_mck_sel", apll_i2s0_mck_parents,
+	    CLK_AUDDIV_0, 16, 1),
+	MUX(CLK_TOP_APLL_I2S1_MCK, "apll_i2s1_mck_sel", apll_i2s1_mck_parents,
+	    CLK_AUDDIV_0, 17, 1),
+	MUX(CLK_TOP_APLL_I2S2_MCK, "apll_i2s2_mck_sel", apll_i2s2_mck_parents,
+	    CLK_AUDDIV_0, 18, 1),
+	MUX(CLK_TOP_APLL_I2S3_MCK, "apll_i2s3_mck_sel", apll_i2s3_mck_parents,
+	    CLK_AUDDIV_0, 19, 1),
+	MUX(CLK_TOP_APLL_I2S4_MCK, "apll_i2s4_mck_sel", apll_i2s4_mck_parents,
+	    CLK_AUDDIV_0, 20, 1),
+	MUX(CLK_TOP_APLL_I2S5_MCK, "apll_i2s5_mck_sel", apll_i2s5_mck_parents,
+	    CLK_AUDDIV_0, 21, 1),
+	MUX(CLK_TOP_APLL_I2S6_MCK, "apll_i2s6_mck_sel", apll_i2s6_mck_parents,
+	    CLK_AUDDIV_0, 22, 1),
+	MUX(CLK_TOP_APLL_I2S7_MCK, "apll_i2s7_mck_sel", apll_i2s7_mck_parents,
+	    CLK_AUDDIV_0, 23, 1),
+	MUX(CLK_TOP_APLL_I2S8_MCK, "apll_i2s8_mck_sel", apll_i2s8_mck_parents,
+	    CLK_AUDDIV_0, 24, 1),
+	MUX(CLK_TOP_APLL_I2S9_MCK, "apll_i2s9_mck_sel", apll_i2s9_mck_parents,
+	    CLK_AUDDIV_0, 25, 1),
+	DIV_GATE(CLK_TOP_APLL12_CK_DIV0, "apll12_ck_div0", "apll_i2s0_mck_sel",
+		 CLK_AUDDIV_0, 0, CLK_AUDDIV_2, 8, 0),
+	DIV_GATE(CLK_TOP_APLL12_CK_DIV1, "apll12_ck_div1", "apll_i2s1_mck_sel",
+		 CLK_AUDDIV_0, 1, CLK_AUDDIV_2, 8, 8),
+	DIV_GATE(CLK_TOP_APLL12_CK_DIV2, "apll12_ck_div2", "apll_i2s2_mck_sel",
+		 CLK_AUDDIV_0, 2, CLK_AUDDIV_2, 8, 16),
+	DIV_GATE(CLK_TOP_APLL12_CK_DIV3, "apll12_ck_div3", "apll_i2s3_mck_sel",
+		 CLK_AUDDIV_0, 3, CLK_AUDDIV_2, 8, 24),
+	DIV_GATE(CLK_TOP_APLL12_CK_DIV4, "apll12_ck_div4", "apll_i2s4_mck_sel",
+		 CLK_AUDDIV_0, 4, CLK_AUDDIV_3, 8, 0),
+	DIV_GATE(CLK_TOP_APLL12_CK_DIV5, "apll12_ck_div5", "apll_i2s5_mck_sel",
+		 CLK_AUDDIV_0, 6, CLK_AUDDIV_3, 8, 16),
+	DIV_GATE(CLK_TOP_APLL12_CK_DIV6, "apll12_ck_div6", "apll_i2s6_mck_sel",
+		 CLK_AUDDIV_0, 7, CLK_AUDDIV_3, 8, 24),
+	DIV_GATE(CLK_TOP_APLL12_CK_DIV7, "apll12_ck_div7", "apll_i2s7_mck_sel",
+		 CLK_AUDDIV_0, 8, CLK_AUDDIV_4, 8, 0),
+	DIV_GATE(CLK_TOP_APLL12_CK_DIV8, "apll12_ck_div8", "apll_i2s8_mck_sel",
+		 CLK_AUDDIV_0, 9, CLK_AUDDIV_4, 8, 8),
+	DIV_GATE(CLK_TOP_APLL12_CK_DIV9, "apll12_ck_div9", "apll_i2s9_mck_sel",
+		 CLK_AUDDIV_0, 10, CLK_AUDDIV_4, 8, 16),
+	DIV_GATE(CLK_TOP_APLL12_CK_DIVB, "apll12_ck_divb", "apll12_ck_div4",
+		 CLK_AUDDIV_0, 5, CLK_AUDDIV_3, 8, 8),
+};
+
+static const struct mtk_clk_desc top_desc = {
+	.factor_clks = top_divs,
+	.num_factor_clks = ARRAY_SIZE(top_divs),
+	.mux_clks = top_muxes,
+	.num_mux_clks = ARRAY_SIZE(top_muxes),
+	.composite_clks = top_composites,
+	.num_composite_clks = ARRAY_SIZE(top_composites),
+	.clk_lock = &mt6983_top_lock,
+};
+
+static const struct of_device_id of_match_clk_mt6983_top[] = {
+	{ .compatible = "mediatek,mt6983-topckgen", .data = &top_desc },
+	{ /* sentinel */ }
+};
+MODULE_DEVICE_TABLE(of, of_match_clk_mt6983_top);
+
+static struct platform_driver clk_mt6983_top_drv = {
+	.probe = mtk_clk_simple_probe,
+	.remove = mtk_clk_simple_remove,
+	.driver = {
+		.name = "clk-mt6983-top",
+		.of_match_table = of_match_clk_mt6983_top,
+	},
+};
+module_platform_driver(clk_mt6983_top_drv);
+
+MODULE_DESCRIPTION("MediaTek MT6983 topckgen clocks driver");
+MODULE_LICENSE("GPL");
diff --git a/drivers/clk/mediatek/clk-mt6983-vlpckgen.c b/drivers/clk/mediatek/clk-mt6983-vlpckgen.c
new file mode 100644
index 000000000000..042ea0f5c022
--- /dev/null
+++ b/drivers/clk/mediatek/clk-mt6983-vlpckgen.c
@@ -0,0 +1,247 @@
+// SPDX-License-Identifier: GPL-2.0-only
+/*
+ * Copyright (c) 2026 Venkat Yadlapati <venkat.yadlapati@yahoo.com>
+ *
+ * Register layout from the MediaTek MT6983 vendor clock driver.
+ */
+
+#include <dt-bindings/clock/mediatek,mt6983-clk.h>
+#include <linux/clk-provider.h>
+#include <linux/mod_devicetable.h>
+#include <linux/module.h>
+#include <linux/platform_device.h>
+
+#include "clk-mtk.h"
+#include "clk-mux.h"
+
+#define VLP_CLK_CFG_UPDATE		0x0004
+#define VLP_CLK_CFG_0			0x0008
+#define VLP_CLK_CFG_0_SET		0x000c
+#define VLP_CLK_CFG_0_CLR		0x0010
+#define VLP_CLK_CFG_1			0x0014
+#define VLP_CLK_CFG_1_SET		0x0018
+#define VLP_CLK_CFG_1_CLR		0x001c
+#define VLP_CLK_CFG_2			0x0020
+#define VLP_CLK_CFG_2_SET		0x0024
+#define VLP_CLK_CFG_2_CLR		0x0028
+#define VLP_CLK_CFG_3			0x002c
+#define VLP_CLK_CFG_3_SET		0x0030
+#define VLP_CLK_CFG_3_CLR		0x0034
+
+static const char * const apxgpt66m_bclk_parents[] = {
+	"clk26m",
+	"osc_d10",
+};
+
+static const char * const dxcc_vlp_parents[] = {
+	"clk26m",
+	"mainpll_d4_d2",
+	"mainpll_d4_d4",
+	"mainpll_d4_d8",
+	"osc_d10",
+};
+
+static const char * const scp_parents[] = {
+	"clk26m",
+	"univpll_d4",
+	"univpll_d3",
+	"mainpll_d3",
+	"univpll_d6",
+	"apll1",
+	"mainpll_d4",
+	"mainpll_d7",
+	"osc_d10",
+};
+
+static const char * const vlp_pwrap_ulposc_parents[] = {
+	"clk26m",
+	"osc_d10",
+	"osc_d7",
+	"osc_d8",
+	"osc_d16",
+	"mainpll_d7_d8",
+};
+
+static const char * const vlp_spmi_p_mst_parents[] = {
+	"clk26m",
+	"clk13m",
+	"osc_d8",
+	"osc_d10",
+	"osc_d16",
+	"osc_d7",
+	"clk32k",
+	"mainpll_d7_d8",
+	"mainpll_d6_d8",
+	"mainpll_d5_d8",
+};
+
+static const char * const vlp_spmi_m_mst_parents[] = {
+	"clk26m",
+	"clk13m",
+	"osc_d8",
+	"osc_d10",
+	"osc_d16",
+	"osc_d7",
+	"clk32k",
+	"mainpll_d7_d8",
+	"mainpll_d6_d8",
+	"mainpll_d5_d8",
+};
+
+static const char * const dvfsrc_parents[] = {
+	"clk26m",
+	"osc_d10",
+};
+
+static const char * const pwm_vlp_parents[] = {
+	"clk26m",
+	"osc_d4",
+	"clk32k",
+	"osc_d10",
+	"mainpll_d4_d8",
+};
+
+static const char * const axi_vlp_parents[] = {
+	"clk26m",
+	"osc_d10",
+	"osc_d2",
+	"mainpll_d7_d4",
+	"mainpll_d7_d2",
+};
+
+static const char * const dbgao_26m_parents[] = {
+	"osc_d10",
+	"clk26m",
+};
+
+static const char * const systimer_26m_parents[] = {
+	"clk26m",
+	"osc_d10",
+};
+
+static const char * const sspm_parents[] = {
+	"clk26m",
+	"osc_d10",
+	"mainpll_d5_d2",
+	"mainpll_d9",
+	"ulposc",
+	"mainpll_d4_d2",
+	"mainpll_d7",
+};
+
+static const char * const sspm_f26m_parents[] = {
+	"clk26m",
+	"osc_d10",
+};
+
+static const char * const apeint_66m_parents[] = {
+	"clk26m",
+	"osc_d10",
+	"osc_d4",
+};
+
+static const char * const srck_parents[] = {
+	"clk26m",
+	"osc_d10",
+};
+
+static const char * const sramrc_parents[] = {
+	"clk26m",
+	"osc_d10",
+};
+
+static const struct mtk_mux vlp_muxes[] = {
+	MUX_GATE_CLR_SET_UPD(CLK_VLP_APXGPT66M_BCLK, "apxgpt66m_bclk_sel",
+			     apxgpt66m_bclk_parents, VLP_CLK_CFG_0, VLP_CLK_CFG_0_SET,
+			     VLP_CLK_CFG_0_CLR, 16, 1, 23, VLP_CLK_CFG_UPDATE, 2),
+	/* crypto engine, used by the secure world */
+	MUX_GATE_CLR_SET_UPD_FLAGS(CLK_VLP_DXCC_VLP, "dxcc_vlp_sel",
+				   dxcc_vlp_parents, VLP_CLK_CFG_0, VLP_CLK_CFG_0_SET,
+				   VLP_CLK_CFG_0_CLR, 24, 3, 31, VLP_CLK_CFG_UPDATE, 3,
+				   CLK_IS_CRITICAL | CLK_SET_RATE_PARENT),
+	/* SCP co-processor */
+	MUX_GATE_CLR_SET_UPD_FLAGS(CLK_VLP_SCP, "scp_sel", scp_parents,
+				   VLP_CLK_CFG_0, VLP_CLK_CFG_0_SET, VLP_CLK_CFG_0_CLR, 0, 4, 7,
+				   VLP_CLK_CFG_UPDATE, 0, CLK_IS_CRITICAL | CLK_SET_RATE_PARENT),
+	/* PMIF, also used by the co-processors */
+	MUX_GATE_CLR_SET_UPD_FLAGS(CLK_VLP_PWRAP_ULPOSC, "vlp_pwrap_ulposc_sel",
+				   vlp_pwrap_ulposc_parents, VLP_CLK_CFG_0, VLP_CLK_CFG_0_SET,
+				   VLP_CLK_CFG_0_CLR, 8, 3, 15, VLP_CLK_CFG_UPDATE, 1,
+				   CLK_IS_CRITICAL | CLK_SET_RATE_PARENT),
+	/* SPMI, also used by the co-processors */
+	MUX_GATE_CLR_SET_UPD_FLAGS(CLK_VLP_SPMI_P_MST, "vlp_spmi_p_mst_sel",
+				   vlp_spmi_p_mst_parents, VLP_CLK_CFG_1, VLP_CLK_CFG_1_SET,
+				   VLP_CLK_CFG_1_CLR, 0, 4, 7, VLP_CLK_CFG_UPDATE, 4,
+				   CLK_IS_CRITICAL | CLK_SET_RATE_PARENT),
+	/* SPMI, also used by the co-processors */
+	MUX_GATE_CLR_SET_UPD_FLAGS(CLK_VLP_SPMI_M_MST, "vlp_spmi_m_mst_sel",
+				   vlp_spmi_m_mst_parents, VLP_CLK_CFG_1, VLP_CLK_CFG_1_SET,
+				   VLP_CLK_CFG_1_CLR, 8, 4, 15, VLP_CLK_CFG_UPDATE, 5,
+				   CLK_IS_CRITICAL | CLK_SET_RATE_PARENT),
+	/* DVFS resource controller, not handled by Linux */
+	MUX_GATE_CLR_SET_UPD_FLAGS(CLK_VLP_DVFSRC, "dvfsrc_sel", dvfsrc_parents,
+				   VLP_CLK_CFG_1, VLP_CLK_CFG_1_SET, VLP_CLK_CFG_1_CLR, 16, 1, 23,
+				   VLP_CLK_CFG_UPDATE, 6, CLK_IS_CRITICAL | CLK_SET_RATE_PARENT),
+	MUX_GATE_CLR_SET_UPD(CLK_VLP_PWM_VLP, "pwm_vlp_sel", pwm_vlp_parents,
+			     VLP_CLK_CFG_1, VLP_CLK_CFG_1_SET, VLP_CLK_CFG_1_CLR, 24, 3, 31,
+			     VLP_CLK_CFG_UPDATE, 7),
+	/* always-on bus */
+	MUX_GATE_CLR_SET_UPD_FLAGS(CLK_VLP_AXI_VLP, "axi_vlp_sel",
+				   axi_vlp_parents, VLP_CLK_CFG_2, VLP_CLK_CFG_2_SET,
+				   VLP_CLK_CFG_2_CLR, 0, 3, 7, VLP_CLK_CFG_UPDATE, 8,
+				   CLK_IS_CRITICAL | CLK_SET_RATE_PARENT),
+	MUX_GATE_CLR_SET_UPD(CLK_VLP_DBGAO_26M, "dbgao_26m_sel",
+			     dbgao_26m_parents, VLP_CLK_CFG_2, VLP_CLK_CFG_2_SET,
+			     VLP_CLK_CFG_2_CLR, 8, 1, 15, VLP_CLK_CFG_UPDATE, 9),
+	/* system timer (arch timer) */
+	MUX_GATE_CLR_SET_UPD_FLAGS(CLK_VLP_SYSTIMER_26M, "systimer_26m_sel",
+				   systimer_26m_parents, VLP_CLK_CFG_2, VLP_CLK_CFG_2_SET,
+				   VLP_CLK_CFG_2_CLR, 16, 1, 23, VLP_CLK_CFG_UPDATE, 10,
+				   CLK_IS_CRITICAL | CLK_SET_RATE_PARENT),
+	/* SSPM co-processor */
+	MUX_GATE_CLR_SET_UPD_FLAGS(CLK_VLP_SSPM, "sspm_sel", sspm_parents,
+				   VLP_CLK_CFG_2, VLP_CLK_CFG_2_SET, VLP_CLK_CFG_2_CLR, 24, 3, 31,
+				   VLP_CLK_CFG_UPDATE, 11, CLK_IS_CRITICAL | CLK_SET_RATE_PARENT),
+	/* SSPM co-processor */
+	MUX_GATE_CLR_SET_UPD_FLAGS(CLK_VLP_SSPM_F26M, "sspm_f26m_sel",
+				   sspm_f26m_parents, VLP_CLK_CFG_3, VLP_CLK_CFG_3_SET,
+				   VLP_CLK_CFG_3_CLR, 0, 1, 7, VLP_CLK_CFG_UPDATE, 12,
+				   CLK_IS_CRITICAL | CLK_SET_RATE_PARENT),
+	/* EINT controller, which takes no clock in its binding */
+	MUX_GATE_CLR_SET_UPD_FLAGS(CLK_VLP_APEINT_66M, "apeint_66m_sel",
+				   apeint_66m_parents, VLP_CLK_CFG_3, VLP_CLK_CFG_3_SET,
+				   VLP_CLK_CFG_3_CLR, 8, 2, 15, VLP_CLK_CFG_UPDATE, 13,
+				   CLK_IS_CRITICAL | CLK_SET_RATE_PARENT),
+	/* clock and SRAM resource control */
+	MUX_GATE_CLR_SET_UPD_FLAGS(CLK_VLP_SRCK, "srck_sel", srck_parents,
+				   VLP_CLK_CFG_3, VLP_CLK_CFG_3_SET, VLP_CLK_CFG_3_CLR, 16, 1, 23,
+				   VLP_CLK_CFG_UPDATE, 14, CLK_IS_CRITICAL | CLK_SET_RATE_PARENT),
+	/* clock and SRAM resource control */
+	MUX_GATE_CLR_SET_UPD_FLAGS(CLK_VLP_SRAMRC, "sramrc_sel", sramrc_parents,
+				   VLP_CLK_CFG_3, VLP_CLK_CFG_3_SET, VLP_CLK_CFG_3_CLR, 24, 1, 31,
+				   VLP_CLK_CFG_UPDATE, 15, CLK_IS_CRITICAL | CLK_SET_RATE_PARENT),
+};
+
+static const struct mtk_clk_desc vlp_desc = {
+	.mux_clks = vlp_muxes,
+	.num_mux_clks = ARRAY_SIZE(vlp_muxes),
+};
+
+static const struct of_device_id of_match_clk_mt6983_vlp[] = {
+	{ .compatible = "mediatek,mt6983-vlpckgen", .data = &vlp_desc },
+	{ /* sentinel */ }
+};
+MODULE_DEVICE_TABLE(of, of_match_clk_mt6983_vlp);
+
+static struct platform_driver clk_mt6983_vlp_drv = {
+	.probe = mtk_clk_simple_probe,
+	.remove = mtk_clk_simple_remove,
+	.driver = {
+		.name = "clk-mt6983-vlp",
+		.of_match_table = of_match_clk_mt6983_vlp,
+	},
+};
+module_platform_driver(clk_mt6983_vlp_drv);
+
+MODULE_DESCRIPTION("MediaTek MT6983 vlpckgen clocks driver");
+MODULE_LICENSE("GPL");

-- 
2.56.1

