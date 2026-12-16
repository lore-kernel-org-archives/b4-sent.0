From: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
Date: Thu, 17 Dec 2026 01:05:20 +0530
Subject: [PATCH v2 4/4] clk: mediatek: Add MT6983 multimedia clock
 controllers
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261217-aries-clk-v2-4-812507bed2a1@yahoo.com>
References: <20261217-aries-clk-v2-0-812507bed2a1@yahoo.com>
In-Reply-To: <20261217-aries-clk-v2-0-812507bed2a1@yahoo.com>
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
 Roman Vivchar <rva333@protonmail.com>, 
 =?utf-8?q?Uwe_Kleine-K=C3=B6nig?= <u.kleine-koenig@baylibre.com>, 
 Venkat Yadlapati <venkat.yadlapati@yahoo.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797449716; l=24713;
 i=venkat.yadlapati@yahoo.com; s=20261023; h=from:subject:message-id;
 bh=qFI/j1agjUNFahKvz1yj2qzDYShZiBHc2IsBgKbrqjY=;
 b=D7w5N+cxGfDim5szupEQiCG31wYS9OZajs3iWLM8reot3MFhTOuwelVsOzbmlTzATSw6IYp7g
 72Q4moAN5QjAkNE/pnohqOubELho+tsYvunPVG1yvuXsBb7LsQAbz6w
X-Developer-Key: i=venkat.yadlapati@yahoo.com; a=ed25519;
 pk=e8KStCtEMvUP1Se/riB/KVnDAQFEVR2Dw2PcuA8/eME=
X-Endpoint-Received: by B4 Relay for venkat.yadlapati@yahoo.com/20261023 with auth_id=1303
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add the clock drivers for the MT6983 camera (camsys), display (dispsys0
and dispsys1), video decoder (vdecsys and vdecsys_soc) and video encoder
(vencsys and vencsys_c1) gates. As on the other MediaTek SoCs, the
display gates are registered on a platform device created by mtk-mmsys;
MT6983 support for mtk-mmsys comes with the display series.

When the power controller isolates the bus of a video decoder domain,
the local SMI arbiter (LARB) of the decoder needs its clock: without it,
the bus protection handshake never completes. The last consumer of that
clock has suspended by then, and a clock framework request would resume
the domain, so the decoder clock driver turns the LARB gate on directly
from a genpd PRE_OFF notifier, and gives it back once the domain is on
again.

Signed-off-by: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
---
 drivers/clk/mediatek/Kconfig           |  42 +++++++++
 drivers/clk/mediatek/Makefile          |   4 +
 drivers/clk/mediatek/clk-mt6983-cam.c  |  61 ++++++++++++
 drivers/clk/mediatek/clk-mt6983-disp.c | 167 +++++++++++++++++++++++++++++++++
 drivers/clk/mediatek/clk-mt6983-vdec.c | 157 +++++++++++++++++++++++++++++++
 drivers/clk/mediatek/clk-mt6983-venc.c |  74 +++++++++++++++
 6 files changed, 505 insertions(+)

diff --git a/drivers/clk/mediatek/Kconfig b/drivers/clk/mediatek/Kconfig
index 327aec40ff7e..3a9d4e4576ff 100644
--- a/drivers/clk/mediatek/Kconfig
+++ b/drivers/clk/mediatek/Kconfig
@@ -394,6 +394,26 @@ config COMMON_CLK_MT6983_AUDSYS
 	  and the audio codec connection.
 	  Say Y or M here if you want audio on an MT6983 based device.
 
+config COMMON_CLK_MT6983_CAMSYS
+	tristate "Clock driver for MediaTek MT6983 camera subsystem"
+	depends on COMMON_CLK_MT6983
+	default COMMON_CLK_MT6983
+	help
+	  This driver supports the clock gates of the MediaTek MT6983
+	  camera subsystem, which feed the sensor interface, the camera
+	  DMA engines and the image signal processor.
+	  Say Y or M here if you want camera capture on an MT6983 device.
+
+config COMMON_CLK_MT6983_DISPSYS
+	tristate "Clock driver for MediaTek MT6983 display subsystems"
+	depends on COMMON_CLK_MT6983 && MTK_MMSYS
+	default COMMON_CLK_MT6983 && MTK_MMSYS
+	help
+	  This driver supports the clock gates of the MediaTek MT6983
+	  DISPSYS0 and DISPSYS1 display subsystems, which are provided by
+	  the multimedia system controller driver.
+	  Say Y or M here if you want the display of an MT6983 device.
+
 config COMMON_CLK_MT6983_IMP_IIC_WRAP
 	tristate "Clock driver for MediaTek MT6983 imp_iic_wrap"
 	depends on COMMON_CLK_MT6983
@@ -415,6 +435,28 @@ config COMMON_CLK_MT6983_UFS
 	  driver needs them, so say Y or M here if the device boots from
 	  UFS storage.
 
