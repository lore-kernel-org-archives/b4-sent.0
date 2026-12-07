From: Robert Ijtsma <robertijtsma@gmail.com>
Date: Mon, 07 Dec 2026 19:58:48 +0100
Subject: [PATCH 2/3] media: qcom: iris: add Iris 1 (VPU 1.0) hardware and
 SM8150/SC8180X support
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261207-qcom-iris-sc8180x-v1-2-cea59ec42c95@gmail.com>
References: <20261207-qcom-iris-sc8180x-v1-0-cea59ec42c95@gmail.com>
In-Reply-To: <20261207-qcom-iris-sc8180x-v1-0-cea59ec42c95@gmail.com>
To: Bryan O'Donoghue <bod@kernel.org>, 
 Vikash Garodia <vikash.garodia@oss.qualcomm.com>, 
 Dikshita Agarwal <dikshita.agarwal@oss.qualcomm.com>, 
 Abhinav Kumar <abhinav.kumar@linux.dev>, 
 Mauro Carvalho Chehab <mchehab@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Philipp Zabel <p.zabel@pengutronix.de>, 
 Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>
Cc: Dmitry Baryshkov <lumag@kernel.org>, linux-media@vger.kernel.org, 
 linux-arm-msm@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Robert Ijtsma <robertijtsma@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796669928; l=25085;
 i=robertijtsma@gmail.com; s=20261122; h=from:subject:message-id;
 bh=pByWHYDa/NJbe7xUD+9SADOP5L27z/EniB0apMLp2Hk=;
 b=SLVKRDdfZAyzPmSwBKw6zPMFCGC/zaxBRTh9ISWkqEDa3In/eWmDiU77C7VDri9UuSEu1Vxe5
 0PaRN1UTesdB0N54NBqZrfZDRCrCFuZzVBrxRP5fxuGYKGZSRKPQ0Je
X-Developer-Key: i=robertijtsma@gmail.com; a=ed25519;
 pk=qiDyKVqFicxFIR5sB5m+p9SWPKL2/+mMoiQnUx0C9P0=
X-Endpoint-Received: by B4 Relay for robertijtsma@gmail.com/20261122 with auth_id=1604
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add hardware and platform support for Qualcomm Iris 1 (VPU 1.0,
HW_VERSION 0x5010002f) found on SM8150 and SC8180X SoCs:

- Extend struct vpu_ops with optional boot_firmware, raise_interrupt,
  clear_interrupt, and prepare_pc callbacks so pre-VPU2 register layouts
  do not disturb VPU2/VPU3/VPU4 code paths.
- Implement iris_vpu1_ops for Iris 1's ARM9 controller subsystem
  (CPU_CS at 0xd2000, CPU_IC at 0xdf000 with H2A softint BIT(15) at
  +0x18, WRAPPER at 0xe0000 with A2HWD BIT(4), WRAPPER_CPU_STATUS WFI at
  +0x2014, WRAPPER_CPU_AXI_HALT at +0x2008/+0x200c, AHB bridge sync
  reset at +0x64, and ARP disable via CPU_CS_VCICMD at +0x20).
- Add iris_hfi_gen1_vpu1_data and sm8150_data (2 VPP pipes, H.264/HEVC/
  VP9, up to 8192x8192 / 138240 MBPF / 3888000 MBPS, firmware-queried
  internal buffer requirements) matched via "qcom,sm8150-iris" (which
  also covers "qcom,sc8180x-iris" via DT fallback).

Signed-off-by: Robert Ijtsma <robertijtsma@gmail.com>
---
 drivers/media/platform/qcom/iris/Makefile          |   2 +
 drivers/media/platform/qcom/iris/iris_hfi_gen1.c   |  27 ++
 .../platform/qcom/iris/iris_platform_common.h      |   2 +
 .../media/platform/qcom/iris/iris_platform_vpu1.c  | 117 ++++++++
 drivers/media/platform/qcom/iris/iris_probe.c      |   4 +
 drivers/media/platform/qcom/iris/iris_vpu1.c       | 328 +++++++++++++++++++++
 drivers/media/platform/qcom/iris/iris_vpu_buffer.c |   5 +
 drivers/media/platform/qcom/iris/iris_vpu_buffer.h |   1 +
 drivers/media/platform/qcom/iris/iris_vpu_common.c |  21 ++
 drivers/media/platform/qcom/iris/iris_vpu_common.h |   5 +
 10 files changed, 512 insertions(+)

diff --git a/drivers/media/platform/qcom/iris/Makefile b/drivers/media/platform/qcom/iris/Makefile
index bbd1f724963e..42813c6d02e7 100644
--- a/drivers/media/platform/qcom/iris/Makefile
+++ b/drivers/media/platform/qcom/iris/Makefile
@@ -12,6 +12,7 @@ qcom-iris-objs += iris_buffer.o \
              iris_hfi_gen2_packet.o \
              iris_hfi_gen2_response.o \
              iris_hfi_queue.o \
