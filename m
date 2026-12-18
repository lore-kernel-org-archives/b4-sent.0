From: Ao Xu <ao.xu@amlogic.com>
Date: Fri, 18 Dec 2026 13:47:57 +0000
Subject: [PATCH 06/20] drm/meson: introduce VPU block definitions
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261218-meson-vpu-pipeline-v1-6-f693ed1dc1d9@amlogic.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797601674; l=4456;
 i=ao.xu@amlogic.com; s=20261218; h=from:subject:message-id;
 bh=+NzI2FrQRHiso5fsprbCYE6cKvgdA/PUAQ68EcwiDFs=;
 b=soYD6NiJ0I8RRDesSJC0a6lLa4KRlloQ4TYa5TmHnjWvt29pfr9otUXQI0s1f8NIkeOHmXspZ
 ngkpN/ekA2vCOcadkoV6EliD66xA8DjJpgnUIY49VibhdXFM4/lHsRI
X-Developer-Key: i=ao.xu@amlogic.com; a=ed25519;
 pk=duGfCOpxaKU6Z7ie8DKxuMHm87VSiFTXpNSxnh6xZbQ=
X-Endpoint-Received: by B4 Relay for ao.xu@amlogic.com/20261218 with auth_id=1920
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Introduce the VPU block abstraction to describe individual hardware blocks
in the Meson display pipeline.

Define block IDs, types, capabilities, operation callbacks and descriptors
to provide a common interface for different hardware blocks.

This provides the foundation for managing SoC-specific VPU hardware
through a unified block interface.

Signed-off-by: Ao Xu <ao.xu@amlogic.com>
---
 drivers/gpu/drm/meson/meson_block.h | 135 ++++++++++++++++++++++++++++++++++++
 1 file changed, 135 insertions(+)

diff --git a/drivers/gpu/drm/meson/meson_block.h b/drivers/gpu/drm/meson/meson_block.h
new file mode 100644
index 000000000000..c8756956c1fd
--- /dev/null
+++ b/drivers/gpu/drm/meson/meson_block.h
@@ -0,0 +1,135 @@
+/* SPDX-License-Identifier: GPL-2.0-or-later */
+/*
+ * Copyright (c) 2026 Amlogic, Inc. All rights reserved.
+ * Author: Ao Xu <ao.xu@amlogic.com>
+ *
+ * Written by:
+ *     Ao Xu <ao.xu@amlogic.com>
+ */
+
+#ifndef __MESON_BLOCK_H
+#define __MESON_BLOCK_H
+
+#include <linux/types.h>
+
+enum meson_vpu_block_id {
+	MESON_OSD1_MIF,
+	MESON_OSD_AFBC,
+	MESON_OSD1_SCALER,
+	MESON_OSDBLEND,
+	MESON_VD1_MIF,
+	MESON_VD_AFBC,
+	MESON_VD1_SCALER,
+	MESON_POSTBLEND,
+	MESON_MAX_BLOCK,
+};
+
+enum meson_vpu_block_type {
+	MESON_BLOCK_OSD_MIF,
+	MESON_BLOCK_OSD_AFBC,
+	MESON_BLOCK_OSD_SCALER,
+	MESON_BLOCK_OSDBLEND,
+	MESON_BLOCK_VIDEO_MIF,
+	MESON_BLOCK_VIDEO_AFBC,
+	MESON_BLOCK_VIDEO_SCALER,
+	MESON_BLOCK_POSTBLEND,
+};
+
+enum meson_vpu_block_cap {
+	CAP_OSD_AFBCD,
+	CAP_OSD_AFBCD_GXM,
+	CAP_OSD_AFBCD_G12A,
+	CAP_VPP_BLEND,
+	CAP_VPP_BLEND_GXBB,
+	CAP_VPP_BLEND_G12A,
+	CAP_MAX = 64,
+};
+
+struct meson_vpu_block;
+struct meson_vpu_block_ops;
+struct meson_vpu_pipeline_state;
+struct meson_vpu_pipeline;
+
+/*
+ * Per-block operations (SoC-specific)
+ */
+struct meson_vpu_block_ops {
+	int (*atomic_check)(struct meson_vpu_block *block,
+			    struct meson_vpu_pipeline_state *pipe_st);
+	int (*init_block)(struct meson_vpu_block *block,
+			   struct meson_vpu_pipeline *pipe);
+	void (*enable_block)(struct meson_vpu_block *block,
+			     struct meson_vpu_pipeline_state *pipe_st);
+	void (*disable_block)(struct meson_vpu_block *block,
+			      struct meson_vpu_pipeline_state *pipe_st);
+	void (*setup_block)(struct meson_vpu_block *block,
+			    struct meson_vpu_pipeline_state *pipe_st);
+	void (*fini_block)(struct meson_vpu_block *block);
+	bool (*format_mod_supported)(struct meson_vpu_block *block,
+				     u32 format, u64 modifier);
+};
+
+struct meson_vpu_block_variant {
+	u32 reg_offset;
+	u64 caps;
+	u64 quirks;
+};
+
+struct meson_vpu_block_desc {
+	enum meson_vpu_block_id id;
+	enum meson_vpu_block_type type;
+	u8 index;
+	const char *name;
+	const struct meson_vpu_block_ops *ops;
+};
+
+struct meson_vpu_plane_desc {
+	u8 plane_index;
+	const enum meson_vpu_block_id *blocks;
+	u32 num_blocks;
+};
+
+struct meson_vpu_pipeline_desc {
+	const char *name;
+
+	const enum meson_vpu_block_id *blocks;
+	u32 num_blocks;
+	const struct meson_vpu_plane_desc *planes;
+	u32 num_planes;
+	const enum meson_vpu_block_id *common_blocks;
+	u32 num_common_blocks;
+};
+
+/*
+ * Hardware block description (static, SoC-specific)
+ */
+struct meson_vpu_block {
+	const struct meson_vpu_block_desc *desc;
+	const struct meson_vpu_block_variant *variant;
+	const struct meson_vpu_block_ops *ops;
+	struct meson_vpu_pipeline *pipeline;
+	bool initialized;
+};
+
+struct meson_vpu_data {
+	const struct meson_vpu_pipeline_desc *pipelines;
+	u32 num_pipelines;
+
+	const struct meson_vpu_block_variant *variants;
+};
+
+extern const struct meson_vpu_data gxbb_vpu_data;
+extern const struct meson_vpu_data gxm_vpu_data;
+extern const struct meson_vpu_data g12_vpu_data;
+extern const struct meson_vpu_block_desc meson_blocks[MESON_MAX_BLOCK];
+
+extern const struct meson_vpu_block_ops meson_osd_mif_ops;
+extern const struct meson_vpu_block_ops meson_osd_afbc_ops;
+extern const struct meson_vpu_block_ops meson_osd_scaler_ops;
+extern const struct meson_vpu_block_ops meson_osd_blend_ops;
+extern const struct meson_vpu_block_ops meson_vpp_blend_ops;
+extern const struct meson_vpu_block_ops meson_vd_mif_ops;
+extern const struct meson_vpu_block_ops meson_vd_afbc_ops;
+extern const struct meson_vpu_block_ops meson_vd_scaler_ops;
+
+#endif

-- 
2.53.0

