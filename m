From: Ao Xu <ao.xu@amlogic.com>
Date: Fri, 18 Dec 2026 13:48:03 +0000
Subject: [PATCH 12/20] drm/meson: add OSD scaler block
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261218-meson-vpu-pipeline-v1-12-f693ed1dc1d9@amlogic.com>
References: <20261218-meson-vpu-pipeline-v1-0-f693ed1dc1d9@amlogic.com>
In-Reply-To: <20261218-meson-vpu-pipeline-v1-0-f693ed1dc1d9@amlogic.com>
To: Neil Armstrong <neil.armstrong@linaro.org>, 
 Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Kevin Hilman <khilman@baylibre.com>, 
 Jerome Brunet <jbrunet@baylibre.com>, 
 Martin Blumenstingl <martin.blumenstingl@googlemail.com>
Cc: dri-devel@lists.freedesktop.org, linux-amlogic@lists.infradead.org, 
 devicetree@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-kernel@vger.kernel.org, Ao Xu <ao.xu@amlogic.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797601674; l=9361;
 i=ao.xu@amlogic.com; s=20261218; h=from:subject:message-id;
 bh=CBD3S179u/Lnctlq01j16SdYc3uoKys3V2ReMOxu76k=;
 b=fVs6CN/QW9aVjDkQcVXs0Qb4lOjvjcglVkxSKGK6J3AGgEYncvKiRKQ3NXFwhBiMCYlybeSOh
 3HCcNdNAax7CNd2N8xLMbR9+mWy26Y7j1Wvi2azc9m3GRLrib0kQapF
X-Developer-Key: i=ao.xu@amlogic.com; a=ed25519;
 pk=duGfCOpxaKU6Z7ie8DKxuMHm87VSiFTXpNSxnh6xZbQ=
X-Endpoint-Received: by B4 Relay for ao.xu@amlogic.com/20261218 with auth_id=1920
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Introduce the OSD scaler hardware block.

Move OSD scaling filter configuration, initialization and hardware setup
into a dedicated block implementation.

Keep scaling configuration independent from the OSD memory interface and
blending blocks.

Signed-off-by: Ao Xu <ao.xu@amlogic.com>
---
 drivers/gpu/drm/meson/blocks/meson_osd_scaler.c | 254 ++++++++++++++++++++++++
 1 file changed, 254 insertions(+)

