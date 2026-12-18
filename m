From: Ao Xu <ao.xu@amlogic.com>
Date: Fri, 18 Dec 2026 13:48:09 +0000
Subject: [PATCH 18/20] drm/meson: describe SoC-specific VPU pipelines
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261218-meson-vpu-pipeline-v1-18-f693ed1dc1d9@amlogic.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797601674; l=5476;
 i=ao.xu@amlogic.com; s=20261218; h=from:subject:message-id;
 bh=moxe3rDPwKpL5SkvPia7A3JkCcmrEjcJgq3Y35YWZPQ=;
 b=7lAupIJWgdYUe9jRoEDnn0+/JLFidFdWHTevazdtsiy+PLrUg+7nocxENwJb4MJB1p6hVRmOi
 TFf9TElCyReAKVATGWB+en2NbzsLeJb6GjlVxAp7sqxTtyQjUMQ/17x
X-Developer-Key: i=ao.xu@amlogic.com; a=ed25519;
 pk=duGfCOpxaKU6Z7ie8DKxuMHm87VSiFTXpNSxnh6xZbQ=
X-Endpoint-Received: by B4 Relay for ao.xu@amlogic.com/20261218 with auth_id=1920
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add SoC-specific VPU block and pipeline descriptions.

Define the available hardware blocks, block variants and pipeline
topology for the supported Meson SoCs.

Separate hardware topology descriptions from the common VPU block
and pipeline framework.

Signed-off-by: Ao Xu <ao.xu@amlogic.com>
---
 drivers/gpu/drm/meson/meson_vpu_data.c | 202 +++++++++++++++++++++++++++++++++
 1 file changed, 202 insertions(+)

