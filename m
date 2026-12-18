From: Ao Xu <ao.xu@amlogic.com>
Date: Fri, 18 Dec 2026 13:48:01 +0000
Subject: [PATCH 10/20] drm/meson: add OSD MIF block
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261218-meson-vpu-pipeline-v1-10-f693ed1dc1d9@amlogic.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797601674; l=9316;
 i=ao.xu@amlogic.com; s=20261218; h=from:subject:message-id;
 bh=y2iLaMtNyh4OsjL7OrdQrbWcCjdE6nRl/BrZ4h4ePIk=;
 b=epiVdDLvMMbzLiMtFwd4hhioZ1sEbKWqF0XhrRjacsQhfI0gn7uMX0pn3SqinK+JyxWTLaffI
 0Yd7uKEctJSA5SZOtMZygwuQAa6W/WoMRiZ/A3lLTSVMdRTb5GdXsN7
X-Developer-Key: i=ao.xu@amlogic.com; a=ed25519;
 pk=duGfCOpxaKU6Z7ie8DKxuMHm87VSiFTXpNSxnh6xZbQ=
X-Endpoint-Received: by B4 Relay for ao.xu@amlogic.com/20261218 with auth_id=1920
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Introduce the OSD memory interface block.

Move OSD MIF initialization, enable, disable and configuration operations
into a dedicated hardware block implementation.

This separates OSD memory interface handling from other OSD processing
functions.

Signed-off-by: Ao Xu <ao.xu@amlogic.com>
---
 drivers/gpu/drm/meson/blocks/meson_osd_mif.c | 265 +++++++++++++++++++++++++++
 1 file changed, 265 insertions(+)