+             iris_platform_vpu1.o \
              iris_platform_vpu2.o \
              iris_platform_vpu3x.o \
              iris_platform_vpu_ar50lt.o \
@@ -24,6 +25,7 @@ qcom-iris-objs += iris_buffer.o \
              iris_vb2.o \
              iris_vdec.o \
              iris_venc.o \
+             iris_vpu1.o \
              iris_vpu2.o \
              iris_vpu3x.o \
              iris_vpu4x.o \
diff --git a/drivers/media/platform/qcom/iris/iris_hfi_gen1.c b/drivers/media/platform/qcom/iris/iris_hfi_gen1.c
index 1f87cef986ef..d00123bb8737 100644
--- a/drivers/media/platform/qcom/iris/iris_hfi_gen1.c
+++ b/drivers/media/platform/qcom/iris/iris_hfi_gen1.c
@@ -849,3 +849,30 @@ const struct iris_firmware_data iris_hfi_gen1_ar50lt_data = {
 	.enc_ip_int_buf_tbl = sm8250_enc_ip_int_buf_tbl,
 	.enc_ip_int_buf_tbl_size = ARRAY_SIZE(sm8250_enc_ip_int_buf_tbl),
 };
+
+const struct iris_firmware_data iris_hfi_gen1_vpu1_data = {
+	.init_hfi_ops = &iris_hfi_gen1_sys_ops_init,
+
+	.query_buffer_requirements = true,
+
+	.inst_fw_caps_dec = inst_fw_cap_sm8250_dec,
+	.inst_fw_caps_dec_size = ARRAY_SIZE(inst_fw_cap_sm8250_dec),
+	.inst_fw_caps_enc = inst_fw_cap_sm8250_enc,
+	.inst_fw_caps_enc_size = ARRAY_SIZE(inst_fw_cap_sm8250_enc),
+
+	.dec_input_config_params_default =
+		sm8250_vdec_input_config_param_default,
+	.dec_input_config_params_default_size =
+		ARRAY_SIZE(sm8250_vdec_input_config_param_default),
+	.enc_input_config_params = iris_hfi_gen1_ar50lt_venc_input_config_param,
+	.enc_input_config_params_size =
+		ARRAY_SIZE(iris_hfi_gen1_ar50lt_venc_input_config_param),
+
+	.dec_ip_int_buf_tbl = sm8250_dec_ip_int_buf_tbl,
+	.dec_ip_int_buf_tbl_size = ARRAY_SIZE(sm8250_dec_ip_int_buf_tbl),
+	.dec_op_int_buf_tbl = sm8250_dec_op_int_buf_tbl,
+	.dec_op_int_buf_tbl_size = ARRAY_SIZE(sm8250_dec_op_int_buf_tbl),
+
+	.enc_ip_int_buf_tbl = sm8250_enc_ip_int_buf_tbl,
+	.enc_ip_int_buf_tbl_size = ARRAY_SIZE(sm8250_enc_ip_int_buf_tbl),
+};
diff --git a/drivers/media/platform/qcom/iris/iris_platform_common.h b/drivers/media/platform/qcom/iris/iris_platform_common.h
index cddab9a9c375..1891b1b28d8f 100644
--- a/drivers/media/platform/qcom/iris/iris_platform_common.h
+++ b/drivers/media/platform/qcom/iris/iris_platform_common.h
@@ -55,6 +55,7 @@ enum pipe_type {
 };
 
 extern const struct iris_firmware_data iris_hfi_gen1_data;
+extern const struct iris_firmware_data iris_hfi_gen1_vpu1_data;
 extern const struct iris_firmware_data iris_hfi_gen1_ar50lt_data;
 extern const struct iris_firmware_data iris_hfi_gen2_data;
 extern const struct iris_firmware_data iris_hfi_milos_data;
@@ -66,6 +67,7 @@ extern const struct iris_platform_data milos_data;
 extern const struct iris_platform_data qcm2290_data;
 extern const struct iris_platform_data qcs8300_data;
 extern const struct iris_platform_data sc7280_data;
+extern const struct iris_platform_data sm8150_data;
 extern const struct iris_platform_data sm8250_data;
 extern const struct iris_platform_data sm8550_data;
 extern const struct iris_platform_data sm8650_data;