diff --git a/drivers/gpu/drm/meson/blocks/meson_osd_scaler.c b/drivers/gpu/drm/meson/blocks/meson_osd_scaler.c
new file mode 100644
index 000000000000..921e09a688c8
--- /dev/null
+++ b/drivers/gpu/drm/meson/blocks/meson_osd_scaler.c
@@ -0,0 +1,254 @@
+// SPDX-License-Identifier: GPL-2.0-or-later
+#include <linux/array_size.h>
+#include <linux/soc/amlogic/meson-canvas.h>
+
+#include <drm/drm_framebuffer.h>
+#include <drm/drm_fb_dma_helper.h>
+#include <drm/drm_gem_atomic_helper.h>
+#include <drm/drm_gem_dma_helper.h>
+#include <drm/drm_print.h>
+
+#include "meson_block_common.h"
+
+static const uint32_t vpp_filter_coefs_4point_bspline[] = {
+	0x15561500, 0x14561600, 0x13561700, 0x12561800,
+	0x11551a00, 0x11541b00, 0x10541c00, 0x0f541d00,
+	0x0f531e00, 0x0e531f00, 0x0d522100, 0x0c522200,
+	0x0b522300, 0x0b512400, 0x0a502600, 0x0a4f2700,
+	0x094e2900, 0x084e2a00, 0x084d2b00, 0x074c2c01,
+	0x074b2d01, 0x064a2f01, 0x06493001, 0x05483201,
+	0x05473301, 0x05463401, 0x04453601, 0x04433702,
+	0x04423802, 0x03413a02, 0x03403b02, 0x033f3c02,
+	0x033d3d03
+};
+
+static const uint32_t vpp_filter_coefs_bicubic[] = {
+	0x00800000, 0x007f0100, 0xff7f0200, 0xfe7f0300,
+	0xfd7e0500, 0xfc7e0600, 0xfb7d0800, 0xfb7c0900,
+	0xfa7b0b00, 0xfa7a0dff, 0xf9790fff, 0xf97711ff,
+	0xf87613ff, 0xf87416fe, 0xf87218fe, 0xf8701afe,
+	0xf76f1dfd, 0xf76d1ffd, 0xf76b21fd, 0xf76824fd,
+	0xf76627fc, 0xf76429fc, 0xf7612cfc, 0xf75f2ffb,
+	0xf75d31fb, 0xf75a34fb, 0xf75837fa, 0xf7553afa,
+	0xf8523cfa, 0xf8503ff9, 0xf84d42f9, 0xf84a45f9,
+	0xf84848f8
+};
+
+static void meson_scaling_filter_coefs(struct meson_rdma_channel *rdma_channel,
+				       const unsigned int *coefs,
+				       bool is_horizontal)
+{
+	int i;
+
+	meson_rdma_write_register(rdma_channel,
+				  VPP_OSD_SCALE_COEF_IDX,
+				  is_horizontal ? VPP_SCALE_HORIZONTAL_COEF : 0);
+
+	for (i = 0; i < 33; i++)
+		meson_rdma_append_register(rdma_channel, VPP_OSD_SCALE_COEF,
+					   coefs[i]);
+}
+
+static void meson_vpp_write_vd_scaling_filter_coefs(struct meson_rdma_channel *rdma_channel,
+						    const unsigned int *coefs,
+						    bool is_horizontal)
+{
+	int i;
+
+	meson_rdma_write_register(rdma_channel, VPP_SCALE_COEF_IDX,
+				  is_horizontal ? VPP_SCALE_HORIZONTAL_COEF : 0);
+
+	for (i = 0; i < 33; i++)
+		meson_rdma_append_register(rdma_channel, VPP_SCALE_COEF,
+					   coefs[i]);
+}
+
+static int meson_osd_scaler_init(struct meson_vpu_block *block,
+				  struct meson_vpu_pipeline *pipe)
+{
+	struct meson_rdma_channel *rdma_channel = pipe->rdma_handle;
+	/* Set horizontal/vertical bank length and enable video scale out */
+	meson_rdma_write_register(rdma_channel, VPP_SC_MISC,
+				  VPP_VSC_BANK_LENGTH(4) |
+				  VPP_HSC_BANK_LENGTH(4) |
+				  VPP_SC_VD_EN_ENABLE);
+
+	/* Enable minus black level for vadj1 */
+	meson_rdma_write_register(rdma_channel, VPP_VADJ_CTRL,
+				  VPP_MINUS_BLACK_LVL_VADJ1_ENABLE);
+
+	/* Write in the proper filter coefficients. */
+	meson_scaling_filter_coefs(rdma_channel,
+				   vpp_filter_coefs_4point_bspline, false);
+	meson_scaling_filter_coefs(rdma_channel,
+				   vpp_filter_coefs_4point_bspline, true);
+
+	/* Write the VD proper filter coefficients. */
+	meson_vpp_write_vd_scaling_filter_coefs(rdma_channel,
+						vpp_filter_coefs_bicubic,
+						false);
+	meson_vpp_write_vd_scaling_filter_coefs(rdma_channel,
+						vpp_filter_coefs_bicubic,
+						true);
+	return 0;
+}
+
+static void meson_osd_scaler_enable(struct meson_vpu_block *block,
+				    struct meson_vpu_pipeline_state *pipe_st)
+{
+	/* setup_block writes the scaler control registers and enable bits. */
+}
+
+static void meson_osd_scaler_disable(struct meson_vpu_block *block,
+				     struct meson_vpu_pipeline_state *pipe_st)
+{
+	struct meson_rdma_channel *rdma_channel = pipe_st->pipeline->rdma_handle;
+	/* Disable Scalers */
+	meson_rdma_write_register(rdma_channel, VPP_OSD_SC_CTRL0, 0);
+	meson_rdma_write_register(rdma_channel, VPP_OSD_VSC_CTRL0, 0);
+	meson_rdma_write_register(rdma_channel, VPP_OSD_HSC_CTRL0, 0);
+}
+
+static void meson_osd_scaler_setup(struct meson_vpu_block *block,
+				   struct meson_vpu_pipeline_state *pipe_st)
+{
+	u32 osd_sc_ctrl0;
+	u32 osd_sc_i_wh_m1;
+	u32 osd_sc_o_h_start_end, osd_sc_o_v_start_end;
+	u32 osd_sc_v_ini_phase, osd_sc_h_ini_phase;
+	u32 osd_sc_v_phase_step, osd_sc_h_phase_step;
+	u32 osd_sc_h_ctrl0, osd_sc_v_ctrl0;
+	struct meson_rdma_channel *rdma_channel;
+	u32 dst_y, dst_h;
+	u32 vsc_bot_rcv_num, vsc_bot_rpt_p0_num;
+	u32 hf_bank_len, vf_bank_len;
+	u32 hsc_ini_rcv_num, vsc_ini_rcv_num;
+	u32 hsc_ini_rpt_p0_num, vsc_ini_rpt_p0_num;
+	u32 hf_phase_step, vf_phase_step;
+	u32 bot_ini_phase;
+	struct drm_rect dest;
+	struct meson_vpu_plane_info *plane_info;
+
+	plane_info = &pipe_st->plane_info[0];
+	rdma_channel = pipe_st->pipeline->rdma_handle;
+
+	/* Default scaler parameters */
+	vsc_bot_rcv_num = 0;
+	vsc_bot_rpt_p0_num = 0;
+	hf_bank_len = 4;
+	vf_bank_len = 4;
+
+	if (plane_info->interlace) {
+		dst_y = plane_info->dst_y >> 1;
+		dst_h = plane_info->dst_h >> 1;
+		vsc_bot_rcv_num = 6;
+		vsc_bot_rpt_p0_num = 2;
+	} else {
+		dst_y = plane_info->dst_y;
+		dst_h = plane_info->dst_h;
+	}
+
+	hsc_ini_rcv_num = hf_bank_len;
+	vsc_ini_rcv_num = vf_bank_len;
+	hsc_ini_rpt_p0_num = (hf_bank_len / 2) - 1;
+	vsc_ini_rpt_p0_num = (vf_bank_len / 2) - 1;
+
+	hf_phase_step = ((plane_info->src_w << 18) / plane_info->dst_w) << 6;
+	vf_phase_step = (plane_info->src_h << 20) / plane_info->dst_h;
+
+	if (plane_info->interlace)
+		bot_ini_phase = ((vf_phase_step / 2) >> 4);
+	else
+		bot_ini_phase = 0;
+
+	vf_phase_step = (vf_phase_step << 4);
+
+	dest.x1 = plane_info->dst_x;
+	dest.y1 = dst_y;
+	dest.x2 = plane_info->dst_x + plane_info->dst_w;
+	dest.y2 = dst_y + dst_h;
+
+	/* In interlaced mode, scaler is always active */
+	if (plane_info->src_h != plane_info->dst_h ||
+		plane_info->src_w != plane_info->dst_w) {
+		osd_sc_i_wh_m1 = SCI_WH_M1_W(plane_info->src_w - 1) |
+						SCI_WH_M1_H(plane_info->src_h - 1);
+		osd_sc_o_h_start_end = SCO_HV_START(dest.x1) |
+						SCO_HV_END(dest.x2 - 1);
+		osd_sc_o_v_start_end = SCO_HV_START(dest.y1) |
+						SCO_HV_END(dest.y2 - 1);
+		/* Enable OSD Scaler */
+		osd_sc_ctrl0 = SC_CTRL0_PATH_EN | SC_CTRL0_SEL_OSD1;
+	} else {
+		osd_sc_i_wh_m1 = 0;
+		osd_sc_o_h_start_end = 0;
+		osd_sc_o_v_start_end = 0;
+		osd_sc_ctrl0 = 0;
+	}
+
+	/* In interlaced mode, vertical scaler is always active */
+	if (plane_info->src_h != plane_info->dst_h) {
+		osd_sc_v_ctrl0 =
+					VSC_BANK_LEN(vf_bank_len) |
+					VSC_TOP_INI_RCV_NUM(vsc_ini_rcv_num) |
+					VSC_TOP_RPT_L0_NUM(vsc_ini_rpt_p0_num) |
+					VSC_VERTICAL_SCALER_EN;
+
+		if (plane_info->interlace)
+			osd_sc_v_ctrl0 |=
+					VSC_BOT_INI_RCV_NUM(vsc_bot_rcv_num) |
+					VSC_BOT_RPT_L0_NUM(vsc_bot_rpt_p0_num) |
+					VSC_PROG_INTERLACE;
+
+		osd_sc_v_phase_step = SC_PHASE_STEP(vf_phase_step);
+		osd_sc_v_ini_phase = VSC_INI_PHASE_BOT(bot_ini_phase);
+	} else {
+		osd_sc_v_ctrl0 = 0;
+		osd_sc_v_phase_step = 0;
+		osd_sc_v_ini_phase = 0;
+	}
+
+	/* Horizontal scaler is only used if width does not match */
+	if (plane_info->src_w != plane_info->dst_w) {
+		osd_sc_h_ctrl0 =
+					HSC_BANK_LENGTH(hf_bank_len) |
+					HSC_INI_RCV_NUM0(hsc_ini_rcv_num) |
+					HSC_RPT_P0_NUM0(hsc_ini_rpt_p0_num) |
+					HSC_HORIZ_SCALER_EN;
+		osd_sc_h_phase_step = SC_PHASE_STEP(hf_phase_step);
+		osd_sc_h_ini_phase = 0;
+	} else {
+		osd_sc_h_ctrl0 = 0;
+		osd_sc_h_phase_step = 0;
+		osd_sc_h_ini_phase = 0;
+	}
+
+	meson_rdma_write_register(rdma_channel, VPP_OSD_SC_CTRL0,
+				  osd_sc_ctrl0);
+	meson_rdma_write_register(rdma_channel, VPP_OSD_SCI_WH_M1,
+				  osd_sc_i_wh_m1);
+	meson_rdma_write_register(rdma_channel, VPP_OSD_SCO_H_START_END,
+				  osd_sc_o_h_start_end);
+	meson_rdma_write_register(rdma_channel, VPP_OSD_SCO_V_START_END,
+				  osd_sc_o_v_start_end);
+	meson_rdma_write_register(rdma_channel, VPP_OSD_VSC_INI_PHASE,
+				  osd_sc_v_ini_phase);
+	meson_rdma_write_register(rdma_channel, VPP_OSD_VSC_PHASE_STEP,
+				  osd_sc_v_phase_step);
+	meson_rdma_write_register(rdma_channel, VPP_OSD_HSC_INI_PHASE,
+				  osd_sc_h_ini_phase);
+	meson_rdma_write_register(rdma_channel, VPP_OSD_HSC_PHASE_STEP,
+				  osd_sc_h_phase_step);
+	meson_rdma_write_register(rdma_channel, VPP_OSD_HSC_CTRL0,
+				  osd_sc_h_ctrl0);
+	meson_rdma_write_register(rdma_channel, VPP_OSD_VSC_CTRL0,
+				  osd_sc_v_ctrl0);
+}
+
+/* osd scaler operation for g12a/g12b/sm1 */
+const struct meson_vpu_block_ops meson_osd_scaler_ops = {
+	.init_block = meson_osd_scaler_init,
+	.enable_block = meson_osd_scaler_enable,
+	.disable_block = meson_osd_scaler_disable,
+	.setup_block = meson_osd_scaler_setup,
+};

-- 
2.53.0

