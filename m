From: Ao Xu <ao.xu@amlogic.com>
Date: Fri, 18 Dec 2026 13:47:58 +0000
Subject: [PATCH 07/20] drm/meson: introduce VPU pipeline definitions
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261218-meson-vpu-pipeline-v1-7-f693ed1dc1d9@amlogic.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797601674; l=3687;
 i=ao.xu@amlogic.com; s=20261218; h=from:subject:message-id;
 bh=Gqo7UXnLxFPxRDKG1iO3XaPfLPWQ2Tzvzhi9rK2o5ww=;
 b=CkOKVDKhyJurHFwa0ZalTXfPcqfUaVOwlo7Efin8OeU8tO8PLysncyi+nK7xbyI2ezsM63Eey
 UDIR1w4POpmA9iG5tFkPJ5dRkRPxbU/mJwP60nrJzoYR4uB7HHxV07d
X-Developer-Key: i=ao.xu@amlogic.com; a=ed25519;
 pk=duGfCOpxaKU6Z7ie8DKxuMHm87VSiFTXpNSxnh6xZbQ=
X-Endpoint-Received: by B4 Relay for ao.xu@amlogic.com/20261218 with auth_id=1920
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Introduce the VPU pipeline and pipeline state structures.

Define the pipeline topology, block management and pipeline state
interfaces used to represent the display processing path.

The pipeline state provides a central place to track the state of hardware
blocks involved in an atomic display update.

Signed-off-by: Ao Xu <ao.xu@amlogic.com>
---
 drivers/gpu/drm/meson/meson_pipeline.h | 113 +++++++++++++++++++++++++++++++++
 1 file changed, 113 insertions(+)

diff --git a/drivers/gpu/drm/meson/meson_pipeline.h b/drivers/gpu/drm/meson/meson_pipeline.h
new file mode 100644
index 000000000000..4b7cba18f541
--- /dev/null
+++ b/drivers/gpu/drm/meson/meson_pipeline.h
@@ -0,0 +1,113 @@
+/* SPDX-License-Identifier: GPL-2.0-or-later */
+/*
+ * Copyright (c) 2026 Amlogic, Inc. All rights reserved.
+ * Author: Ao Xu <ao.xu@amlogic.com>
+ *
+ * Written by:
+ *     Ao Xu <ao.xu@amlogic.com>
+ */
+
+#ifndef __MESON_PIPELINE_H
+#define __MESON_PIPELINE_H
+
+#include <drm/drm_atomic.h>
+
+struct meson_canvas;
+struct drm_crtc;
+struct meson_vpu_block;
+struct meson_vpu_block_state;
+struct meson_vpu_data;
+struct meson_rdma_channel;
+
+#define MESON_MAX_CRTC  3
+#define MESON_MAX_PLANES  4
+
+#define OSD_CANVAS_NUM  2
+#define VD_CANVAS_NUM  6
+
+/*
+ * One pipeline per CRTC
+ */
+struct meson_vpu_pipeline {
+	u32 pipe_index;
+	const struct meson_vpu_pipeline_desc *desc;
+	struct drm_crtc *crtc;
+	struct meson_vpu_block *blocks;
+	u32 num_blocks;
+	struct meson_rdma_channel *rdma_handle;
+
+	struct meson_canvas *canvas;
+	u8 canvas_osd[OSD_CANVAS_NUM];
+	u8 canvas_vd[VD_CANVAS_NUM];
+	u8 osd_front_idx;
+	u8 front_idx;
+};
+
+/*
+ * One pipeline_state per atomic commit
+ */
+/*
+ * meson vpu plane info
+ */
+struct meson_vpu_plane_info {
+	struct drm_framebuffer *fb;
+	u32 format;
+	u64 phy_addr;
+	u32 src_x;
+	u32 src_y;
+	u32 src_w;
+	u32 src_h;
+
+	u32 dst_x;
+	u32 dst_y;
+	u32 dst_w;
+	u32 dst_h;
+
+	u32 fb_w;
+	u32 fb_h;
+	u32 mode_width;
+	u32 mode_height;
+	u8 global_alpha;
+	u8 pixel_blend;
+
+	u8 zorder;
+
+	bool enable;
+	bool interlace;
+};
+
+struct meson_vpu_pipeline_state {
+	struct meson_vpu_plane_info plane_info[MESON_MAX_PLANES];
+	u32 plane_mask;
+	u64 block_mask;
+	u32 updated_planes;
+	u32 disabled_planes;
+	bool committed;
+	struct meson_vpu_pipeline *pipeline;
+};
+
+/* lifecycle */
+int meson_vpu_pipeline_init(struct device *dev, struct meson_vpu_pipeline *pipeline,
+			    const struct meson_vpu_pipeline_desc *desc,
+			    const struct meson_vpu_data *data);
+void meson_vpu_pipeline_destroy(struct meson_vpu_pipeline *pipe);
+
+/* core ops */
+void meson_vpu_pipeline_plane_update(struct meson_vpu_pipeline_state *pipe_state,
+				     unsigned int plane_index);
+void meson_vpu_pipeline_plane_disable(struct meson_vpu_pipeline_state *pipe_state,
+				      unsigned int plane_index);
+int meson_vpu_pipeline_init_block(struct meson_vpu_pipeline *pipe);
+int meson_vpu_pipeline_atomic_check(struct meson_vpu_pipeline *pipe,
+				    struct meson_vpu_pipeline_state *pipe_state,
+				    struct drm_atomic_commit *state);
+bool meson_vpu_pipeline_format_mod_supported(struct meson_vpu_pipeline *pipe,
+					     u32 format, u64 modifier);
+void meson_vpu_pipeline_atomic_commit(struct meson_vpu_pipeline *pipe,
+				      struct meson_vpu_pipeline_state *old_state,
+				      struct meson_vpu_pipeline_state *new_state);
+
+int meson_alloc_canvases(struct meson_canvas *canvas, u8 *ids, int count);
+void meson_free_canvases(struct meson_canvas *canvas, u8 *ids, int count);
+
+#endif

-- 
2.53.0