diff --git a/drivers/media/platform/qcom/iris/iris_platform_vpu1.c b/drivers/media/platform/qcom/iris/iris_platform_vpu1.c
new file mode 100644
index 000000000000..91e6422a2781
--- /dev/null
+++ b/drivers/media/platform/qcom/iris/iris_platform_vpu1.c
@@ -0,0 +1,117 @@
+// SPDX-License-Identifier: GPL-2.0-only
+/*
+ * Copyright (c) 2026 Robert Ijtsma <robertijtsma@gmail.com>
+ */
+
+#include "iris_core.h"
+#include "iris_ctrls.h"
+#include "iris_hfi_gen1.h"
+#include "iris_hfi_gen1_defines.h"
+#include "iris_instance.h"
+#include "iris_platform_common.h"
+#include "iris_resources.h"
+#include "iris_vpu_buffer.h"
+#include "iris_vpu_common.h"
+
+#define WRAPPER_INTR_STATUS_A2HWD_BMSK_VPU1	BIT(4)
+
+static const struct iris_firmware_desc iris_vpu10_p2_gen1_desc = {
+	.firmware_data = &iris_hfi_gen1_vpu1_data,
+	.get_vpu_buffer_size = iris_vpu1_buf_size,
+	.fwname = "qcom/venus-5.2/venus.mbn",
+};
+
+static const u32 iris_fmts_vpu1_dec[] = {
+	V4L2_PIX_FMT_H264,
+	V4L2_PIX_FMT_HEVC,
+	V4L2_PIX_FMT_VP9,
+};
+
+static const struct bw_info sm8150_bw_table_dec[] = {
+	{ ((4096 * 2160) / 256) * 60, 2403000 },
+	{ ((4096 * 2160) / 256) * 30, 1224000 },
+	{ ((1920 * 1080) / 256) * 60,  812000 },
+	{ ((1920 * 1080) / 256) * 30,  416000 },
+};
+
+static const struct icc_info iris_icc_info_vpu1[] = {
+	{ "cpu-cfg",   1000, 1000     },
+	{ "video-mem", 1000, 15000000 },
+};
+
+static const char * const iris_clk_reset_table_vpu1[] = {
+	"bus0",
+	"bus1",
+	"core",
+};
+
+static const char * const iris_pmdomain_table_vpu1[] = { "venus", "vcodec0" };
+
+static const char * const sm8150_opp_pd_table[] = { "mx", "mmcx" };
+
+static const struct platform_clk_data sm8150_clk_table[] = {
+	{ IRIS_AXI_CLK,  "iface"        },
+	{ IRIS_AXI1_CLK, "iface1"       },
+	{ IRIS_AHB_CLK,  "bus"          },
+	{ IRIS_CTRL_CLK, "core"         },
+	{ IRIS_HW_CLK,   "vcodec0_core" },
+};
+
+static const char * const sm8150_opp_clk_table[] = {
+	"vcodec0_core",
+	NULL,
+};
+
+static const struct tz_cp_config tz_cp_config_vpu1[] = {
+	{
+		.cp_start = 0,
+		.cp_size = 0x25800000,
+		.cp_nonpixel_start = 0x01000000,
+		.cp_nonpixel_size = 0x24800000,
+	},
+};
+
+static struct platform_inst_caps platform_inst_cap_vpu1 = {
+	.min_frame_width = 96,
+	.max_frame_width = 8192,
+	.min_frame_height = 96,
+	.max_frame_height = 8192,
+	.max_mbpf = 138240,
+	.mb_cycles_vsp = 25,
+	.mb_cycles_vpp = 200,
+	.max_frame_rate = MAXIMUM_FPS,
+	.max_operating_rate = MAXIMUM_FPS,
+};
+
+const struct iris_platform_data sm8150_data = {
+	.firmware_desc_gen1 = &iris_vpu10_p2_gen1_desc,
+	.vpu_ops = &iris_vpu1_ops,
+	.icc_tbl = iris_icc_info_vpu1,
+	.icc_tbl_size = ARRAY_SIZE(iris_icc_info_vpu1),
+	.clk_rst_tbl = iris_clk_reset_table_vpu1,
+	.clk_rst_tbl_size = ARRAY_SIZE(iris_clk_reset_table_vpu1),
+	.bw_tbl_dec = sm8150_bw_table_dec,
+	.bw_tbl_dec_size = ARRAY_SIZE(sm8150_bw_table_dec),
+	.pmdomain_tbl = iris_pmdomain_table_vpu1,
+	.pmdomain_tbl_size = ARRAY_SIZE(iris_pmdomain_table_vpu1),
+	.opp_pd_tbl = sm8150_opp_pd_table,
+	.opp_pd_tbl_size = ARRAY_SIZE(sm8150_opp_pd_table),
+	.clk_tbl = sm8150_clk_table,
+	.clk_tbl_size = ARRAY_SIZE(sm8150_clk_table),
+	.opp_clk_tbl = sm8150_opp_clk_table,
+	/* Upper bound of DMA address range */
+	.dma_mask = 0xe0000000 - 1,
+	.inst_iris_fmts = iris_fmts_vpu1_dec,
+	.inst_iris_fmts_size = ARRAY_SIZE(iris_fmts_vpu1_dec),
+	.inst_caps = &platform_inst_cap_vpu1,
+	.tz_cp_config_data = tz_cp_config_vpu1,
+	.tz_cp_config_data_size = ARRAY_SIZE(tz_cp_config_vpu1),
+	.num_vpp_pipe = 2,
+	.no_aon = true,
+	.no_rpmh = true,
+	.wd_intr_mask = WRAPPER_INTR_STATUS_A2HWD_BMSK_VPU1,
+	.icc_ib_multiplier = 1,
+	.max_session_count = 16,
+	.max_core_mbpf = NUM_MBS_8K,
+	.max_core_mbps = ((7680 * 4320) / 256) * 30,
+};
diff --git a/drivers/media/platform/qcom/iris/iris_probe.c b/drivers/media/platform/qcom/iris/iris_probe.c
index 41dec90f3e2b..9b7a6c1da36c 100644
--- a/drivers/media/platform/qcom/iris/iris_probe.c
+++ b/drivers/media/platform/qcom/iris/iris_probe.c
@@ -434,6 +434,10 @@ static const struct of_device_id iris_dt_match[] = {
 		.compatible = "qcom,sc7280-venus",
 		.data = &sc7280_data,
 	},
