From: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
Date: Sun, 13 Dec 2026 14:03:40 +0530
Subject: [PATCH 3/4] clk: mediatek: Add MT6983 I2C, UFS and audio clock
 controllers
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-aries-clk-v1-3-040b3aa93f07@yahoo.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797150817; l=13816;
 i=venkat.yadlapati@yahoo.com; s=20261023; h=from:subject:message-id;
 bh=Oy1wNqudiIRWws0a/XxQvjPs/gPHAYsXpfhD7VR4SeQ=;
 b=nZMbpjMB6CLAxbNenILKArTKAAslKTsq1mPgnf2fnpT3KXB6bciC0LUv+M4oRac7PqN1iELYl
 EJN14dv5jWoCAaiVlEmi0uHID7rIkC1xPkh2AbxHQJNw79/R5EDTZrX
X-Developer-Key: i=venkat.yadlapati@yahoo.com; a=ed25519;
 pk=e8KStCtEMvUP1Se/riB/KVnDAQFEVR2Dw2PcuA8/eME=
X-Endpoint-Received: by B4 Relay for venkat.yadlapati@yahoo.com/20261023 with auth_id=1303
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add the clock drivers for the MT6983 imp_iic_wrap I2C controller gates,
the ufscfg_ao and ufscfg_pdn UFS host controller gates and resets, and the
audsys audio front end gates.

Signed-off-by: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
---
 drivers/clk/mediatek/Kconfig                   |  30 ++++++
 drivers/clk/mediatek/Makefile                  |   3 +
 drivers/clk/mediatek/clk-mt6983-aud.c          | 131 +++++++++++++++++++++++++
 drivers/clk/mediatek/clk-mt6983-imp_iic_wrap.c |  84 ++++++++++++++++
 drivers/clk/mediatek/clk-mt6983-ufs.c          |  73 ++++++++++++++
 5 files changed, 321 insertions(+)

diff --git a/drivers/clk/mediatek/Kconfig b/drivers/clk/mediatek/Kconfig
index eddc44ea2765..504672e6c51b 100644
--- a/drivers/clk/mediatek/Kconfig
+++ b/drivers/clk/mediatek/Kconfig
@@ -384,6 +384,36 @@ config COMMON_CLK_MT6983
 	  They are needed by nearly every peripheral of the SoC, so say Y
 	  here when building a kernel for an MT6983 based device.
 
+config COMMON_CLK_MT6983_AUDSYS
+	tristate "Clock driver for MediaTek MT6983 audsys"
+	depends on COMMON_CLK_MT6983
+	default COMMON_CLK_MT6983
+	help
+	  This driver supports the clock gates of the MediaTek MT6983
+	  audio subsystem, which feed the audio front end, its interfaces
+	  and the audio codec connection.
+	  Say Y or M here if you want audio on an MT6983 based device.
+
+config COMMON_CLK_MT6983_IMP_IIC_WRAP
+	tristate "Clock driver for MediaTek MT6983 imp_iic_wrap"
+	depends on COMMON_CLK_MT6983
+	default COMMON_CLK_MT6983
+	help
+	  This driver supports the clock gates of the MediaTek MT6983
+	  IMP IIC wrappers, which feed the I2C controllers of the SoC.
+	  Most boards have their PMIC companions, sensors and touch
+	  controllers on I2C, so say Y or M here.
+
+config COMMON_CLK_MT6983_UFS
+	tristate "Clock driver for MediaTek MT6983 ufscfg"
+	depends on COMMON_CLK_MT6983
+	default COMMON_CLK_MT6983 && SCSI_UFS_MEDIATEK
+	help
+	  This driver supports the clock gates and resets of the
+	  MediaTek MT6983 UFS host controller and its M-PHY, in the
+	  UFSCFG_AO and UFSCFG_PDN blocks.
+	  Say Y or M here if the device boots from UFS storage.
+
 
 config COMMON_CLK_MT7622
 	tristate "Clock driver for MediaTek MT7622"
diff --git a/drivers/clk/mediatek/Makefile b/drivers/clk/mediatek/Makefile
index 502f644d737a..47b5cb2ddb97 100644
--- a/drivers/clk/mediatek/Makefile
+++ b/drivers/clk/mediatek/Makefile
@@ -54,6 +54,9 @@ obj-$(CONFIG_COMMON_CLK_MT2712_VENCSYS) += clk-mt2712-venc.o
 obj-$(CONFIG_COMMON_CLK_MT6983) += clk-mt6983-apmixedsys.o clk-mt6983-topckgen.o \
 				   clk-mt6983-vlpckgen.o clk-mt6983-infra_ao.o \
 				   clk-mt6983-peri_ao.o