+config COMMON_CLK_MT6983_VDECSYS
+	tristate "Clock driver for MediaTek MT6983 video decoders"
+	depends on COMMON_CLK_MT6983
+	depends on PM_GENERIC_DOMAINS
+	default COMMON_CLK_MT6983
+	help
+	  This driver supports the clock gates of the MediaTek MT6983
+	  video decoder core and latency engine, and of their local
+	  SMI arbiters.
+	  Say Y or M here if you want hardware video decoding.
+
+config COMMON_CLK_MT6983_VENCSYS
+	tristate "Clock driver for MediaTek MT6983 video encoders"
+	depends on COMMON_CLK_MT6983
+	default COMMON_CLK_MT6983
+	help
+	  This driver supports the clock gates of both MediaTek MT6983
+	  video encoder subsystems. The gates feed the video encoder, the
+	  JPEG engines, the local SMI arbiter, and the multimedia bus
+	  bridges.
+	  Say Y or M here if you want hardware video encoding.
+
 config COMMON_CLK_MT7622
 	tristate "Clock driver for MediaTek MT7622"
 	depends on ARCH_MEDIATEK || COMPILE_TEST
diff --git a/drivers/clk/mediatek/Makefile b/drivers/clk/mediatek/Makefile
index 7c2ce1a62706..336188249346 100644
--- a/drivers/clk/mediatek/Makefile
+++ b/drivers/clk/mediatek/Makefile
@@ -38,8 +38,12 @@ obj-$(CONFIG_COMMON_CLK_MT6983) += clk-mt6983-apmixedsys.o clk-mt6983-topckgen.o
 				   clk-mt6983-vlpckgen.o clk-mt6983-infra_ao.o \
 				   clk-mt6983-peri_ao.o
 obj-$(CONFIG_COMMON_CLK_MT6983_AUDSYS) += clk-mt6983-aud.o
+obj-$(CONFIG_COMMON_CLK_MT6983_CAMSYS) += clk-mt6983-cam.o
+obj-$(CONFIG_COMMON_CLK_MT6983_DISPSYS) += clk-mt6983-disp.o
 obj-$(CONFIG_COMMON_CLK_MT6983_IMP_IIC_WRAP) += clk-mt6983-imp_iic_wrap.o
 obj-$(CONFIG_COMMON_CLK_MT6983_UFS) += clk-mt6983-ufs.o
+obj-$(CONFIG_COMMON_CLK_MT6983_VDECSYS) += clk-mt6983-vdec.o
+obj-$(CONFIG_COMMON_CLK_MT6983_VENCSYS) += clk-mt6983-venc.o
 obj-$(CONFIG_COMMON_CLK_MT2701) += clk-mt2701.o
 obj-$(CONFIG_COMMON_CLK_MT2701_AUDSYS) += clk-mt2701-aud.o
 obj-$(CONFIG_COMMON_CLK_MT2701_BDPSYS) += clk-mt2701-bdp.o
