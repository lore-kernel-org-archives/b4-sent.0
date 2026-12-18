From: Ao Xu <ao.xu@amlogic.com>
Date: Fri, 18 Dec 2026 13:48:08 +0000
Subject: [PATCH 17/20] drm/meson: add VPP blend blocks
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261218-meson-vpu-pipeline-v1-17-f693ed1dc1d9@amlogic.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797601674; l=6230;
 i=ao.xu@amlogic.com; s=20261218; h=from:subject:message-id;
 bh=nK2I6DtbJODJYSmKRWchGOtn75+yj25YQMzUlLf94Zg=;
 b=o4aWAYzbX8vnvqJZWmHV2OKmTqf7Cop2FtW37ON3XmSZC15mKgOk2s9RlBEBhMOo17GVaBlID
 1l4OQQEvQcNDIrh4exo9NlW2LocDIbSILpFiPQ7VLhIk7MY+gBcw5jy
X-Developer-Key: i=ao.xu@amlogic.com; a=ed25519;
 pk=duGfCOpxaKU6Z7ie8DKxuMHm87VSiFTXpNSxnh6xZbQ=
X-Endpoint-Received: by B4 Relay for ao.xu@amlogic.com/20261218 with auth_id=1920
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Introduce the VPP preblend and postblend hardware blocks.

Move VPP blending initialization and configuration operations into a
dedicated block implementation.

Keep preblend, postblend and OSD blending as separate hardware blocks
in the VPU pipeline.

Signed-off-by: Ao Xu <ao.xu@amlogic.com>
---
 drivers/gpu/drm/meson/blocks/meson_vpp_blend.c | 143 +++++++++++++++++++++++++
 1 file changed, 143 insertions(+)

