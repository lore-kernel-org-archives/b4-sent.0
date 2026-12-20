From: Jialin Yang <zeshimengxin71453@gmail.com>
To: Sakari Ailus <sakari.ailus@linux.intel.com>, 
 Arec Kao <arec.kao@intel.com>, Mauro Carvalho Chehab <mchehab@kernel.org>, 
 linux-media@vger.kernel.org, linux-kernel@vger.kernel.org
Cc: Jialin Yang <zeshimengxin71453@gmail.com>
Subject: [PATCH v3 1/2] media: i2c: ov13b10: implement get_selection pad op
Date: Mon, 21 Dec 2026 01:55:00 +0800
Message-Id: <20261220-ov13b10-ov8856-get-selection-v3-1-4ac935296ce1@gmail.com>
In-Reply-To: <20261220-ov13b10-ov8856-get-selection-v3-0-4ac935296ce1@gmail.com>
References: <20261220-ov13b10-ov8856-get-selection-v3-0-4ac935296ce1@gmail.com>
X-Mailer: b4 0.16.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
MIME-Version: 1.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797789299; l=7322;
 i=zeshimengxin71453@gmail.com; s=20261218; h=from:subject:message-id;
 bh=MMonhdTP+yJ7qi/MMmL7J5Vsb+uRSy8VDW5qRBxXmV4=;
 b=XY48Kg98mkr25txbDlSqxDWcfrZoJ1H5xGfLZj9BtorgAAoU6iE/R4IDBQ2Mydoc/jQ0Ojg14
 QK0pInI1mFMBbsxhebreaPqTSrhyTXoMpW2HZo2vjWgAtzS7JDWY4qb
X-Developer-Key: i=zeshimengxin71453@gmail.com; a=ed25519;
 pk=xGA/zC6CKBm/ULj4hGbl9eLGeKlmdx5kfHaEtEOCjVI=
X-Endpoint-Received: by B4 Relay for zeshimengxin71453@gmail.com/20261218 with auth_id=1923
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Implement the V4L2 subdev get_selection pad operation for the OV13B10
sensor, reporting V4L2_SEL_TGT_NATIVE_SIZE, V4L2_SEL_TGT_CROP_BOUNDS,
V4L2_SEL_TGT_CROP_DEFAULT and per-mode V4L2_SEL_TGT_CROP for both active
and try states.

The native size is the full 4240x3152 pixel array and the default crop
bounds are the 4208x3120 active area starting at (16, 16).  Each mode's
crop rectangle is derived from that mode's sensor window registers
(0x3800..0x3814) in native array coordinates.  Initialize the try crop
in ov13b10_open() and update it on V4L2_SUBDEV_FORMAT_TRY in
ov13b10_set_pad_format().

Without get_selection, libcamera logs ENOTTY for targets 2/1/0
(CROP_BOUNDS, CROP_DEFAULT, CROP) and falls back to guessed pixel array
dimensions.

Signed-off-by: Jialin Yang <zeshimengxin71453@gmail.com>
---
Changes in v3:
- Updated ov13b10_get_selection() to accept the new
  const struct v4l2_subdev_client_info *ci parameter in
  media-committers.git next, fixing the build error reported by kernel
  test robot.
- v2: https://lore.kernel.org/r/20261218-ov13b10-ov8856-get-selection-v2-0-c137ffb247a5@gmail.com/

Changes in v2:
- Rebased onto media-committers.git next at
  <fe39b5f0500489dd8ee38ba4ad149ce3d081f4fa> as requested by the media CI
  robot.
- Resent without mail-client line wrapping; no functional changes from v1.
- v1: https://lore.kernel.org/r/CAJ5MVFJB=-uNBm2gErKXbzoZgoEpFV14bJtzFVdc+F=o8RUSAA@mail.gmail.com/

 drivers/media/i2c/ov13b10.c | 92 ++++++++++++++++++++++++++++++++++++-
 1 file changed, 91 insertions(+), 1 deletion(-)

diff --git a/drivers/media/i2c/ov13b10.c b/drivers/media/i2c/ov13b10.c
index 59e94b2..64d4d4d 100644
--- a/drivers/media/i2c/ov13b10.c
+++ b/drivers/media/i2c/ov13b10.c
@@ -81,6 +81,14 @@
 /* Vertical Window Offset */
 #define OV13B10_REG_V_WIN_OFFSET	0x3813
 