diff --git a/drivers/clk/mediatek/clk-mt6983-cam.c b/drivers/clk/mediatek/clk-mt6983-cam.c
new file mode 100644
index 000000000000..1b35002b236e
--- /dev/null
+++ b/drivers/clk/mediatek/clk-mt6983-cam.c
@@ -0,0 +1,61 @@
+// SPDX-License-Identifier: GPL-2.0-only
+/*
+ * Copyright (c) 2020 MediaTek Inc.
+ * Copyright (c) 2026 Venkat Yadlapati <venkat.yadlapati@yahoo.com>
+ */
+
+#include <dt-bindings/clock/mediatek,mt6983-camsys.h>
+#include <linux/module.h>
+#include <linux/platform_device.h>
+
+#include "clk-gate.h"
+#include "clk-mtk.h"
+
+static const struct mtk_gate_regs cam_cg_regs = {
+	.sta_ofs = 0x0,
+	.set_ofs = 0x4,
+	.clr_ofs = 0x8,
+};
+
+#define GATE_CAM(_id, _name, _parent, _bit) \
+	GATE_MTK(_id, _name, _parent, &cam_cg_regs, _bit, &mtk_clk_gate_ops_setclr)
+
+static const struct mtk_gate cam_clks[] = {
+	GATE_CAM(CLK_CAM_LARB13, "cam_larb13", "cam_sel", 0),
+	GATE_CAM(CLK_CAM_MAIN, "cam_main", "cam_sel", 2),
+	GATE_CAM(CLK_CAM_TG, "cam_tg", "camtm_sel", 7),
+	GATE_CAM(CLK_CAM_SENINF, "cam_seninf", "cam_sel", 8),
+	GATE_CAM(CLK_CAM_CAMSVA, "cam_camsva", "cam_sel", 9),
+	GATE_CAM(CLK_CAM_CAMSV_TOP, "cam_camsv_top", "cam_sel", 19),
+	GATE_CAM(CLK_CAM_CAMSV_CQ_A, "cam_camsv_cq_a", "cam_sel", 20),
+	GATE_CAM(CLK_CAM_CAMSV_CQ_C, "cam_camsv_cq_c", "cam_sel", 22),
+	GATE_CAM(CLK_CAM_ADL, "cam_adl", "cam_sel", 23),
+	GATE_CAM(CLK_CAM_CAM2MM0_GALS, "cam_cam2mm0_gals", "cam_sel", 29),
+	GATE_CAM(CLK_CAM_CAM2MM1_GALS, "cam_cam2mm1_gals", "cam_sel", 30),
+	GATE_CAM(CLK_CAM_CAM2SYS_GALS, "cam_cam2sys_gals", "cam_sel", 31),
+};
+
+static const struct mtk_clk_desc cam_desc = {
+	.clks = cam_clks,
+	.num_clks = ARRAY_SIZE(cam_clks),
+	.need_runtime_pm = true,
+};
+
+static const struct of_device_id of_match_clk_mt6983_cam[] = {
+	{ .compatible = "mediatek,mt6983-camsys", .data = &cam_desc },
+	{ /* sentinel */ }
+};
+MODULE_DEVICE_TABLE(of, of_match_clk_mt6983_cam);
+
+static struct platform_driver mt6983_cam_clk_driver = {
+	.probe = mtk_clk_simple_probe,
+	.remove = mtk_clk_simple_remove,
+	.driver = {
+		.name = "clk-mt6983-cam",
+		.of_match_table = of_match_clk_mt6983_cam,
+	},
+};
+module_platform_driver(mt6983_cam_clk_driver);
+
+MODULE_DESCRIPTION("MediaTek MT6983 camera subsystem clocks");
+MODULE_LICENSE("GPL");
diff --git a/drivers/clk/mediatek/clk-mt6983-disp.c b/drivers/clk/mediatek/clk-mt6983-disp.c
new file mode 100644
index 000000000000..f9f98a332212
--- /dev/null
+++ b/drivers/clk/mediatek/clk-mt6983-disp.c
@@ -0,0 +1,167 @@
+// SPDX-License-Identifier: GPL-2.0-only
+/*
+ * Copyright (c) 2020 MediaTek Inc.
+ * Copyright (c) 2026 Venkat Yadlapati <venkat.yadlapati@yahoo.com>
+ */
+
+#include <dt-bindings/clock/mediatek,mt6983-dispsys.h>
+#include <linux/clk-provider.h>
+#include <linux/module.h>
+#include <linux/platform_device.h>
+
+#include "clk-gate.h"
+#include "clk-mtk.h"
+
+static const struct mtk_gate_regs disp_0_cg_regs = {
+	.set_ofs = 0x104,
+	.clr_ofs = 0x108,
+	.sta_ofs = 0x100,
+};
+
+static const struct mtk_gate_regs disp_1_cg_regs = {
+	.set_ofs = 0x114,
+	.clr_ofs = 0x118,
+	.sta_ofs = 0x110,
+};
+
+static const struct mtk_gate_regs disp_2_cg_regs = {
+	.set_ofs = 0x1a4,
+	.clr_ofs = 0x1a8,
+	.sta_ofs = 0x1a0,
+};
+
+#define GATE_DISP(_bank, _id, _name, _parent, _shift)			\
+	GATE_MTK(_id, _name, _parent, &disp_##_bank##_cg_regs, _shift,	\
+		 &mtk_clk_gate_ops_setclr)
+
+static const struct mtk_gate disp0_clks[] = {
+	GATE_DISP(0, CLK_DISP0_DISP_MUTEX, "disp0_disp_mutex", "disp0_sel", 0),
+	GATE_DISP(0, CLK_DISP0_DISP_OVL0, "disp0_disp_ovl0", "disp0_sel", 1),
+	GATE_DISP(0, CLK_DISP0_DISP_MERGE0, "disp0_disp_merge0", "disp0_sel", 2),
+	GATE_DISP(0, CLK_DISP0_DISP_FAKE_ENG0, "disp0_disp_fake_eng0", "disp0_sel", 3),
+	GATE_DISP(0, CLK_DISP0_INLINEROT, "disp0_inlinerot", "disp0_sel", 4),
+	GATE_DISP(0, CLK_DISP0_DISP_WDMA0, "disp0_disp_wdma0", "disp0_sel", 5),
+	GATE_DISP(0, CLK_DISP0_DISP_FAKE_ENG1, "disp0_disp_fake_eng1", "disp0_sel", 6),
+	GATE_DISP(0, CLK_DISP0_DISP_DPI0, "disp0_disp_dpi0", "disp0_sel", 7),
+	GATE_DISP(0, CLK_DISP0_DISP_OVL0_2L_NWCG, "disp0_disp_ovl0_2l_nwcg", "disp0_sel", 8),
+	GATE_DISP(0, CLK_DISP0_DISP_RDMA0, "disp0_disp_rdma0", "disp0_sel", 9),
+	GATE_DISP(0, CLK_DISP0_DISP_RDMA1, "disp0_disp_rdma1", "disp0_sel", 10),
+	GATE_DISP(0, CLK_DISP0_DISP_DLI_ASYNC0, "disp0_disp_dli_async0", "disp0_sel", 11),
+	GATE_DISP(0, CLK_DISP0_DISP_DLI_ASYNC1, "disp0_disp_dli_async1", "disp0_sel", 12),
+	GATE_DISP(0, CLK_DISP0_DISP_DLI_ASYNC2, "disp0_disp_dli_async2", "disp0_sel", 13),
+	GATE_DISP(0, CLK_DISP0_DISP_DLO_ASYNC0, "disp0_disp_dlo_async0", "disp0_sel", 14),
+	GATE_DISP(0, CLK_DISP0_DISP_DLO_ASYNC1, "disp0_disp_dlo_async1", "disp0_sel", 15),
+	GATE_DISP(0, CLK_DISP0_DISP_DLO_ASYNC2, "disp0_disp_dlo_async2", "disp0_sel", 16),
+	GATE_DISP(0, CLK_DISP0_DISP_RSZ0, "disp0_disp_rsz0", "disp0_sel", 17),
+	GATE_DISP(0, CLK_DISP0_DISP_COLOR0, "disp0_disp_color0", "disp0_sel", 18),
+	GATE_DISP(0, CLK_DISP0_DISP_CCORR0, "disp0_disp_ccorr0", "disp0_sel", 19),
+	GATE_DISP(0, CLK_DISP0_DISP_CCORR1, "disp0_disp_ccorr1", "disp0_sel", 20),
+	GATE_DISP(0, CLK_DISP0_DISP_AAL0, "disp0_disp_aal0", "disp0_sel", 21),
+	GATE_DISP(0, CLK_DISP0_DISP_GAMMA0, "disp0_disp_gamma0", "disp0_sel", 22),
+	GATE_DISP(0, CLK_DISP0_DISP_POSTMASK0, "disp0_disp_postmask0", "disp0_sel", 23),
+	GATE_DISP(0, CLK_DISP0_DISP_DITHER0, "disp0_disp_dither0", "disp0_sel", 24),
+	GATE_DISP(0, CLK_DISP0_DISP_CM0, "disp0_disp_cm0", "disp0_sel", 25),
+	GATE_DISP(0, CLK_DISP0_DISP_SPR0, "disp0_disp_spr0", "disp0_sel", 26),
+	GATE_DISP(0, CLK_DISP0_DISP_DSC_WRAP0, "disp0_disp_dsc_wrap0", "disp0_sel", 27),
+	GATE_DISP(0, CLK_DISP0_DISP_DSI0, "disp0_disp_dsi0", "disp0_sel", 29),
+	GATE_DISP(0, CLK_DISP0_DISP_UFBC_WDMA0, "disp0_disp_ufbc_wdma0", "disp0_sel", 30),
+	GATE_DISP(0, CLK_DISP0_DISP_WDMA1, "disp0_disp_wdma1", "disp0_sel", 31),
+	GATE_DISP(1, CLK_DISP0_DISP_DP_INTF0, "disp0_disp_dp_intf0", "disp0_sel", 0),
+	GATE_DISP(1, CLK_DISP0_APB_BUS, "disp0_apb_bus", "disp0_sel", 1),
+	GATE_DISP(1, CLK_DISP0_DISP_TDSHP0, "disp0_disp_tdshp0", "disp0_sel", 2),
+	GATE_DISP(1, CLK_DISP0_DISP_C3D0, "disp0_disp_c3d0", "disp0_sel", 3),
+	GATE_DISP(1, CLK_DISP0_DISP_Y2R0, "disp0_disp_y2r0", "disp0_sel", 4),
+	GATE_DISP(1, CLK_DISP0_DISP_MDP_AAL0, "disp0_disp_mdp_aal0", "disp0_sel", 5),
+	GATE_DISP(1, CLK_DISP0_DISP_CHIST0, "disp0_disp_chist0", "disp0_sel", 6),
+	GATE_DISP(1, CLK_DISP0_DISP_CHIST1, "disp0_disp_chist1", "disp0_sel", 7),
+	GATE_DISP(1, CLK_DISP0_DISP_OVL0_2L, "disp0_disp_ovl0_2l", "disp0_sel", 8),
+	GATE_DISP(1, CLK_DISP0_DISP_DLI_ASYNC3, "disp0_disp_dli_async3", "disp0_sel", 9),
+	GATE_DISP(1, CLK_DISP0_DISP_DLO_ASYNC3, "disp0_disp_dlo_async3", "disp0_sel", 10),
+	GATE_DISP(1, CLK_DISP0_DISP_OVL1_2L, "disp0_disp_ovl1_2l", "disp0_sel", 12),
+	GATE_DISP(1, CLK_DISP0_DISP_OVL1_2L_NWCG, "disp0_disp_ovl1_2l_nwcg", "disp0_sel", 16),
+	GATE_DISP(1, CLK_DISP0_SMI_SUB_COMM, "disp0_smi_sub_comm", "disp0_sel", 20),
+	GATE_DISP(2, CLK_DISP0_DSI_CLK, "disp0_dsi_clk", "dsi_occ_sel", 0),
+	GATE_DISP(2, CLK_DISP0_DP_CLK, "disp0_dp_clk", "dp_sel", 1),
+	GATE_DISP(2, CLK_DISP0_26M_CLK, "disp0_26m_clk", "clk26m", 11),
+};
+
+static const struct mtk_gate disp1_clks[] = {
+	GATE_DISP(0, CLK_DISP1_DISP_MUTEX, "disp1_disp_mutex", "disp1_sel", 0),
+	GATE_DISP(0, CLK_DISP1_DISP_OVL0, "disp1_disp_ovl0", "disp1_sel", 1),
+	GATE_DISP(0, CLK_DISP1_DISP_MERGE0, "disp1_disp_merge0", "disp1_sel", 2),
+	GATE_DISP(0, CLK_DISP1_DISP_FAKE_ENG0, "disp1_disp_fake_eng0", "disp1_sel", 3),
+	GATE_DISP(0, CLK_DISP1_INLINEROT, "disp1_inlinerot", "disp1_sel", 4),
+	GATE_DISP(0, CLK_DISP1_DISP_WDMA0, "disp1_disp_wdma0", "disp1_sel", 5),
+	GATE_DISP(0, CLK_DISP1_DISP_FAKE_ENG1, "disp1_disp_fake_eng1", "disp1_sel", 6),
+	GATE_DISP(0, CLK_DISP1_DISP_DPI0, "disp1_disp_dpi0", "disp1_sel", 7),
+	GATE_DISP(0, CLK_DISP1_DISP_OVL0_2L_NWCG, "disp1_disp_ovl0_2l_nwcg", "disp1_sel", 8),
+	GATE_DISP(0, CLK_DISP1_DISP_RDMA0, "disp1_disp_rdma0", "disp1_sel", 9),
+	GATE_DISP(0, CLK_DISP1_DISP_RDMA1, "disp1_disp_rdma1", "disp1_sel", 10),
+	GATE_DISP(0, CLK_DISP1_DISP_DLI_ASYNC0, "disp1_disp_dli_async0", "disp1_sel", 11),
+	GATE_DISP(0, CLK_DISP1_DISP_DLI_ASYNC1, "disp1_disp_dli_async1", "disp1_sel", 12),
+	GATE_DISP(0, CLK_DISP1_DISP_DLI_ASYNC2, "disp1_disp_dli_async2", "disp1_sel", 13),
+	GATE_DISP(0, CLK_DISP1_DISP_DLO_ASYNC0, "disp1_disp_dlo_async0", "disp1_sel", 14),
+	GATE_DISP(0, CLK_DISP1_DISP_DLO_ASYNC1, "disp1_disp_dlo_async1", "disp1_sel", 15),
+	GATE_DISP(0, CLK_DISP1_DISP_DLO_ASYNC2, "disp1_disp_dlo_async2", "disp1_sel", 16),
+	GATE_DISP(0, CLK_DISP1_DISP_RSZ0, "disp1_disp_rsz0", "disp1_sel", 17),
+	GATE_DISP(0, CLK_DISP1_DISP_COLOR0, "disp1_disp_color0", "disp1_sel", 18),
+	GATE_DISP(0, CLK_DISP1_DISP_CCORR0, "disp1_disp_ccorr0", "disp1_sel", 19),
+	GATE_DISP(0, CLK_DISP1_DISP_CCORR1, "disp1_disp_ccorr1", "disp1_sel", 20),
+	GATE_DISP(0, CLK_DISP1_DISP_AAL0, "disp1_disp_aal0", "disp1_sel", 21),
+	GATE_DISP(0, CLK_DISP1_DISP_GAMMA0, "disp1_disp_gamma0", "disp1_sel", 22),
+	GATE_DISP(0, CLK_DISP1_DISP_POSTMASK0, "disp1_disp_postmask0", "disp1_sel", 23),
+	GATE_DISP(0, CLK_DISP1_DISP_DITHER0, "disp1_disp_dither0", "disp1_sel", 24),
+	GATE_DISP(0, CLK_DISP1_DISP_CM0, "disp1_disp_cm0", "disp1_sel", 25),
+	GATE_DISP(0, CLK_DISP1_DISP_SPR0, "disp1_disp_spr0", "disp1_sel", 26),
+	GATE_DISP(0, CLK_DISP1_DISP_DSC_WRAP0, "disp1_disp_dsc_wrap0", "disp1_sel", 27),
+	GATE_DISP(0, CLK_DISP1_DISP_DSI0, "disp1_disp_dsi0", "disp1_sel", 29),
+	GATE_DISP(0, CLK_DISP1_DISP_UFBC_WDMA0, "disp1_disp_ufbc_wdma0", "disp1_sel", 30),
+	GATE_DISP(0, CLK_DISP1_DISP_WDMA1, "disp1_disp_wdma1", "disp1_sel", 31),
+	GATE_DISP(1, CLK_DISP1_DISP_DP_INTF0, "disp1_disp_dp_intf0", "disp1_sel", 0),
+	GATE_DISP(1, CLK_DISP1_APB_BUS, "disp1_apb_bus", "disp1_sel", 1),
+	GATE_DISP(1, CLK_DISP1_DISP_TDSHP0, "disp1_disp_tdshp0", "disp1_sel", 2),
+	GATE_DISP(1, CLK_DISP1_DISP_C3D0, "disp1_disp_c3d0", "disp1_sel", 3),
+	GATE_DISP(1, CLK_DISP1_DISP_Y2R0, "disp1_disp_y2r0", "disp1_sel", 4),
+	GATE_DISP(1, CLK_DISP1_DISP_MDP_AAL0, "disp1_disp_mdp_aal0", "disp1_sel", 5),
+	GATE_DISP(1, CLK_DISP1_DISP_CHIST0, "disp1_disp_chist0", "disp1_sel", 6),
+	GATE_DISP(1, CLK_DISP1_DISP_CHIST1, "disp1_disp_chist1", "disp1_sel", 7),
+	GATE_DISP(1, CLK_DISP1_DISP_OVL0_2L, "disp1_disp_ovl0_2l", "disp1_sel", 8),
+	GATE_DISP(1, CLK_DISP1_DISP_DLI_ASYNC3, "disp1_disp_dli_async3", "disp1_sel", 9),
+	GATE_DISP(1, CLK_DISP1_DISP_DLO_ASYNC3, "disp1_disp_dlo_async3", "disp1_sel", 10),
+	GATE_DISP(1, CLK_DISP1_DISP_OVL1_2L, "disp1_disp_ovl1_2l", "disp1_sel", 12),
+	GATE_DISP(1, CLK_DISP1_DISP_OVL1_2L_NWCG, "disp1_disp_ovl1_2l_nwcg", "disp1_sel", 16),
+	GATE_DISP(1, CLK_DISP1_SMI_SUB_COMM, "disp1_smi_sub_comm", "disp1_sel", 20),
+	GATE_DISP(2, CLK_DISP1_DSI_CLK, "disp1_dsi_clk", "dsi_occ_sel", 0),
+	GATE_DISP(2, CLK_DISP1_DP_CLK, "disp1_dp_clk", "dp_sel", 1),
+	GATE_DISP(2, CLK_DISP1_26M_CLK, "disp1_26m_clk", "clk26m", 11),
+};
+
+static const struct mtk_clk_desc disp0_desc = {
+	.clks = disp0_clks,
+	.num_clks = ARRAY_SIZE(disp0_clks),
+};
+
+static const struct mtk_clk_desc disp1_desc = {
+	.clks = disp1_clks,
+	.num_clks = ARRAY_SIZE(disp1_clks),
+};
+
+static const struct platform_device_id clk_mt6983_disp_id_table[] = {
+	{ .name = "clk-mt6983-disp0", .driver_data = (kernel_ulong_t)&disp0_desc },
+	{ .name = "clk-mt6983-disp1", .driver_data = (kernel_ulong_t)&disp1_desc },
+	{ /* sentinel */ }
+};
+MODULE_DEVICE_TABLE(platform, clk_mt6983_disp_id_table);
+
+static struct platform_driver clk_mt6983_disp_drv = {
+	.probe = mtk_clk_pdev_probe,
+	.remove = mtk_clk_pdev_remove,
+	.driver = {
+		.name = "clk-mt6983-disp",
+	},
+	.id_table = clk_mt6983_disp_id_table,
+};
+module_platform_driver(clk_mt6983_disp_drv);
+
+MODULE_DESCRIPTION("MediaTek MT6983 display subsystem clocks driver");
+MODULE_LICENSE("GPL");
diff --git a/drivers/clk/mediatek/clk-mt6983-vdec.c b/drivers/clk/mediatek/clk-mt6983-vdec.c
new file mode 100644
index 000000000000..fa6715d1f70f
--- /dev/null
+++ b/drivers/clk/mediatek/clk-mt6983-vdec.c
@@ -0,0 +1,157 @@
+// SPDX-License-Identifier: GPL-2.0-only
+/*
+ * Copyright (c) 2020 MediaTek Inc.
+ * Copyright (c) 2026 Venkat Yadlapati <venkat.yadlapati@yahoo.com>
+ */
+
+#include <dt-bindings/clock/mediatek,mt6983-vdecsys.h>
+#include <linux/mfd/syscon.h>
+#include <linux/module.h>
+#include <linux/platform_device.h>
+#include <linux/pm_domain.h>
+#include <linux/regmap.h>
+
+#include "clk-gate.h"
+#include "clk-mtk.h"
+
+#define VDEC_LARB_CLK	BIT(0)
+
+struct mt6983_vdec_clk {
+	struct notifier_block notifier;
+	struct regmap *regmap;
+	bool larb_forced;
+};
+
+static const struct mtk_gate_regs vdec_main_regs = {
+	.set_ofs = 0x0,
+	.clr_ofs = 0x4,
+	.sta_ofs = 0x0,
+};
+
+static const struct mtk_gate_regs vdec_larb_regs = {
+	.set_ofs = 0x8,
+	.clr_ofs = 0xc,
+	.sta_ofs = 0x8,
+};
+
+static const struct mtk_gate_regs vdec_lat_regs = {
+	.set_ofs = 0x200,
+	.clr_ofs = 0x204,
+	.sta_ofs = 0x200,
+};
+
+#define GATE_VDEC(_id, _name, _regs, _shift)				\
+	GATE_MTK(_id, _name, "vdec_sel", _regs, _shift, &mtk_clk_gate_ops_setclr_inv)
+
+static const struct mtk_gate vdec_soc_clks[] = {
+	GATE_VDEC(CLK_VDEC_MAIN, "vdec_soc_main", &vdec_main_regs, 0),
+	GATE_VDEC(CLK_VDEC_ACTIVE, "vdec_soc_active", &vdec_main_regs, 4),
+	GATE_VDEC(CLK_VDEC_ENGINE, "vdec_soc_engine", &vdec_main_regs, 8),
+	GATE_VDEC(CLK_VDEC_LAT, "vdec_soc_lat", &vdec_lat_regs, 0),
+	GATE_VDEC(CLK_VDEC_LAT_ACTIVE, "vdec_soc_lat_active", &vdec_lat_regs, 4),
+	GATE_VDEC(CLK_VDEC_LAT_ENGINE, "vdec_soc_lat_engine", &vdec_lat_regs, 8),
+	GATE_VDEC(CLK_VDEC_LARB, "vdec_soc_larb", &vdec_larb_regs, 0),
+};
+
+static const struct mtk_gate vdec_core_clks[] = {
+	GATE_VDEC(CLK_VDEC_MAIN, "vdec_core_main", &vdec_main_regs, 0),
+	GATE_VDEC(CLK_VDEC_ACTIVE, "vdec_core_active", &vdec_main_regs, 4),
+	GATE_VDEC(CLK_VDEC_ENGINE, "vdec_core_engine", &vdec_main_regs, 8),
+	GATE_VDEC(CLK_VDEC_LAT, "vdec_core_lat", &vdec_lat_regs, 0),
+	GATE_VDEC(CLK_VDEC_LAT_ACTIVE, "vdec_core_lat_active", &vdec_lat_regs, 4),
+	GATE_VDEC(CLK_VDEC_LAT_ENGINE, "vdec_core_lat_engine", &vdec_lat_regs, 8),
+	GATE_VDEC(CLK_VDEC_LARB, "vdec_core_larb", &vdec_larb_regs, 0),
+};
+
+static const struct mtk_clk_desc vdec_soc_desc = {
+	.clks = vdec_soc_clks,
+	.num_clks = ARRAY_SIZE(vdec_soc_clks),
+	.need_runtime_pm = true,
+};
+
+static const struct mtk_clk_desc vdec_core_desc = {
+	.clks = vdec_core_clks,
+	.num_clks = ARRAY_SIZE(vdec_core_clks),
+	.need_runtime_pm = true,
+};
+
+static const struct of_device_id of_match_clk_mt6983_vdec[] = {
+	{ .compatible = "mediatek,mt6983-vdecsys", .data = &vdec_core_desc },
+	{ .compatible = "mediatek,mt6983-vdecsys-soc", .data = &vdec_soc_desc },
+	{ /* sentinel */ }
+};
+MODULE_DEVICE_TABLE(of, of_match_clk_mt6983_vdec);
+
+static int mt6983_vdec_clk_power(struct notifier_block *notifier, unsigned long event,
+				 void *data)
+{
+	struct mt6983_vdec_clk *vdec = container_of(notifier, struct mt6983_vdec_clk, notifier);
+	u32 status;
+	int ret = 0;
+
+	/*
+	 * Bus isolation needs the LARB clock after the last consumer has
+	 * suspended. A clock framework request here would resume this domain.
+	 */
+	if (event == GENPD_NOTIFY_PRE_OFF) {
+		ret = regmap_read(vdec->regmap, vdec_larb_regs.sta_ofs, &status);
+		if (ret || (status & VDEC_LARB_CLK))
+			return notifier_from_errno(ret);
+
+		ret = regmap_write(vdec->regmap, vdec_larb_regs.set_ofs, VDEC_LARB_CLK);
+		if (!ret)
+			vdec->larb_forced = true;
+	} else if (event == GENPD_NOTIFY_ON && vdec->larb_forced) {
+		ret = regmap_write(vdec->regmap, vdec_larb_regs.clr_ofs, VDEC_LARB_CLK);
+		if (!ret)
+			vdec->larb_forced = false;
+	}
+
+	return notifier_from_errno(ret);
+}
+
+static void mt6983_vdec_clk_remove_notifier(void *data)
+{
+	dev_pm_genpd_remove_notifier(data);
+}
+
+static int mt6983_vdec_clk_probe(struct platform_device *pdev)
+{
+	struct device *dev = &pdev->dev;
+	struct mt6983_vdec_clk *vdec;
+	int ret;
+
+	vdec = devm_kzalloc_obj(dev, *vdec);
+	if (!vdec)
+		return -ENOMEM;
+	vdec->regmap = device_node_to_regmap(dev->of_node);
+	if (IS_ERR(vdec->regmap))
+		return PTR_ERR(vdec->regmap);
+
+	/*
+	 * Before the clocks: the domain may be turned off as soon as
+	 * mtk_clk_simple_probe() drops its runtime PM reference.
+	 */
+	vdec->notifier.notifier_call = mt6983_vdec_clk_power;
+	ret = dev_pm_genpd_add_notifier(dev, &vdec->notifier);
+	if (ret)
+		return dev_err_probe(dev, ret, "registering power-domain notifier\n");
+	ret = devm_add_action_or_reset(dev, mt6983_vdec_clk_remove_notifier, dev);
+	if (ret)
+		return ret;
+
+	return mtk_clk_simple_probe(pdev);
+}
+
+static struct platform_driver clk_mt6983_vdec_driver = {
+	.probe = mt6983_vdec_clk_probe,
+	.remove = mtk_clk_simple_remove,
+	.driver = {
+		.name = "clk-mt6983-vdec",
+		.of_match_table = of_match_clk_mt6983_vdec,
+	},
+};
+module_platform_driver(clk_mt6983_vdec_driver);
+
+MODULE_DESCRIPTION("MediaTek MT6983 video decoder clocks");
+MODULE_LICENSE("GPL");
diff --git a/drivers/clk/mediatek/clk-mt6983-venc.c b/drivers/clk/mediatek/clk-mt6983-venc.c
new file mode 100644
index 000000000000..24873fca029b
--- /dev/null
+++ b/drivers/clk/mediatek/clk-mt6983-venc.c
@@ -0,0 +1,74 @@
+// SPDX-License-Identifier: GPL-2.0-only
+/*
+ * Copyright (c) 2020 MediaTek Inc.
+ * Copyright (c) 2026 Venkat Yadlapati <venkat.yadlapati@yahoo.com>
+ */
+
+#include <dt-bindings/clock/mediatek,mt6983-vencsys.h>
+#include <linux/module.h>
+#include <linux/platform_device.h>
+
+#include "clk-gate.h"
+#include "clk-mtk.h"
+
+static const struct mtk_gate_regs venc_cg_regs = {
+	.set_ofs = 0x4,
+	.clr_ofs = 0x8,
+	.sta_ofs = 0x0,
+};
+
+#define GATE_VENC(_id, _name, _shift)					\
+	GATE_MTK(_id, _name, "venc_sel", &venc_cg_regs, _shift,		\
+		 &mtk_clk_gate_ops_setclr_inv)
+
+static const struct mtk_gate venc0_clks[] = {
+	GATE_VENC(CLK_VENC_LARB, "venc0_larb", 0),
+	GATE_VENC(CLK_VENC_VENC, "venc0_venc", 4),
+	GATE_VENC(CLK_VENC_JPGENC, "venc0_jpgenc", 8),
+	GATE_VENC(CLK_VENC_JPGDEC, "venc0_jpgdec", 12),
+	GATE_VENC(CLK_VENC_JPGDEC_C1, "venc0_jpgdec_c1", 16),
+	GATE_VENC(CLK_VENC_GALS, "venc0_gals", 28),
+	GATE_VENC(CLK_VENC_GALS_SRAM, "venc0_gals_sram", 31),
+};
+
+static const struct mtk_gate venc1_clks[] = {
+	GATE_VENC(CLK_VENC_LARB, "venc1_larb", 0),
+	GATE_VENC(CLK_VENC_VENC, "venc1_venc", 4),
+	GATE_VENC(CLK_VENC_JPGENC, "venc1_jpgenc", 8),
+	GATE_VENC(CLK_VENC_JPGDEC, "venc1_jpgdec", 12),
+	GATE_VENC(CLK_VENC_JPGDEC_C1, "venc1_jpgdec_c1", 16),
+	GATE_VENC(CLK_VENC_GALS, "venc1_gals", 28),
+	GATE_VENC(CLK_VENC_GALS_SRAM, "venc1_gals_sram", 31),
+};
+
+static const struct mtk_clk_desc venc0_desc = {
+	.clks = venc0_clks,
+	.num_clks = ARRAY_SIZE(venc0_clks),
+	.need_runtime_pm = true,
+};
+
+static const struct mtk_clk_desc venc1_desc = {
+	.clks = venc1_clks,
+	.num_clks = ARRAY_SIZE(venc1_clks),
+	.need_runtime_pm = true,
+};
+
+static const struct of_device_id of_match_clk_mt6983_venc[] = {
+	{ .compatible = "mediatek,mt6983-vencsys", .data = &venc0_desc },
+	{ .compatible = "mediatek,mt6983-vencsys-c1", .data = &venc1_desc },
+	{ /* sentinel */ }
+};
+MODULE_DEVICE_TABLE(of, of_match_clk_mt6983_venc);
+
+static struct platform_driver clk_mt6983_venc_driver = {
+	.probe = mtk_clk_simple_probe,
+	.remove = mtk_clk_simple_remove,
+	.driver = {
+		.name = "clk-mt6983-venc",
+		.of_match_table = of_match_clk_mt6983_venc,
+	},
+};
+module_platform_driver(clk_mt6983_venc_driver);
+
+MODULE_DESCRIPTION("MediaTek MT6983 video encoder clocks");
+MODULE_LICENSE("GPL");

-- 
2.56.1