diff --git a/drivers/gpu/drm/meson/blocks/meson_vpp_blend.c b/drivers/gpu/drm/meson/blocks/meson_vpp_blend.c
new file mode 100644
index 000000000000..c06248ed0ca5
--- /dev/null
+++ b/drivers/gpu/drm/meson/blocks/meson_vpp_blend.c
@@ -0,0 +1,143 @@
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
+#define MESON_PLANE_OSD1 0
+#define MESON_PLANE_VD1  1
+
+static int meson_vpp_blend_init(struct meson_vpu_block *block,
+				 struct meson_vpu_pipeline *pipe)
+{
+	/* The VPP blend is configured for each atomic pipeline state. */
+	return 0;
+}
+
+static void meson_vpp_blend_enable(struct meson_vpu_block *block,
+				   struct meson_vpu_pipeline_state *pipe_st)
+{
+	struct meson_rdma_channel *channel = pipe_st->pipeline->rdma_handle;
+	struct meson_vpu_plane_info *plane_info = &pipe_st->plane_info[MESON_PLANE_OSD1];
+
+	if (block->variant->caps & BIT(CAP_VPP_BLEND_GXBB)) {
+		/* enable osd*/
+		meson_rdma_write_register_bits(channel, VPP_OSD1_POSTBLEND,
+					       VPP_OSD1_POSTBLEND, VPP_MISC);
+		meson_rdma_write_register(channel, VPP_POSTBLEND_H_SIZE,
+					  plane_info->mode_width);
+		meson_rdma_write_register(channel, VPP_PREBLEND_VD1_V_START_END,
+					  FIELD_PREP(GENMASK(11, 0), 2303));
+		meson_rdma_write_register_bits(channel, VPP_POSTBLEND_ENABLE,
+					       VPP_POSTBLEND_ENABLE, VPP_MISC);
+	} else if (block->variant->caps & BIT(CAP_VPP_BLEND_G12A)) {
+		meson_rdma_write_register(channel, VPP_PREBLEND_VD1_V_START_END,
+					  FIELD_PREP(GENMASK(11, 0), 2303));
+		meson_rdma_write_register(channel, VPP_POSTBLEND_H_SIZE,
+					  plane_info->mode_width |
+					  plane_info->mode_height << 16);
+		meson_rdma_write_register(channel, VPP_OSD1_BLD_H_SCOPE, 0 << 16 |
+					  (plane_info->mode_width - 1));
+		meson_rdma_write_register(channel, VPP_OSD1_BLD_V_SCOPE, 0 << 16 |
+					  (plane_info->mode_height - 1));
+		meson_rdma_write_register(channel, VPP_OUT_H_V_SIZE,
+					  (plane_info->mode_width << 16) |
+					  plane_info->mode_height);
+	}
+}
+
+static void meson_vpp_blend_disable(struct meson_vpu_block *block,
+				    struct meson_vpu_pipeline_state *pipe_st)
+{
+	struct meson_rdma_channel *channel = pipe_st->pipeline->rdma_handle;
+
+	if (block->variant->caps & BIT(CAP_VPP_BLEND_GXBB)) {
+		meson_rdma_write_register_bits(channel, VPP_OSD1_POSTBLEND | VPP_VD1_POSTBLEND |
+			    VPP_VD1_PREBLEND | VPP_POSTBLEND_ENABLE, 0, VPP_MISC);
+	}
+}
+
+static void meson_vpp_blend_setup(struct meson_vpu_block *block,
+				  struct meson_vpu_pipeline_state *pipe_st)
+{
+	struct meson_rdma_channel *channel = pipe_st->pipeline->rdma_handle;
+	struct meson_vpu_plane_info *plane_info = &pipe_st->plane_info[0];
+
+	if (block->variant->caps & BIT(CAP_VPP_BLEND_GXBB)) {
+		/* enable osd*/
+
+		if (pipe_st->block_mask & BIT(MESON_OSD1_MIF)) {
+			meson_rdma_write_register_bits(channel, VPP_OSD1_POSTBLEND,
+						       VPP_OSD1_POSTBLEND,
+						       VPP_MISC);
+		} else {
+			meson_rdma_write_register_bits(channel,
+						       VPP_OSD1_POSTBLEND,
+						       0, VPP_MISC);
+		}
+
+		if (pipe_st->block_mask & BIT(MESON_VD1_MIF)) {
+			meson_rdma_write_register_bits(channel, VPP_VD1_PREBLEND |
+						       VPP_VD1_POSTBLEND |
+						       VPP_COLOR_MNG_ENABLE,
+						       VPP_VD1_PREBLEND |
+						       VPP_VD1_POSTBLEND |
+						       VPP_COLOR_MNG_ENABLE,
+						       VPP_MISC);
+		} else {
+			meson_rdma_write_register_bits(channel, VPP_VD1_PREBLEND |
+						       VPP_VD1_POSTBLEND |
+						       VPP_COLOR_MNG_ENABLE, 0,
+						       VPP_MISC);
+		}
+		meson_rdma_write_register(channel, VPP_POSTBLEND_H_SIZE,
+					  plane_info->mode_width);
+		meson_rdma_write_register(channel, VPP_PREBLEND_VD1_V_START_END,
+					  FIELD_PREP(GENMASK(11, 0), 2303));
+		meson_rdma_write_register_bits(channel, VPP_POSTBLEND_ENABLE,
+					       VPP_POSTBLEND_ENABLE, VPP_MISC);
+	} else if (block->variant->caps & BIT(CAP_VPP_BLEND_G12A)) {
+		meson_rdma_write_register(channel, VPP_PREBLEND_VD1_V_START_END,
+					  FIELD_PREP(GENMASK(11, 0), 2303));
+		meson_rdma_write_register(channel, VPP_POSTBLEND_H_SIZE,
+					  plane_info->mode_width |
+					  plane_info->mode_height << 16);
+		meson_rdma_write_register(channel, VPP_OSD1_BLD_H_SCOPE, 0 << 16 |
+					  (plane_info->mode_width - 1));
+		meson_rdma_write_register(channel, VPP_OSD1_BLD_V_SCOPE, 0 << 16 |
+					  (plane_info->mode_height - 1));
+		if (pipe_st->block_mask & BIT(MESON_VD1_MIF)) {
+			meson_rdma_write_register(channel, VD1_BLEND_SRC_CTRL,
+						  VD_BLEND_PREBLD_SRC_VD1 |
+						  VD_BLEND_PREBLD_PREMULT_EN |
+						  VD_BLEND_POSTBLD_SRC_VD1 |
+						  VD_BLEND_POSTBLD_PREMULT_EN);
+		} else {
+			meson_rdma_write_register(channel, VD1_BLEND_SRC_CTRL, 0);
+		}
+
+		meson_rdma_write_register(channel, VPP_OUT_H_V_SIZE,
+					  plane_info->mode_width << 16 |
+					  plane_info->mode_height);
+		if (pipe_st->block_mask & BIT(MESON_OSD1_MIF))
+			meson_rdma_write_register_bits(channel, 3 << 8, 3 << 8,
+						       OSD1_BLEND_SRC_CTRL);
+		else
+			meson_rdma_write_register_bits(channel, 3 << 8, 0,
+						       OSD1_BLEND_SRC_CTRL);
+	}
+}
+
+/* vd mif operation for g12a/g12b/sm1 */
+const struct meson_vpu_block_ops meson_vpp_blend_ops = {
+	.init_block = meson_vpp_blend_init,
+	.enable_block = meson_vpp_blend_enable,
+	.disable_block = meson_vpp_blend_disable,
+	.setup_block = meson_vpp_blend_setup,
+};

-- 
2.53.0