diff --git a/drivers/gpu/drm/meson/blocks/meson_osd_mif.c b/drivers/gpu/drm/meson/blocks/meson_osd_mif.c
new file mode 100644
index 000000000000..5d9c747d0b95
--- /dev/null
+++ b/drivers/gpu/drm/meson/blocks/meson_osd_mif.c
@@ -0,0 +1,265 @@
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
+static int meson_g12a_afbcd_fmt_to_blk_mode(uint32_t format)
+{
+	int ret = OSD_MALI_COLOR_MODE_RGBA8888;
+
+	switch (format) {
+	case DRM_FORMAT_XRGB8888:
+	case DRM_FORMAT_ARGB8888:
+	case DRM_FORMAT_XBGR8888:
+	case DRM_FORMAT_ABGR8888:
+		ret = OSD_MALI_COLOR_MODE_RGBA8888;
+		break;
+	case DRM_FORMAT_RGB888:
+		ret = OSD_MALI_COLOR_MODE_RGB888;
+		break;
+	case DRM_FORMAT_RGB565:
+		ret = OSD_MALI_COLOR_MODE_RGB565;
+		break;
+	/* TOFIX support mode formats */
+	default:
+		DRM_DEBUG("unsupported afbc format[%08x]\n", format);
+	}
+
+	return ret;
+}
+
+static u32 meson_g12a_afbcd_line_stride(struct drm_framebuffer *fb)
+{
+	u32 line_stride = 0;
+
+	switch (fb->format->format) {
+	case DRM_FORMAT_RGB565:
+		line_stride = ((fb->width << 4) + 127) >> 7;
+		break;
+	case DRM_FORMAT_RGB888:
+	case DRM_FORMAT_XRGB8888:
+	case DRM_FORMAT_ARGB8888:
+	case DRM_FORMAT_XBGR8888:
+	case DRM_FORMAT_ABGR8888:
+		line_stride = ((fb->width << 5) + 127) >> 7;
+		break;
+	}
+
+	return ((line_stride + 1) >> 1) << 1;
+}
+
+/* osd mif operation for g12a/g12b/sm1 */
+static int meson_osd_mif_init(struct meson_vpu_block *block,
+			       struct meson_vpu_pipeline *pipe)
+{
+
+	struct meson_rdma_channel *channel;
+	uint32_t reg;
+
+	channel = pipe->rdma_handle;
+
+	/* Initialize OSD1 fifo control register
+	 * fifo_depth_val: 32*8=256
+	 * 4 words in 1 burst
+	 * fifo_lim: 2*16=32
+	 */
+	reg = VIU_OSD_DDR_PRIORITY_URGENT | VIU_OSD_FIFO_DEPTH_VAL(32) |
+		VIU_OSD_WORDS_PER_BURST(4) | VIU_OSD_FIFO_LIMITS(2);
+
+	reg |= (VIU_OSD_BURST_LENGTH_32 | VIU_OSD_HOLD_FIFO_LINES(31));
+
+	/* Disable OSDs, Enable in setup*/
+	meson_rdma_write_register_bits(channel, VIU_OSD1_OSD_BLK_ENABLE |
+				       VIU_OSD1_OSD_ENABLE, 0,
+				       VIU_OSD1_CTRL_STAT);
+	meson_rdma_write_register(channel, VIU_OSD1_FIFO_CTRL_STAT, reg);
+	/* Set OSD alpha replace value */
+	meson_rdma_write_register_bits(channel, 0xff << OSD_REPLACE_SHIFT,
+				       0xff << OSD_REPLACE_SHIFT,
+				       VIU_OSD1_CTRL_STAT2);
+
+
+	/* Disable AFBCD path for OSD1 */
+	meson_rdma_write_register_bits(channel, OSD_PATH_OSD_AXI_SEL_OSD1_AFBCD,
+				       0, OSD_PATH_MISC_CTRL);
+
+	/* Disable AFBCD unpack */
+	meson_rdma_write_register_bits(channel, VIU_OSD1_MALI_UNPACK_EN, 0,
+				       VIU_OSD1_MALI_UNPACK_CTRL);
+
+	return meson_alloc_canvases(pipe->canvas, pipe->canvas_osd, OSD_CANVAS_NUM);
+}
+
+static void meson_osd_mif_fini(struct meson_vpu_block *block)
+{
+	struct meson_vpu_pipeline *pipe = block->pipeline;
+
+	meson_free_canvases(pipe->canvas, pipe->canvas_osd, OSD_CANVAS_NUM);
+}
+
+static void meson_osd_mif_enable(struct meson_vpu_block *block,
+				 struct meson_vpu_pipeline_state *pipe_st)
+{
+	struct meson_rdma_channel *channel = pipe_st->pipeline->rdma_handle;
+	u32 mask = VIU_OSD1_OSD_BLK_ENABLE | VIU_OSD1_OSD_ENABLE;
+
+	meson_rdma_write_register_bits(channel, mask, mask, VIU_OSD1_CTRL_STAT);
+}
+
+static void meson_osd_mif_disable(struct meson_vpu_block *block,
+				  struct meson_vpu_pipeline_state *pipe_st)
+{
+	struct meson_rdma_channel *channel = pipe_st->pipeline->rdma_handle;
+	u32 mask = VIU_OSD1_OSD_BLK_ENABLE | VIU_OSD1_OSD_ENABLE;
+
+	meson_rdma_write_register_bits(channel, mask, 0, VIU_OSD1_CTRL_STAT);
+}
+
+static void meson_osd_mif_setup(struct meson_vpu_block *block,
+				struct meson_vpu_pipeline_state *pipe_st)
+{
+	struct meson_rdma_channel *channel = pipe_st->pipeline->rdma_handle;
+	uint32_t osd1_ctrl_stat;
+	uint32_t osd1_ctrl_stat2;
+	uint32_t osd1_blk0_cfg[5];
+	uint32_t osd1_blk1_cfg4 = 0;
+	uint32_t osd1_blk2_cfg4 = 0;
+	bool osd1_afbcd = false;
+	int osd_blk_mode;
+	struct drm_framebuffer *fb;
+	u8 canvas_id_osd1;
+	struct meson_vpu_plane_info *plane_info = &pipe_st->plane_info[0];
+	struct meson_vpu_pipeline *pipe = pipe_st->pipeline;
+	u32 dst_y, dst_h;
+
+	fb = plane_info->fb;
+	if ((block->variant->caps & BIT(CAP_OSD_AFBCD)) &&
+	    (fb->modifier & DRM_FORMAT_MOD_ARM_AFBC(MESON_MOD_AFBC_VALID_BITS)))
+		osd1_afbcd = true;
+	else
+		osd1_afbcd = false;
+
+	osd1_ctrl_stat = VIU_OSD1_OSD_ENABLE |
+				  (0x100 << OSD_GLOBAL_ALPHA_SHIFT) |
+				  VIU_OSD1_OSD_BLK_ENABLE;
+	osd1_ctrl_stat2 = meson_rdma_cached_read(channel,
+						   VIU_OSD1_CTRL_STAT2);
+	if (osd1_afbcd) {
+		if (block->variant->caps & BIT(CAP_OSD_AFBCD_G12A)) {
+			osd1_ctrl_stat2 |= OSD_PENDING_STAT_CLEAN;
+			osd1_ctrl_stat |= VIU_OSD1_CFG_SYN_EN | OSD_MEM_LINEAR_ADDR;
+			osd_blk_mode = meson_g12a_afbcd_fmt_to_blk_mode(fb->format->format);
+			osd1_blk0_cfg[0] |= OSD_ENDIANNESS_BE | OSD_MALI_SRC_EN | osd_blk_mode;
+			osd1_blk1_cfg4 = MESON_G12A_AFBCD_OUT_ADDR;
+			osd1_blk2_cfg4 = meson_g12a_afbcd_line_stride(fb);
+		} else if (block->variant->caps & BIT(CAP_OSD_AFBCD_GXM)) {
+			osd1_ctrl_stat2 |= OSD_DPATH_MALI_AFBCD;
+			osd1_blk0_cfg[0] |= OSD_ENDIANNESS_LE;
+		}
+	} else {
+		/*0: canvas_addr;1:linear_addr[for mali-afbc-mode]*/
+		/* if afbc_en is 0, set 0 */
+		canvas_id_osd1 =  pipe->canvas_osd[pipe->osd_front_idx];
+		osd1_blk0_cfg[0] = canvas_id_osd1 << OSD_CANVAS_SEL;
+		osd1_blk0_cfg[0] |= OSD_ENDIANNESS_LE;
+
+		meson_canvas_config(pipe->canvas, canvas_id_osd1,
+				    plane_info->phy_addr, fb->pitches[0],
+				    fb->height, MESON_CANVAS_WRAP_NONE,
+				    MESON_CANVAS_BLKMODE_LINEAR, 0);
+		pipe->osd_front_idx ^= 1;
+		if (block->variant->caps & BIT(CAP_OSD_AFBCD_G12A))
+			osd1_ctrl_stat &= ~(OSD_MEM_LINEAR_ADDR);
+	}
+
+	switch (fb->format->format) {
+	case DRM_FORMAT_XRGB8888:
+	case DRM_FORMAT_XBGR8888:
+		/* For XRGB, replace the pixel's alpha by 0xFF */
+		osd1_ctrl_stat2 |= OSD_REPLACE_EN;
+		break;
+	case DRM_FORMAT_ARGB8888:
+	case DRM_FORMAT_ABGR8888:
+		/* For ARGB, use the pixel's alpha */
+		osd1_ctrl_stat2 &= ~OSD_REPLACE_EN;
+		break;
+	}
+
+	if (plane_info->interlace) {
+		dst_y = plane_info->dst_y >> 1;
+		dst_h = plane_info->dst_h >> 1;
+	} else {
+		dst_y = plane_info->dst_y;
+		dst_h = plane_info->dst_h;
+	}
+
+	if (!osd1_afbcd) {
+		switch (fb->format->format) {
+		case DRM_FORMAT_XRGB8888:
+		case DRM_FORMAT_ARGB8888:
+			osd1_blk0_cfg[0] |= OSD_BLK_MODE_32 |
+					    OSD_COLOR_MATRIX_32_ARGB;
+			break;
+		case DRM_FORMAT_XBGR8888:
+		case DRM_FORMAT_ABGR8888:
+			osd1_blk0_cfg[0] |= OSD_BLK_MODE_32 |
+					    OSD_COLOR_MATRIX_32_ABGR;
+			break;
+		case DRM_FORMAT_RGB888:
+			osd1_blk0_cfg[0] |= OSD_BLK_MODE_24 |
+					    OSD_COLOR_MATRIX_24_RGB;
+			break;
+		case DRM_FORMAT_RGB565:
+			osd1_blk0_cfg[0] |= OSD_BLK_MODE_16 |
+					    OSD_COLOR_MATRIX_16_RGB565;
+			break;
+		}
+	}
+
+	osd1_blk0_cfg[1] = ((plane_info->src_x +
+				plane_info->src_w - 1) << 16) |
+				plane_info->src_x;
+	osd1_blk0_cfg[2] = ((plane_info->src_y +
+				plane_info->src_h) - 1) << 16 |
+				fixed16_to_int(plane_info->src_y);
+	osd1_blk0_cfg[3] = ((plane_info->dst_x + plane_info->dst_w - 1) << 16) |
+				plane_info->dst_x;
+	osd1_blk0_cfg[4] = ((dst_y + dst_h - 1) << 16) | dst_y;
+
+	/* Enable OSD and BLK0, set max global alpha */
+	meson_rdma_write_register(channel, VIU_OSD1_CTRL_STAT, osd1_ctrl_stat);
+	meson_rdma_write_register(channel, VIU_OSD1_CTRL_STAT2,
+				  osd1_ctrl_stat2);
+
+	meson_rdma_write_register(channel, VIU_OSD1_BLK0_CFG_W0,
+				  osd1_blk0_cfg[0]);
+	meson_rdma_write_register(channel, VIU_OSD1_BLK0_CFG_W1,
+				  osd1_blk0_cfg[1]);
+	meson_rdma_write_register(channel, VIU_OSD1_BLK0_CFG_W2,
+				  osd1_blk0_cfg[2]);
+	meson_rdma_write_register(channel, VIU_OSD1_BLK0_CFG_W3,
+				  osd1_blk0_cfg[3]);
+	meson_rdma_write_register(channel, VIU_OSD1_BLK0_CFG_W4,
+				  osd1_blk0_cfg[4]);
+	meson_rdma_write_register(channel, VIU_OSD1_BLK1_CFG_W4,
+				  osd1_blk1_cfg4);
+	meson_rdma_write_register(channel, VIU_OSD1_BLK2_CFG_W4,
+				  osd1_blk2_cfg4);
+	if (!osd1_afbcd)
+		meson_rdma_write_register(channel, OSD_PATH_MISC_CTRL, 0);
+}
+
+const struct meson_vpu_block_ops meson_osd_mif_ops = {
+	.init_block = meson_osd_mif_init,
+	.fini_block = meson_osd_mif_fini,
+	.enable_block = meson_osd_mif_enable,
+	.disable_block = meson_osd_mif_disable,
+	.setup_block = meson_osd_mif_setup,
+};

-- 
2.53.0

