From: Ao Xu <ao.xu@amlogic.com>
Date: Fri, 18 Dec 2026 13:48:04 +0000
Subject: [PATCH 13/20] drm/meson: add OSD blend block
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261218-meson-vpu-pipeline-v1-13-f693ed1dc1d9@amlogic.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797601674; l=3758;
 i=ao.xu@amlogic.com; s=20261218; h=from:subject:message-id;
 bh=kjKWCxW27KrW9JlsnLh15FGIlABBtmgrNYceWo6TScc=;
 b=rA3WCiWarnthLVhNRFaiopWreWj/E5OM1aiiD41JU6oZ5wBRkE04PIJF91+LaGmfD1DeII9K3
 IWQEoxhJh5fA5n6YoPFkqg0vQlC3pY9m5L/zfkLAYcsv28dZ9QkpWqD
X-Developer-Key: i=ao.xu@amlogic.com; a=ed25519;
 pk=duGfCOpxaKU6Z7ie8DKxuMHm87VSiFTXpNSxnh6xZbQ=
X-Endpoint-Received: by B4 Relay for ao.xu@amlogic.com/20261218 with auth_id=1920
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Introduce the OSD blending hardware block.

Move OSDBLEND initialization and hardware configuration into a dedicated
block implementation.

Separate OSD blending from the VPP preblend and postblend processing
stages.

Signed-off-by: Ao Xu <ao.xu@amlogic.com>
---
 drivers/gpu/drm/meson/blocks/meson_osd_blend.c | 87 ++++++++++++++++++++++++++
 1 file changed, 87 insertions(+)

diff --git a/drivers/gpu/drm/meson/blocks/meson_osd_blend.c b/drivers/gpu/drm/meson/blocks/meson_osd_blend.c
new file mode 100644
index 000000000000..b0db08848212
--- /dev/null
+++ b/drivers/gpu/drm/meson/blocks/meson_osd_blend.c
@@ -0,0 +1,87 @@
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
+static int meson_osd_blend_init(struct meson_vpu_block *block,
+				 struct meson_vpu_pipeline *pipe)
+{
+	struct meson_rdma_channel *channel = pipe->rdma_handle;
+	u32 val = (u32)VIU_OSD_BLEND_REORDER(0, 1) |
+		  (u32)VIU_OSD_BLEND_REORDER(1, 0) |
+		  (u32)VIU_OSD_BLEND_REORDER(2, 0) |
+		  (u32)VIU_OSD_BLEND_REORDER(3, 0) |
+		  (u32)VIU_OSD_BLEND_DIN_EN(1) |
+		  (u32)VIU_OSD_BLEND1_DIN3_BYPASS_TO_DOUT1 |
+		  (u32)VIU_OSD_BLEND1_DOUT_BYPASS_TO_BLEND2 |
+		  (u32)VIU_OSD_BLEND_DIN0_BYPASS_TO_DOUT0 |
+		  (u32)VIU_OSD_BLEND_BLEN2_PREMULT_EN(1) |
+		  (u32)VIU_OSD_BLEND_HOLD_LINES(4);
+
+	meson_rdma_write_register(channel, VIU_OSD_BLEND_CTRL, val);
+
+	meson_rdma_write_register(channel, VIU_OSD_BLEND_DUMMY_DATA0, 0);
+	return 0;
+}
+
+static void meson_osd_blend_enable(struct meson_vpu_block *block,
+				   struct meson_vpu_pipeline_state *pipe_st)
+{
+	meson_osd_blend_init(block, pipe_st->pipeline);
+}
+
+static void meson_osd_blend_disable(struct meson_vpu_block *block,
+				    struct meson_vpu_pipeline_state *pipe_st)
+{
+	struct meson_rdma_channel *channel = pipe_st->pipeline->rdma_handle;
+
+	meson_rdma_write_register(channel, VIU_OSD_BLEND_CTRL, 0);
+}
+
+static void meson_osd_blend_setup(struct meson_vpu_block *block,
+				  struct meson_vpu_pipeline_state *pipe_st)
+{
+	struct meson_rdma_channel *channel = pipe_st->pipeline->rdma_handle;
+	struct meson_vpu_plane_info *plane_info = &pipe_st->plane_info[0];
+	uint32_t osd_blend_din0_scope_h;
+	uint32_t  osd_blend_din0_scope_v;
+	uint32_t osd_blend0_size;
+	uint32_t osd_blend1_size;
+	u32 dst_y, dst_h;
+
+	if (plane_info->interlace) {
+		dst_y = plane_info->dst_y >> 1;
+		dst_h = plane_info->dst_h >> 1;
+	} else {
+		dst_y = plane_info->dst_y;
+		dst_h = plane_info->dst_h;
+	}
+
+	osd_blend_din0_scope_h = ((plane_info->dst_x + plane_info->dst_w - 1) << 16) |
+				  plane_info->dst_x;
+	osd_blend_din0_scope_v = ((dst_y + dst_h - 1) << 16) | dst_y;
+
+
+	osd_blend0_size = (dst_h << 16) | plane_info->dst_w;
+	osd_blend1_size = (dst_h << 16) | plane_info->dst_w;
+
+	meson_rdma_write_register(channel, VIU_OSD_BLEND_DIN0_SCOPE_H, osd_blend_din0_scope_h);
+	meson_rdma_write_register(channel, VIU_OSD_BLEND_DIN0_SCOPE_V, osd_blend_din0_scope_v);
+	meson_rdma_write_register(channel, VIU_OSD_BLEND_BLEND0_SIZE, osd_blend0_size);
+	meson_rdma_write_register(channel, VIU_OSD_BLEND_BLEND1_SIZE, osd_blend1_size);
+}
+
+/* vpp blend operation for g12a/g12b/sm1 */
+const struct meson_vpu_block_ops meson_osd_blend_ops = {
+	.init_block = meson_osd_blend_init,
+	.enable_block = meson_osd_blend_enable,
+	.disable_block = meson_osd_blend_disable,
+	.setup_block = meson_osd_blend_setup,
+};

-- 
2.53.0