+	{
+		.compatible = "qcom,sm8150-iris",
+		.data = &sm8150_data,
+	},
 	{
 		.compatible = "qcom,sm8250-venus",
 		.data = &sm8250_data,
diff --git a/drivers/media/platform/qcom/iris/iris_vpu1.c b/drivers/media/platform/qcom/iris/iris_vpu1.c
new file mode 100644
index 000000000000..f13cc708f924
--- /dev/null
+++ b/drivers/media/platform/qcom/iris/iris_vpu1.c
@@ -0,0 +1,328 @@
+// SPDX-License-Identifier: GPL-2.0-only
+/*
+ * Copyright (c) 2026 Robert Ijtsma <robertijtsma@gmail.com>
+ */
+
+#include <linux/bits.h>
+#include <linux/delay.h>
+#include <linux/iopoll.h>
+#include <linux/reset.h>
+#include <linux/sizes.h>
+
+#include "iris_core.h"
+#include "iris_instance.h"
+#include "iris_vpu_common.h"
+#include "iris_vpu_register_defines.h"
+
+#define CPU_BASE_OFFS_VPU1				0x000c0000
+#define CPU_CS_BASE_OFFS_VPU1				(CPU_BASE_OFFS_VPU1 + 0x12000)
+#define CPU_IC_BASE_OFFS_VPU1				(CPU_BASE_OFFS_VPU1 + 0x1f000)
+#define WRAPPER_BASE_OFFS_VPU1				0x000e0000
+
+#define CPU_CS_A2HSOFTINTCLR_VPU1			(CPU_CS_BASE_OFFS_VPU1 + 0x1c)
+#define CPU_CS_VCICMD_VPU1				(CPU_CS_BASE_OFFS_VPU1 + 0x20)
+#define CPU_CS_VCICMD_ARP_OFF				BIT(0)
+
+#define CTRL_INIT_VPU1					(CPU_CS_BASE_OFFS_VPU1 + 0x48)
+#define CTRL_STATUS_VPU1				(CPU_CS_BASE_OFFS_VPU1 + 0x4c)
+#define CTRL_INIT_IDLE_MSG_BMSK				BIT(30)
+#define CTRL_ERROR_STATUS__M				0xfe
+#define CTRL_STATUS_PC_READY				BIT(8)
+
+#define QTBL_INFO_VPU1					(CPU_CS_BASE_OFFS_VPU1 + 0x50)
+#define QTBL_ENABLE					BIT(0)
+#define QTBL_ADDR_VPU1					(CPU_CS_BASE_OFFS_VPU1 + 0x54)
+#define SFR_ADDR_VPU1					(CPU_CS_BASE_OFFS_VPU1 + 0x5c)
+#define MMAP_ADDR_VPU1					(CPU_CS_BASE_OFFS_VPU1 + 0x60)
+#define UC_REGION_ADDR_VPU1				(CPU_CS_BASE_OFFS_VPU1 + 0x64)
+#define UC_REGION_SIZE_VPU1				(CPU_CS_BASE_OFFS_VPU1 + 0x68)
+
+#define CPU_IC_SOFTINT_VPU1				(CPU_IC_BASE_OFFS_VPU1 + 0x18)
+#define CPU_IC_SOFTINT_H2A_BMSK_VPU1			BIT(15)
+
+#define WRAPPER_INTR_STATUS_VPU1			(WRAPPER_BASE_OFFS_VPU1 + 0x0c)
+#define WRAPPER_INTR_MASK_VPU1				(WRAPPER_BASE_OFFS_VPU1 + 0x10)
+#define WRAPPER_INTR_MASK_A2HWD_BMSK_VPU1		BIT(4)
+
+#define WRAPPER_VDEC_VENC_AHB_BRIDGE_SYNC_RESET_VPU1	(WRAPPER_BASE_OFFS_VPU1 + 0x64)
+
+#define WRAPPER_CPU_CLOCK_CONFIG_VPU1			(WRAPPER_BASE_OFFS_VPU1 + 0x2000)
+#define WRAPPER_CPU_AXI_HALT_VPU1			(WRAPPER_BASE_OFFS_VPU1 + 0x2008)
+#define WRAPPER_CPU_AXI_HALT_HALT			BIT(16)
+#define WRAPPER_CPU_AXI_HALT_STATUS_VPU1		(WRAPPER_BASE_OFFS_VPU1 + 0x200c)
+#define WRAPPER_CPU_AXI_HALT_STATUS_IDLE		BIT(24)
+#define WRAPPER_CPU_CGC_DIS_VPU1			(WRAPPER_BASE_OFFS_VPU1 + 0x2010)
+#define WRAPPER_CPU_STATUS_VPU1				(WRAPPER_BASE_OFFS_VPU1 + 0x2014)
+#define WRAPPER_CPU_STATUS_WFI				BIT(0)
+
+static void iris_vpu1_set_preset_registers(struct iris_core *core)
+{
+	u32 val;
+
+	val = readl(core->reg_base + WRAPPER_CPU_AXI_HALT_VPU1);
+	val &= ~WRAPPER_CPU_AXI_HALT_HALT;
+	writel(val, core->reg_base + WRAPPER_CPU_AXI_HALT_VPU1);
+
+	writel(0x0, core->reg_base + WRAPPER_CPU_CGC_DIS_VPU1);
+	writel(0x0, core->reg_base + WRAPPER_CPU_CLOCK_CONFIG_VPU1);
+}
+
+static void iris_vpu1_interrupt_init(struct iris_core *core)
+{
+	u32 mask_val;
+
+	mask_val = readl(core->reg_base + WRAPPER_INTR_MASK_VPU1);
+	mask_val &= ~(WRAPPER_INTR_MASK_A2HWD_BMSK_VPU1 |
+		      WRAPPER_INTR_MASK_A2HCPU_BMSK);
+	writel(mask_val, core->reg_base + WRAPPER_INTR_MASK_VPU1);
+}
+
+static void iris_vpu1_setup_ucregion_memory_map(struct iris_core *core)
+{
+	u32 queue_size, value;
+
+	/* Iris hardware requires 4K queue alignment */
+	queue_size = ALIGN(sizeof(struct iris_hfi_queue_table_header) +
+			   (IFACEQ_QUEUE_SIZE * IFACEQ_NUMQ), SZ_4K);
+
+	value = (u32)core->iface_q_table_daddr;
+	writel(value, core->reg_base + UC_REGION_ADDR_VPU1);
+
+	/* Iris hardware requires 1M UC region alignment */
+	value = ALIGN(SFR_SIZE + queue_size, SZ_1M);
+	writel(value, core->reg_base + UC_REGION_SIZE_VPU1);
+
+	value = (u32)core->iface_q_table_daddr;
+	writel(value, core->reg_base + QTBL_ADDR_VPU1);
+
+	writel(QTBL_ENABLE, core->reg_base + QTBL_INFO_VPU1);
+	writel(0x0, core->reg_base + MMAP_ADDR_VPU1);
+
+	if (core->sfr_daddr) {
+		value = (u32)core->sfr_daddr + core->iris_firmware_data->core_arch;
+		writel(value, core->reg_base + SFR_ADDR_VPU1);
+	}
+}
+
+static int iris_vpu1_boot_firmware(struct iris_core *core)
+{
+	u32 ctrl_status = 0, count = 0, max_tries = 1000;
+
+	iris_vpu1_setup_ucregion_memory_map(core);
+
+	writel(BIT(0), core->reg_base + CTRL_INIT_VPU1);
+
+	while (!ctrl_status && count < max_tries) {
+		ctrl_status = readl(core->reg_base + CTRL_STATUS_VPU1);
+		if ((ctrl_status & CTRL_ERROR_STATUS__M) == 0x4) {
+			dev_err(core->dev, "invalid setting for uc_region\n");
+			return -EINVAL;
+		}
+
+		usleep_range(50, 100);
+		count++;
+	}
+
+	if (count >= max_tries) {
+		dev_err(core->dev, "error booting up iris firmware\n");
+		return -ETIME;
+	}
+
+	return 0;
+}
+
+static void iris_vpu1_raise_interrupt(struct iris_core *core)
+{
+	writel(CPU_IC_SOFTINT_H2A_BMSK_VPU1, core->reg_base + CPU_IC_SOFTINT_VPU1);
+}
+
+static void iris_vpu1_clear_interrupt(struct iris_core *core)
+{
+	u32 wd_intr_mask = core->iris_platform_data->wd_intr_mask;
+	u32 intr_status, mask;
+
+	intr_status = readl(core->reg_base + WRAPPER_INTR_STATUS_VPU1);
+	mask = WRAPPER_INTR_STATUS_A2H_BMSK | wd_intr_mask |
+	       CTRL_INIT_IDLE_MSG_BMSK;
+
+	if (intr_status & mask)
+		core->intr_status |= intr_status;
+
+	writel(CLEAR_XTENSA2HOST_INTR, core->reg_base + CPU_CS_A2HSOFTINTCLR_VPU1);
+}
+
+static int iris_vpu1_prepare_pc(struct iris_core *core)
+{
+	u32 wfi_status, idle_status, pc_ready;
+	u32 ctrl_status, val = 0;
+	int ret;
+
+	ctrl_status = readl(core->reg_base + CTRL_STATUS_VPU1);
+	pc_ready = ctrl_status & CTRL_STATUS_PC_READY;
+	idle_status = ctrl_status & CTRL_INIT_IDLE_MSG_BMSK;
+	if (pc_ready)
+		return 0;
+
+	wfi_status = readl(core->reg_base + WRAPPER_CPU_STATUS_VPU1);
+	wfi_status &= WRAPPER_CPU_STATUS_WFI;
+	if (!wfi_status || !idle_status)
+		goto skip_power_off;
+
+	ret = core->hfi_sys_ops->sys_pc_prep(core);
+	if (ret)
+		goto skip_power_off;
+
+	ret = readl_poll_timeout(core->reg_base + CTRL_STATUS_VPU1, val,
+				 val & CTRL_STATUS_PC_READY, 250, 2500);
+	if (ret)
+		goto skip_power_off;
+
+	ret = readl_poll_timeout(core->reg_base + WRAPPER_CPU_STATUS_VPU1,
+				 val, val & WRAPPER_CPU_STATUS_WFI, 250, 2500);
+	if (ret)
+		goto skip_power_off;
+
+	return 0;
+
+skip_power_off:
+	ctrl_status = readl(core->reg_base + CTRL_STATUS_VPU1);
+	wfi_status = readl(core->reg_base + WRAPPER_CPU_STATUS_VPU1);
+	wfi_status &= WRAPPER_CPU_STATUS_WFI;
+	dev_err(core->dev, "skip power collapse, wfi=%#x, idle=%#x, pcr=%#x, ctrl=%#x\n",
+		wfi_status, idle_status, pc_ready, ctrl_status);
+
+	return -EAGAIN;
+}
+
+static int iris_vpu1_set_hwmode(struct iris_core *core)
+{
+	writel(CORE_BRIDGE_SW_RESET | CORE_BRIDGE_HW_RESET_DISABLE,
+	       core->reg_base + WRAPPER_VDEC_VENC_AHB_BRIDGE_SYNC_RESET_VPU1);
+	writel(CORE_BRIDGE_HW_RESET_DISABLE,
+	       core->reg_base + WRAPPER_VDEC_VENC_AHB_BRIDGE_SYNC_RESET_VPU1);
+	writel(0x0,
+	       core->reg_base + WRAPPER_VDEC_VENC_AHB_BRIDGE_SYNC_RESET_VPU1);
+
+	return dev_pm_genpd_set_hwmode(core->pmdomain_tbl->pd_devs[IRIS_HW_POWER_DOMAIN], true);
+}
+
+static void iris_vpu1_disable_arp(struct iris_core *core)
+{
+	writel(CPU_CS_VCICMD_ARP_OFF, core->reg_base + CPU_CS_VCICMD_VPU1);
+}
+
+static int iris_vpu1_power_on_controller(struct iris_core *core)
+{
+	u32 rst_tbl_size = core->iris_platform_data->clk_rst_tbl_size;
+	int ret;
+
+	ret = iris_enable_power_domains(core, core->pmdomain_tbl->pd_devs[IRIS_CTRL_POWER_DOMAIN]);
+	if (ret)
+		return ret;
+
+	ret = reset_control_bulk_assert(rst_tbl_size, core->resets);
+	if (ret)
+		goto err_disable_power;
+
+	usleep_range(150, 200);
+
+	ret = reset_control_bulk_deassert(rst_tbl_size, core->resets);
+	if (ret)
+		goto err_disable_power;
+
+	ret = iris_prepare_enable_clock(core, IRIS_AXI1_CLK);
+	if (ret)
+		goto err_disable_power;
+
+	ret = iris_prepare_enable_clock(core, IRIS_CTRL_CLK);
+	if (ret)
+		goto err_disable_axi1_clock;
+
+	ret = iris_prepare_enable_clock(core, IRIS_AHB_CLK);
+	if (ret)
+		goto err_disable_ctrl_clock;
+
+	return 0;
+
+err_disable_ctrl_clock:
+	iris_disable_unprepare_clock(core, IRIS_CTRL_CLK);
+err_disable_axi1_clock:
+	iris_disable_unprepare_clock(core, IRIS_AXI1_CLK);
+err_disable_power:
+	iris_disable_power_domains(core, core->pmdomain_tbl->pd_devs[IRIS_CTRL_POWER_DOMAIN]);
+
+	return ret;
+}
+
+static int iris_vpu1_power_off_controller(struct iris_core *core)
+{
+	u32 val = 0;
+	int ret;
+
+	val = readl(core->reg_base + WRAPPER_CPU_AXI_HALT_VPU1);
+	val |= WRAPPER_CPU_AXI_HALT_HALT;
+	writel(val, core->reg_base + WRAPPER_CPU_AXI_HALT_VPU1);
+
+	ret = readl_poll_timeout(core->reg_base + WRAPPER_CPU_AXI_HALT_STATUS_VPU1,
+				 val, val & WRAPPER_CPU_AXI_HALT_STATUS_IDLE,
+				 200, 2000);
+	if (ret)
+		dev_err(core->dev, "AXI bus port halt timeout\n");
+
+	iris_disable_unprepare_clock(core, IRIS_AHB_CLK);
+	iris_disable_unprepare_clock(core, IRIS_CTRL_CLK);
+	iris_disable_unprepare_clock(core, IRIS_AXI1_CLK);
+	iris_disable_power_domains(core, core->pmdomain_tbl->pd_devs[IRIS_CTRL_POWER_DOMAIN]);
+
+	return 0;
+}
+
+static int iris_vpu1_power_on_hw(struct iris_core *core)
+{
+	int ret;
+
+	ret = iris_enable_power_domains(core, core->pmdomain_tbl->pd_devs[IRIS_HW_POWER_DOMAIN]);
+	if (ret)
+		return ret;
+
+	ret = iris_prepare_enable_clock(core, IRIS_AXI_CLK);
+	if (ret)
+		goto err_disable_power;
+
+	ret = iris_prepare_enable_clock(core, IRIS_HW_CLK);
+	if (ret)
+		goto err_disable_axi_clock;
+
+	return 0;
+
+err_disable_axi_clock:
+	iris_disable_unprepare_clock(core, IRIS_AXI_CLK);
+err_disable_power:
+	iris_disable_power_domains(core, core->pmdomain_tbl->pd_devs[IRIS_HW_POWER_DOMAIN]);
+
+	return ret;
+}
+
+static void iris_vpu1_power_off_hw(struct iris_core *core)
+{
+	dev_pm_genpd_set_hwmode(core->pmdomain_tbl->pd_devs[IRIS_HW_POWER_DOMAIN], false);
+	iris_disable_unprepare_clock(core, IRIS_HW_CLK);
+	iris_disable_unprepare_clock(core, IRIS_AXI_CLK);
+	iris_disable_power_domains(core, core->pmdomain_tbl->pd_devs[IRIS_HW_POWER_DOMAIN]);
+}
+
+const struct vpu_ops iris_vpu1_ops = {
+	.power_off_hw = iris_vpu1_power_off_hw,
+	.power_on_hw = iris_vpu1_power_on_hw,
+	.power_off_controller = iris_vpu1_power_off_controller,
+	.power_on_controller = iris_vpu1_power_on_controller,
+	.calc_freq = iris_vpu2_calculate_frequency,
+	.set_hwmode = iris_vpu1_set_hwmode,
+	.set_preset_registers = iris_vpu1_set_preset_registers,
+	.interrupt_init = iris_vpu1_interrupt_init,
+	.disable_arp = iris_vpu1_disable_arp,
+	.boot_firmware = iris_vpu1_boot_firmware,
+	.raise_interrupt = iris_vpu1_raise_interrupt,
+	.clear_interrupt = iris_vpu1_clear_interrupt,
+	.prepare_pc = iris_vpu1_prepare_pc,
+};
diff --git a/drivers/media/platform/qcom/iris/iris_vpu_buffer.c b/drivers/media/platform/qcom/iris/iris_vpu_buffer.c
index 574df1b8e62c..370890020120 100644
--- a/drivers/media/platform/qcom/iris/iris_vpu_buffer.c
+++ b/drivers/media/platform/qcom/iris/iris_vpu_buffer.c
@@ -2513,6 +2513,11 @@ u32 iris_vpu4x_buf_size(struct iris_inst *inst, enum iris_buffer_type buffer_typ
 	return size;
 }
 
+u32 iris_vpu1_buf_size(struct iris_inst *inst, enum iris_buffer_type buffer_type)
+{
+	return inst->buffers[buffer_type].size;
+}
+
 u32 iris_vpu_ar50lt_gen1_buf_size(struct iris_inst *inst, enum iris_buffer_type buffer_type)
 {
 	return inst->buffers[buffer_type].size;
diff --git a/drivers/media/platform/qcom/iris/iris_vpu_buffer.h b/drivers/media/platform/qcom/iris/iris_vpu_buffer.h
index 2085e316a6bd..e4aa40d1a9bb 100644
--- a/drivers/media/platform/qcom/iris/iris_vpu_buffer.h
+++ b/drivers/media/platform/qcom/iris/iris_vpu_buffer.h
@@ -321,6 +321,7 @@ static inline u32 size_av1d_qp(u32 frame_width, u32 frame_height)
 	return size_h264d_qp(frame_width, frame_height);
 }
 
+u32 iris_vpu1_buf_size(struct iris_inst *inst, enum iris_buffer_type buffer_type);
 u32 iris_vpu_buf_size(struct iris_inst *inst, enum iris_buffer_type buffer_type);
 u32 iris_vpu33_buf_size(struct iris_inst *inst, enum iris_buffer_type buffer_type);
 u32 iris_vpu4x_buf_size(struct iris_inst *inst, enum iris_buffer_type buffer_type);
diff --git a/drivers/media/platform/qcom/iris/iris_vpu_common.c b/drivers/media/platform/qcom/iris/iris_vpu_common.c
index f277120e80ab..f151c6dc04ab 100644
--- a/drivers/media/platform/qcom/iris/iris_vpu_common.c
+++ b/drivers/media/platform/qcom/iris/iris_vpu_common.c
@@ -73,8 +73,12 @@ static void iris_vpu_setup_ucregion_memory_map(struct iris_core *core)
 
 int iris_vpu_boot_firmware(struct iris_core *core)
 {
+	const struct vpu_ops *vpu_ops = core->iris_platform_data->vpu_ops;
 	u32 ctrl_init = BIT(0), ctrl_status = 0, count = 0, max_tries = 1000;
 
+	if (vpu_ops->boot_firmware)
+		return vpu_ops->boot_firmware(core);
+
 	iris_vpu_setup_ucregion_memory_map(core);
 
 	writel(ctrl_init, core->reg_base + CTRL_INIT);
@@ -105,14 +109,27 @@ int iris_vpu_boot_firmware(struct iris_core *core)
 
 void iris_vpu_raise_interrupt(struct iris_core *core)
 {
+	const struct vpu_ops *vpu_ops = core->iris_platform_data->vpu_ops;
+
+	if (vpu_ops->raise_interrupt) {
+		vpu_ops->raise_interrupt(core);
+		return;
+	}
+
 	writel(1 << CPU_IC_SOFTINT_H2A_SHFT, core->reg_base + CPU_IC_SOFTINT);
 }
 
 void iris_vpu_clear_interrupt(struct iris_core *core)
 {
+	const struct vpu_ops *vpu_ops = core->iris_platform_data->vpu_ops;
 	u32 wd_intr_mask = core->iris_platform_data->wd_intr_mask;
 	u32 intr_status, mask;
 
+	if (vpu_ops->clear_interrupt) {
+		vpu_ops->clear_interrupt(core);
+		return;
+	}
+
 	intr_status = readl(core->reg_base + WRAPPER_INTR_STATUS);
 	mask = (WRAPPER_INTR_STATUS_A2H_BMSK | wd_intr_mask |
 		CTRL_INIT_IDLE_MSG_BMSK);
@@ -137,10 +154,14 @@ int iris_vpu_watchdog(struct iris_core *core, u32 intr_status)
 
 int iris_vpu_prepare_pc(struct iris_core *core)
 {
+	const struct vpu_ops *vpu_ops = core->iris_platform_data->vpu_ops;
 	u32 wfi_status, idle_status, pc_ready;
 	u32 ctrl_status, val = 0;
 	int ret;
 
+	if (vpu_ops->prepare_pc)
+		return vpu_ops->prepare_pc(core);
+
 	ctrl_status = readl(core->reg_base + CTRL_STATUS);
 	pc_ready = ctrl_status & CTRL_STATUS_PC_READY;
 	idle_status = ctrl_status & BIT(30);
diff --git a/drivers/media/platform/qcom/iris/iris_vpu_common.h b/drivers/media/platform/qcom/iris/iris_vpu_common.h
index a62b6184bde7..49dae453fa73 100644
--- a/drivers/media/platform/qcom/iris/iris_vpu_common.h
+++ b/drivers/media/platform/qcom/iris/iris_vpu_common.h
@@ -8,6 +8,7 @@
 
 struct iris_core;
 
+extern const struct vpu_ops iris_vpu1_ops;
 extern const struct vpu_ops iris_vpu2_ops;
 extern const struct vpu_ops iris_vpu3_ops;
 extern const struct vpu_ops iris_vpu33_ops;
@@ -26,6 +27,10 @@ struct vpu_ops {
 	void (*set_preset_registers)(struct iris_core *core);
 	void (*interrupt_init)(struct iris_core *core);
 	void (*disable_arp)(struct iris_core *core);
+	int (*boot_firmware)(struct iris_core *core);
+	void (*raise_interrupt)(struct iris_core *core);
+	void (*clear_interrupt)(struct iris_core *core);
+	int (*prepare_pc)(struct iris_core *core);
 };
 
 int iris_vpu_boot_firmware(struct iris_core *core);

-- 
2.56.1