+obj-$(CONFIG_COMMON_CLK_MT6983_AUDSYS) += clk-mt6983-aud.o
+obj-$(CONFIG_COMMON_CLK_MT6983_IMP_IIC_WRAP) += clk-mt6983-imp_iic_wrap.o
+obj-$(CONFIG_COMMON_CLK_MT6983_UFS) += clk-mt6983-ufs.o
 obj-$(CONFIG_COMMON_CLK_MT7622) += clk-mt7622-apmixedsys.o clk-mt7622.o \
 				   clk-mt7622-infracfg.o
 obj-$(CONFIG_COMMON_CLK_MT7622_ETHSYS) += clk-mt7622-eth.o
diff --git a/drivers/clk/mediatek/clk-mt6983-aud.c b/drivers/clk/mediatek/clk-mt6983-aud.c
new file mode 100644
index 000000000000..ea2b83adbcac
--- /dev/null
+++ b/drivers/clk/mediatek/clk-mt6983-aud.c
@@ -0,0 +1,131 @@
+// SPDX-License-Identifier: GPL-2.0-only
+/*
+ * MediaTek MT6983 audio subsystem clocks
+ *
+ * Based on clk-mt8192-aud.c
+ */
+
+#include <linux/clk-provider.h>
+#include <linux/mod_devicetable.h>
+#include <linux/module.h>
+#include <linux/of_platform.h>
+#include <linux/platform_device.h>
+
+#include "clk-mtk.h"
+#include "clk-gate.h"
+
+#include <dt-bindings/clock/mediatek,mt6983-clk.h>
+
+static const struct mtk_gate_regs aud0_cg_regs = {
+	.set_ofs = 0x0,
+	.clr_ofs = 0x0,
+	.sta_ofs = 0x0,
+};
+
+static const struct mtk_gate_regs aud1_cg_regs = {
+	.set_ofs = 0x4,
+	.clr_ofs = 0x4,
+	.sta_ofs = 0x4,
+};
+
+static const struct mtk_gate_regs aud2_cg_regs = {
+	.set_ofs = 0x8,
+	.clr_ofs = 0x8,
+	.sta_ofs = 0x8,
+};
+
+#define GATE_AUD0(_id, _name, _parent, _shift)	\
+	GATE_MTK(_id, _name, _parent, &aud0_cg_regs, _shift, &mtk_clk_gate_ops_no_setclr)
+
+#define GATE_AUD1(_id, _name, _parent, _shift)	\
+	GATE_MTK(_id, _name, _parent, &aud1_cg_regs, _shift, &mtk_clk_gate_ops_no_setclr)
+
+#define GATE_AUD2(_id, _name, _parent, _shift)	\
+	GATE_MTK(_id, _name, _parent, &aud2_cg_regs, _shift, &mtk_clk_gate_ops_no_setclr)
+
+static const struct mtk_gate aud_clks[] = {
+	GATE_AUD0(CLK_AUD_AFE, "aud_afe", "audio_sel", 2),
+	GATE_AUD0(CLK_AUD_22M, "aud_22m", "aud_engen1_sel", 8),
+	GATE_AUD0(CLK_AUD_24M, "aud_24m", "aud_engen2_sel", 9),
+	GATE_AUD0(CLK_AUD_APLL2_TUNER, "aud_apll2_tuner", "aud_engen2_sel", 18),
+	GATE_AUD0(CLK_AUD_APLL_TUNER, "aud_apll_tuner", "aud_engen1_sel", 19),
+	GATE_AUD0(CLK_AUD_TDM, "aud_tdm", "aud_1_sel", 20),
+	GATE_AUD0(CLK_AUD_ADC, "aud_adc", "audio_sel", 24),
+	GATE_AUD0(CLK_AUD_DAC, "aud_dac", "audio_sel", 25),
+	GATE_AUD0(CLK_AUD_DAC_PREDIS, "aud_dac_predis", "audio_sel", 26),
+	GATE_AUD0(CLK_AUD_TML, "aud_tml", "audio_sel", 27),
+	GATE_AUD0(CLK_AUD_NLE, "aud_nle", "audio_sel", 28),
+	GATE_AUD1(CLK_AUD_GENERAL3_ASRC, "aud_general3_asrc", "audio_sel", 11),
+	GATE_AUD1(CLK_AUD_CONNSYS_I2S_ASRC, "aud_connsys_i2s_asrc", "audio_sel", 12),
+	GATE_AUD1(CLK_AUD_GENERAL1_ASRC, "aud_general1_asrc", "audio_sel", 13),
+	GATE_AUD1(CLK_AUD_GENERAL2_ASRC, "aud_general2_asrc", "audio_sel", 14),
+	GATE_AUD1(CLK_AUD_DAC_HIRES, "aud_dac_hires", "audio_h_sel", 15),
+	GATE_AUD1(CLK_AUD_ADC_HIRES, "aud_adc_hires", "audio_h_sel", 16),
+	GATE_AUD1(CLK_AUD_ADC_HIRES_TML, "aud_adc_hires_tml", "audio_h_sel", 17),
+	GATE_AUD1(CLK_AUD_ADDA6_ADC, "aud_adda6_adc", "audio_sel", 20),
+	GATE_AUD1(CLK_AUD_ADDA6_ADC_HIRES, "aud_adda6_adc_hires", "audio_h_sel", 21),
+	GATE_AUD1(CLK_AUD_ADDA7_ADC, "aud_adda7_adc", "audio_sel", 22),
+	GATE_AUD1(CLK_AUD_ADDA7_ADC_HIRES, "aud_adda7_adc_hires", "audio_h_sel", 23),
+	GATE_AUD1(CLK_AUD_3RD_DAC, "aud_3rd_dac", "audio_sel", 28),
+	GATE_AUD1(CLK_AUD_3RD_DAC_PREDIS, "aud_3rd_dac_predis", "audio_sel", 29),
+	GATE_AUD1(CLK_AUD_3RD_DAC_TML, "aud_3rd_dac_tml", "audio_sel", 30),
+	GATE_AUD1(CLK_AUD_3RD_DAC_HIRES, "aud_3rd_dac_hires", "audio_h_sel", 31),
+	GATE_AUD2(CLK_AUD_I2S5_B, "aud_i2s5_b", "audio_sel", 0),
+	GATE_AUD2(CLK_AUD_I2S6_B, "aud_i2s6_b", "audio_sel", 1),
+	GATE_AUD2(CLK_AUD_I2S7_B, "aud_i2s7_b", "audio_sel", 2),
+	GATE_AUD2(CLK_AUD_I2S8_B, "aud_i2s8_b", "audio_sel", 3),
+	GATE_AUD2(CLK_AUD_I2S9_B, "aud_i2s9_b", "audio_sel", 4),
+	GATE_AUD2(CLK_AUD_ETDM_IN0_B, "aud_etdm_in0_b", "audio_sel", 5),
+	GATE_AUD2(CLK_AUD_ETDM_OUT0_B, "aud_etdm_out0_b", "audio_sel", 6),
+	GATE_AUD2(CLK_AUD_I2S1_B, "aud_i2s1_b", "audio_sel", 7),
+	GATE_AUD2(CLK_AUD_I2S2_B, "aud_i2s2_b", "audio_sel", 8),
+	GATE_AUD2(CLK_AUD_I2S3_B, "aud_i2s3_b", "audio_sel", 9),
+	GATE_AUD2(CLK_AUD_I2S4_B, "aud_i2s4_b", "audio_sel", 10),
+	GATE_AUD2(CLK_AUD_ETDM_IN1_B, "aud_etdm_in1_b", "audio_sel", 23),
+	GATE_AUD2(CLK_AUD_ETDM_OUT1_B, "aud_etdm_out1_b", "audio_sel", 24),
+};
+
+static const struct mtk_clk_desc aud_desc = {
+	.clks = aud_clks,
+	.num_clks = ARRAY_SIZE(aud_clks),
+};
+
+static int clk_mt6983_aud_probe(struct platform_device *pdev)
+{
+	int ret;
+
+	ret = mtk_clk_simple_probe(pdev);
+	if (ret)
+		return ret;
+
+	ret = devm_of_platform_populate(&pdev->dev);
+	if (ret)
+		mtk_clk_simple_remove(pdev);
+
+	return ret;
+}
+
+static void clk_mt6983_aud_remove(struct platform_device *pdev)
+{
+	of_platform_depopulate(&pdev->dev);
+	mtk_clk_simple_remove(pdev);
+}
+
+static const struct of_device_id of_match_clk_mt6983_aud[] = {
+	{ .compatible = "mediatek,mt6983-audsys", .data = &aud_desc },
+	{ /* sentinel */ }
+};
+MODULE_DEVICE_TABLE(of, of_match_clk_mt6983_aud);
+
+static struct platform_driver clk_mt6983_aud_drv = {
+	.probe = clk_mt6983_aud_probe,
+	.remove = clk_mt6983_aud_remove,
+	.driver = {
+		.name = "clk-mt6983-aud",
+		.of_match_table = of_match_clk_mt6983_aud,
+	},
+};
+module_platform_driver(clk_mt6983_aud_drv);
+
+MODULE_DESCRIPTION("MediaTek MT6983 audio clocks driver");
+MODULE_LICENSE("GPL");
diff --git a/drivers/clk/mediatek/clk-mt6983-imp_iic_wrap.c b/drivers/clk/mediatek/clk-mt6983-imp_iic_wrap.c
new file mode 100644
index 000000000000..4222a97b1fe6
--- /dev/null
+++ b/drivers/clk/mediatek/clk-mt6983-imp_iic_wrap.c
@@ -0,0 +1,84 @@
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
+static const struct mtk_gate_regs imp_cg_regs = {
+	.set_ofs = 0xe08,
+	.clr_ofs = 0xe04,
+	.sta_ofs = 0xe00,
+};
+
+#define GATE_IMP(_id, _name, _parent, _shift)			\
+	GATE_MTK_FLAGS(_id, _name, _parent, &imp_cg_regs, _shift,	\
+		       &mtk_clk_gate_ops_setclr, CLK_OPS_PARENT_ENABLE)
+
+static const struct mtk_gate imp0_clks[] = {
+	GATE_IMP(CLK_IMPC_I2C10, "imp_i2c10", "i2c_sel", 0),
+	GATE_IMP(CLK_IMPC_I2C11, "imp_i2c11", "i2c_sel", 1),
+	GATE_IMP(CLK_IMPC_I2C12, "imp_i2c12", "i2c_sel", 2),
+	GATE_IMP(CLK_IMPC_I2C13, "imp_i2c13", "i2c_sel", 3),
+};
+
+static const struct mtk_clk_desc imp0_desc = {
+	.clks = imp0_clks,
+	.num_clks = ARRAY_SIZE(imp0_clks),
+};
+
+static const struct mtk_gate imp1_clks[] = {
+	GATE_IMP(CLK_IMPS_I2C1, "imp_i2c1", "i2c_sel", 0),
+	GATE_IMP(CLK_IMPS_I2C2, "imp_i2c2", "i2c_sel", 1),
+	GATE_IMP(CLK_IMPS_I2C3, "imp_i2c3", "i2c_sel", 2),
+	GATE_IMP(CLK_IMPS_I2C4, "imp_i2c4", "i2c_sel", 3),
+	GATE_IMP(CLK_IMPS_I2C7, "imp_i2c7", "i2c_sel", 4),
+	GATE_IMP(CLK_IMPS_I2C8, "imp_i2c8", "i2c_sel", 5),
+	GATE_IMP(CLK_IMPS_I2C9, "imp_i2c9", "i2c_sel", 6),
+};
+
+static const struct mtk_clk_desc imp1_desc = {
+	.clks = imp1_clks,
+	.num_clks = ARRAY_SIZE(imp1_clks),
+};
+
+static const struct mtk_gate imp2_clks[] = {
+	GATE_IMP(CLK_IMPW_I2C0, "imp_i2c0", "i2c_sel", 0),
+	GATE_IMP(CLK_IMPW_I2C5, "imp_i2c5", "i2c_sel", 1),
+	GATE_IMP(CLK_IMPW_I2C6, "imp_i2c6", "i2c_sel", 2),
+};
+
+static const struct mtk_clk_desc imp2_desc = {
+	.clks = imp2_clks,
+	.num_clks = ARRAY_SIZE(imp2_clks),
+};
+
+static const struct of_device_id of_match_clk_mt6983_imp_iic_wrap[] = {
+	{ .compatible = "mediatek,mt6983-imp-iic-wrap-c", .data = &imp0_desc },
+	{ .compatible = "mediatek,mt6983-imp-iic-wrap-s", .data = &imp1_desc },
+	{ .compatible = "mediatek,mt6983-imp-iic-wrap-w", .data = &imp2_desc },
+	{ /* sentinel */ }
+};
+MODULE_DEVICE_TABLE(of, of_match_clk_mt6983_imp_iic_wrap);
+
+static struct platform_driver clk_mt6983_imp_iic_wrap_drv = {
+	.probe = mtk_clk_simple_probe,
+	.remove = mtk_clk_simple_remove,
+	.driver = {
+		.name = "clk-mt6983-imp-iic-wrap",
+		.of_match_table = of_match_clk_mt6983_imp_iic_wrap,
+	},
+};
+module_platform_driver(clk_mt6983_imp_iic_wrap_drv);
+
+MODULE_DESCRIPTION("MediaTek MT6983 imp_iic_wrap clocks driver");
+MODULE_LICENSE("GPL");
diff --git a/drivers/clk/mediatek/clk-mt6983-ufs.c b/drivers/clk/mediatek/clk-mt6983-ufs.c
new file mode 100644
index 000000000000..7307cf1d1579
--- /dev/null
+++ b/drivers/clk/mediatek/clk-mt6983-ufs.c
@@ -0,0 +1,73 @@
+// SPDX-License-Identifier: GPL-2.0-only
+/*
+ * Copyright (c) 2026 Venkat Yadlapati <venkat.yadlapati@yahoo.com>
+ *
+ * The UFS configuration blocks of the MT6983 hold the resets of the UFS
+ * host controller. Their clock gates are left alone: the MediaTek
+ * kernel does not describe them on this SoC.
+ */
+
+#include <dt-bindings/reset/mediatek,mt6983-resets.h>
+#include <linux/mod_devicetable.h>
+#include <linux/module.h>
+#include <linux/platform_device.h>
+
+#include "clk-mtk.h"
+
+/* Writing a 1 asserts a reset at UFSCFG_RST_SET, deasserts it at +0x4 */
+#define UFSCFG_RST_SET		0x44
+
+static u16 ufscfg_rst_ofs[] = { UFSCFG_RST_SET };
+
+static u16 ufsao_rst_idx_map[] = {
+	[MT6983_UFSAO_RST_UNIPRO] = 1,
+};
+
+static u16 ufspdn_rst_idx_map[] = {
+	[MT6983_UFSPDN_RST_CRYPTO] = 0,
+	[MT6983_UFSPDN_RST_UFSHCI] = 1,
+};
+
+static const struct mtk_clk_rst_desc ufsao_rst_desc = {
+	.version = MTK_RST_SET_CLR,
+	.rst_bank_ofs = ufscfg_rst_ofs,
+	.rst_bank_nr = ARRAY_SIZE(ufscfg_rst_ofs),
+	.rst_idx_map = ufsao_rst_idx_map,
+	.rst_idx_map_nr = ARRAY_SIZE(ufsao_rst_idx_map),
+};
+
+static const struct mtk_clk_rst_desc ufspdn_rst_desc = {
+	.version = MTK_RST_SET_CLR,
+	.rst_bank_ofs = ufscfg_rst_ofs,
+	.rst_bank_nr = ARRAY_SIZE(ufscfg_rst_ofs),
+	.rst_idx_map = ufspdn_rst_idx_map,
+	.rst_idx_map_nr = ARRAY_SIZE(ufspdn_rst_idx_map),
+};
+
+static const struct mtk_clk_desc ufsao_desc = {
+	.rst_desc = &ufsao_rst_desc,
+};
+
+static const struct mtk_clk_desc ufspdn_desc = {
+	.rst_desc = &ufspdn_rst_desc,
+};
+
+static const struct of_device_id of_match_clk_mt6983_ufs[] = {
+	{ .compatible = "mediatek,mt6983-ufscfg-ao", .data = &ufsao_desc },
+	{ .compatible = "mediatek,mt6983-ufscfg-pdn", .data = &ufspdn_desc },
+	{ /* sentinel */ }
+};
+MODULE_DEVICE_TABLE(of, of_match_clk_mt6983_ufs);
+
+static struct platform_driver clk_mt6983_ufs_drv = {
+	.probe = mtk_clk_simple_probe,
+	.remove = mtk_clk_simple_remove,
+	.driver = {
+		.name = "clk-mt6983-ufs",
+		.of_match_table = of_match_clk_mt6983_ufs,
+	},
+};
+module_platform_driver(clk_mt6983_ufs_drv);
+
+MODULE_DESCRIPTION("MediaTek MT6983 UFS configuration resets driver");
+MODULE_LICENSE("GPL");

-- 
2.56.1