+/* Pixel array geometry (full 4240x3152 array, 4208x3120 active area) */
+#define OV13B10_NATIVE_WIDTH		4240
+#define OV13B10_NATIVE_HEIGHT		3152
+#define OV13B10_PIXEL_ARRAY_LEFT	16
+#define OV13B10_PIXEL_ARRAY_TOP		16
+#define OV13B10_PIXEL_ARRAY_WIDTH	4208
+#define OV13B10_PIXEL_ARRAY_HEIGHT	3120
+
 struct ov13b10_reg {
 	u16 address;
 	u8 val;
@@ -116,6 +124,9 @@ struct ov13b10_mode {
 	/* Pixels per line in current mode */
 	u32 ppl;
 
+	/* Analog crop rectangle in native array coordinates */
+	struct v4l2_rect crop;
+
 	/* Default register values */
 	struct ov13b10_reg_list reg_list;
 };
@@ -615,6 +626,12 @@ static const struct ov13b10_mode supported_4_lanes_modes[] = {
 		.vts_def = OV13B10_VTS_30FPS,
 		.vts_min = OV13B10_VTS_30FPS,
 		.ppl = 4704,
+		.crop = {
+			.left = 16,
+			.top = 16,
+			.width = 4208,
+			.height = 3120,
+		},
 		.reg_list = {
 			.num_of_regs = ARRAY_SIZE(mode_4208x3120_regs),
 			.regs = mode_4208x3120_regs,
@@ -627,6 +644,12 @@ static const struct ov13b10_mode supported_4_lanes_modes[] = {
 		.vts_def = OV13B10_VTS_30FPS,
 		.vts_min = OV13B10_VTS_30FPS,
 		.ppl = 4704,
+		.crop = {
+			.left = 40,
+			.top = 16,
+			.width = 4160,
+			.height = 3120,
+		},
 		.reg_list = {
 			.num_of_regs = ARRAY_SIZE(mode_4160x3120_regs),
 			.regs = mode_4160x3120_regs,
@@ -639,6 +662,12 @@ static const struct ov13b10_mode supported_4_lanes_modes[] = {
 		.vts_def = OV13B10_VTS_30FPS,
 		.vts_min = OV13B10_VTS_30FPS,
 		.ppl = 4704,
+		.crop = {
+			.left = 40,
+			.top = 406,
+			.width = 4160,
+			.height = 2340,
+		},
 		.reg_list = {
 			.num_of_regs = ARRAY_SIZE(mode_4160x2340_regs),
 			.regs = mode_4160x2340_regs,
@@ -651,6 +680,12 @@ static const struct ov13b10_mode supported_4_lanes_modes[] = {
 		.vts_def = OV13B10_VTS_60FPS,
 		.vts_min = OV13B10_VTS_60FPS,
 		.ppl = 4704,
+		.crop = {
+			.left = 16,
+			.top = 16,
+			.width = 4208,
+			.height = 3120,
+		},
 		.reg_list = {
 			.num_of_regs = ARRAY_SIZE(mode_2104x1560_regs),
 			.regs = mode_2104x1560_regs,
@@ -663,6 +698,12 @@ static const struct ov13b10_mode supported_4_lanes_modes[] = {
 		.vts_def = OV13B10_VTS_60FPS,
 		.vts_min = OV13B10_VTS_60FPS,
 		.ppl = 4704,
+		.crop = {
+			.left = 40,
+			.top = 406,
+			.width = 4160,
+			.height = 2340,
+		},
 		.reg_list = {
 			.num_of_regs = ARRAY_SIZE(mode_2080x1170_regs),
 			.regs = mode_2080x1170_regs,
@@ -676,6 +717,12 @@ static const struct ov13b10_mode supported_4_lanes_modes[] = {
 		.vts_min = OV13B10_VTS_120FPS,
 		.link_freq_index = OV13B10_LINK_FREQ_INDEX_0,
 		.ppl = 4664,
+		.crop = {
+			.left = 754,
+			.top = 854,
+			.width = 2728,
+			.height = 1536,
+		},
 		.reg_list = {
 			.num_of_regs = ARRAY_SIZE(mode_1364x768_120fps_regs),
 			.regs = mode_1364x768_120fps_regs,
@@ -692,6 +739,12 @@ static const struct ov13b10_mode supported_2_lanes_modes[] = {
 		.vts_min = OV13B10_VTS_60FPS,
 		.link_freq_index = OV13B10_LINK_FREQ_INDEX_0,
 		.ppl = 2352,
+		.crop = {
+			.left = 16,
+			.top = 16,
+			.width = 4208,
+			.height = 3120,
+		},
 		.reg_list = {
 			.num_of_regs =
 				ARRAY_SIZE(mode_2lanes_2104x1560_60fps_regs),
@@ -854,7 +907,7 @@ static int ov13b10_open(struct v4l2_subdev *sd, struct v4l2_subdev_fh *fh)
 	try_fmt->code = MEDIA_BUS_FMT_SGRBG10_1X10;
 	try_fmt->field = V4L2_FIELD_NONE;
 
-	/* No crop or compose */
+	*v4l2_subdev_state_get_crop(fh->state, 0) = default_mode->crop;
 	mutex_unlock(&ov13b->mutex);
 
 	return 0;
@@ -1146,6 +1199,7 @@ ov13b10_set_pad_format(struct v4l2_subdev *sd,
 	if (fmt->which == V4L2_SUBDEV_FORMAT_TRY) {
 		framefmt = v4l2_subdev_state_get_format(sd_state, fmt->pad);
 		*framefmt = fmt->format;
+		*v4l2_subdev_state_get_crop(sd_state, fmt->pad) = mode->crop;
 	} else {
 		ov13b->cur_mode = mode;
 		__v4l2_ctrl_s_ctrl(ov13b->link_freq, mode->link_freq_index);
@@ -1171,6 +1225,41 @@ ov13b10_set_pad_format(struct v4l2_subdev *sd,
 	return 0;
 }
 
+static int ov13b10_get_selection(struct v4l2_subdev *sd,
+				 const struct v4l2_subdev_client_info *ci,
+				 struct v4l2_subdev_state *sd_state,
+				 struct v4l2_subdev_selection *sel)
+{
+	struct ov13b10 *ov13b = to_ov13b10(sd);
+
+	switch (sel->target) {
+	case V4L2_SEL_TGT_CROP:
+		mutex_lock(&ov13b->mutex);
+		if (sel->which == V4L2_SUBDEV_FORMAT_TRY)
+			sel->r = *v4l2_subdev_state_get_crop(sd_state,
+							     sel->pad);
+		else
+			sel->r = ov13b->cur_mode->crop;
+		mutex_unlock(&ov13b->mutex);
+		return 0;
+	case V4L2_SEL_TGT_NATIVE_SIZE:
+		sel->r.left = 0;
+		sel->r.top = 0;
+		sel->r.width = OV13B10_NATIVE_WIDTH;
+		sel->r.height = OV13B10_NATIVE_HEIGHT;
+		return 0;
+	case V4L2_SEL_TGT_CROP_DEFAULT:
+	case V4L2_SEL_TGT_CROP_BOUNDS:
+		sel->r.left = OV13B10_PIXEL_ARRAY_LEFT;
+		sel->r.top = OV13B10_PIXEL_ARRAY_TOP;
+		sel->r.width = OV13B10_PIXEL_ARRAY_WIDTH;
+		sel->r.height = OV13B10_PIXEL_ARRAY_HEIGHT;
+		return 0;
+	}
+
+	return -EINVAL;
+}
+
 /* Verify chip ID */
 static int ov13b10_identify_module(struct ov13b10 *ov13b)
 {
@@ -1343,6 +1432,7 @@ static const struct v4l2_subdev_pad_ops ov13b10_pad_ops = {
 	.enum_mbus_code = ov13b10_enum_mbus_code,
 	.get_fmt = ov13b10_get_pad_format,
 	.set_fmt = ov13b10_set_pad_format,
+	.get_selection = ov13b10_get_selection,
 	.enum_frame_size = ov13b10_enum_frame_size,
 };
 
-- 
2.56.1