diff --git a/drivers/gpu/drm/meson/meson_vpu_data.c b/drivers/gpu/drm/meson/meson_vpu_data.c
new file mode 100644
index 000000000000..9384e0494dea
--- /dev/null
+++ b/drivers/gpu/drm/meson/meson_vpu_data.c
@@ -0,0 +1,202 @@
+// SPDX-License-Identifier: GPL-2.0-or-later
+#include <linux/array_size.h>
+#include <linux/bits.h>
+
+#include "meson_block.h"
+
+const struct meson_vpu_block_desc meson_blocks[MESON_MAX_BLOCK] = {
+	[MESON_OSD1_MIF] = {
+		.id = MESON_OSD1_MIF,
+		.type = MESON_BLOCK_OSD_MIF,
+		.index = 0,
+		.name = "osd1-mif",
+		.ops = &meson_osd_mif_ops,
+	},
+
+	[MESON_OSD_AFBC] = {
+		.id = MESON_OSD_AFBC,
+		.type = MESON_BLOCK_OSD_AFBC,
+		.index = 0,
+		.name = "osd-afbc",
+		.ops = &meson_osd_afbc_ops,
+	},
+
+	[MESON_OSD1_SCALER] = {
+		.id = MESON_OSD1_SCALER,
+		.type = MESON_BLOCK_OSD_SCALER,
+		.index = 0,
+		.name = "osd1-scaler",
+		.ops = &meson_osd_scaler_ops,
+	},
+
+	[MESON_OSDBLEND] = {
+		.id = MESON_OSDBLEND,
+		.type = MESON_BLOCK_OSDBLEND,
+		.index = 0,
+		.name = "osd-blend",
+		.ops = &meson_osd_blend_ops,
+	},
+
+	[MESON_VD1_MIF] = {
+		.id = MESON_VD1_MIF,
+		.type = MESON_BLOCK_VIDEO_MIF,
+		.index = 0,
+		.name = "vd1-mif",
+		.ops = &meson_vd_mif_ops,
+	},
+
+	[MESON_VD_AFBC] = {
+		.id = MESON_VD_AFBC,
+		.type = MESON_BLOCK_VIDEO_AFBC,
+		.index = 0,
+		.name = "vd-afbc",
+		.ops = &meson_vd_afbc_ops,
+	},
+
+	[MESON_VD1_SCALER] = {
+		.id = MESON_VD1_SCALER,
+		.type = MESON_BLOCK_VIDEO_SCALER,
+		.index = 0,
+		.name = "vd1-scaler",
+		.ops = &meson_vd_scaler_ops,
+	},
+
+	[MESON_POSTBLEND] = {
+		.id = MESON_POSTBLEND,
+		.type = MESON_BLOCK_POSTBLEND,
+		.index = 0,
+		.name = "postblend",
+		.ops = &meson_vpp_blend_ops,
+	},
+};
+
+static const enum meson_vpu_block_id gx_block_ids[] = {
+	MESON_OSD1_MIF,
+	MESON_OSD_AFBC,
+	MESON_OSD1_SCALER,
+
+	MESON_VD1_MIF,
+	MESON_VD_AFBC,
+	MESON_VD1_SCALER,
+
+	MESON_POSTBLEND,
+};
+
+static const enum meson_vpu_block_id g12_block_ids[] = {
+	MESON_OSD1_MIF,
+	MESON_OSD_AFBC,
+	MESON_OSD1_SCALER,
+
+	MESON_OSDBLEND,
+
+	MESON_VD1_MIF,
+	MESON_VD_AFBC,
+	MESON_VD1_SCALER,
+
+	MESON_POSTBLEND,
+};
+
+static const struct meson_vpu_block_variant gxbb_variant[MESON_MAX_BLOCK] = {
+	[MESON_OSD1_MIF] = { },
+	[MESON_POSTBLEND] = {
+		.caps = BIT(CAP_VPP_BLEND) | BIT(CAP_VPP_BLEND_GXBB),
+	},
+};
+
+static const struct meson_vpu_block_variant gxm_variant[MESON_MAX_BLOCK] = {
+	[MESON_OSD1_MIF] = {
+		.caps = BIT(CAP_OSD_AFBCD) | BIT(CAP_OSD_AFBCD_GXM),
+	},
+	[MESON_OSD_AFBC] = {
+		.caps = BIT(CAP_OSD_AFBCD) | BIT(CAP_OSD_AFBCD_GXM),
+	},
+	[MESON_POSTBLEND] = {
+		.caps = BIT(CAP_VPP_BLEND) | BIT(CAP_VPP_BLEND_GXBB),
+	},
+};
+
+static const struct meson_vpu_block_variant g12_variant[MESON_MAX_BLOCK] = {
+	[MESON_OSD1_MIF] = {
+		.caps = BIT(CAP_OSD_AFBCD) | BIT(CAP_OSD_AFBCD_G12A),
+	},
+	[MESON_OSD_AFBC] = {
+		.caps = BIT(CAP_OSD_AFBCD) | BIT(CAP_OSD_AFBCD_G12A),
+	},
+	[MESON_VD1_MIF] = {
+		.reg_offset = 0x17b0,
+	},
+	[MESON_VD1_SCALER] = {
+		.reg_offset = 0x17b0,
+	},
+	[MESON_POSTBLEND] = {
+		.caps = BIT(CAP_VPP_BLEND) | BIT(CAP_VPP_BLEND_G12A),
+	},
+};
+
+static const enum meson_vpu_block_id osd_plane_blocks[] = {
+	MESON_OSD1_MIF,
+	MESON_OSD_AFBC,
+	MESON_OSD1_SCALER,
+	MESON_OSDBLEND,
+};
+
+static const enum meson_vpu_block_id video_plane_blocks[] = {
+	MESON_VD1_MIF,
+	MESON_VD_AFBC,
+	MESON_VD1_SCALER,
+};
+
+static const struct meson_vpu_plane_desc meson_plane_descs[] = {
+	{
+		.plane_index = 0,
+		.blocks = osd_plane_blocks,
+		.num_blocks = ARRAY_SIZE(osd_plane_blocks),
+	},
+	{
+		.plane_index = 1,
+		.blocks = video_plane_blocks,
+		.num_blocks = ARRAY_SIZE(video_plane_blocks),
+	},
+};
+
+static const enum meson_vpu_block_id meson_common_blocks[] = {
+	MESON_POSTBLEND,
+};
+
+static const struct meson_vpu_pipeline_desc gxbb_pipe_desc = {
+	.name = "gxbb_pipeline",
+	.blocks = gx_block_ids,
+	.num_blocks = ARRAY_SIZE(gx_block_ids),
+	.planes = meson_plane_descs,
+	.num_planes = ARRAY_SIZE(meson_plane_descs),
+	.common_blocks = meson_common_blocks,
+	.num_common_blocks = ARRAY_SIZE(meson_common_blocks),
+};
+
+static const struct meson_vpu_pipeline_desc g12_pipe_desc = {
+	.name = "g12_pipeline",
+	.blocks = g12_block_ids,
+	.num_blocks = ARRAY_SIZE(g12_block_ids),
+	.planes = meson_plane_descs,
+	.num_planes = ARRAY_SIZE(meson_plane_descs),
+	.common_blocks = meson_common_blocks,
+	.num_common_blocks = ARRAY_SIZE(meson_common_blocks),
+};
+
+const struct meson_vpu_data gxbb_vpu_data = {
+	.pipelines = &gxbb_pipe_desc,
+	.num_pipelines = 1,
+	.variants = gxbb_variant,
+};
+
+const struct meson_vpu_data gxm_vpu_data = {
+	.pipelines = &gxbb_pipe_desc,
+	.num_pipelines = 1,
+	.variants = gxm_variant,
+};
+
+const struct meson_vpu_data g12_vpu_data = {
+	.pipelines = &g12_pipe_desc,
+	.num_pipelines = 1,
+	.variants = g12_variant,
+};

-- 
2.53.0

