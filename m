From: =?utf-8?q?Petr_Krac=C3=ADk?= <petrkr@petrkr.net>
Date: Wed, 02 Dec 2026 02:43:27 +0100
Subject: [PATCH RFC] media: i2c: imx415: Add V4L2_CID_DIGITAL_GAIN
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
Message-Id: <20261202-imx415-dgain-v1-1-f9602627cbc8@petrkr.net>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/6tWKk4tykwtVrJSqFYqSi3LLM7MzwNyDHUUlJIzE
 vPSU3UzU4B8JSMDIzNDIKGbmVthYmiqm5KemJmna2BgkGxhmZRoZGGSpATUUlCUmpZZATYuWin
 IzVkpFiJYXJqUlZpcAjJIqbYWAOcRua91AAAA
X-Change-ID: 20261202-imx415-dgain-000c89ba284b
To: Sakari Ailus <sakari.ailus@linux.intel.com>, 
 Michael Riesch <michael.riesch@collabora.com>, 
 Mauro Carvalho Chehab <mchehab@kernel.org>
Cc: linux-media@vger.kernel.org, 
 =?utf-8?q?Petr_Krac=C3=ADk?= <petrkr@petrkr.net>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=5243; i=petrkr@petrkr.net;
 h=from:subject:message-id; bh=M4He/TN/FcPkUtBkIJb9SOwYWFGYsAfpBRUyJOvLEew=;
 b=owGbwMvMwCGcmL3AsYG1kZfxtFoSQzZ/+b56b+uqmnkK21NqXij96rsYyDe/YPuHRV+5mQ+/l
 1Xjd9DsKGVhEOZgkBVTZNm2Q3Pari7n+bOv1xjBzGFlAhnCwMUpABM5HsDw37FD6LSv7/al7juP
 cGe3Gb1a/jHF4ukLlj65F6su+ezd/oKR4ZvUrJD8a6t5O0J2uNcwWQQ/CD0xS6T00l5Ozbzfk4Q
 K9QA=
X-Developer-Key: i=petrkr@petrkr.net; a=openpgp;
 fpr=B6B82996BA8A439F9BD77C32616BA0418005810D
X-Endpoint-Received: by B4 Relay for petrkr@petrkr.net/default with auth_id=1672
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The sensor has a single gain register, GAIN_PCG_0 (0x3090), 0 to 240 in
0.3 dB steps. According to the datasheet, 0 to 30 dB is analogue gain
and 30.3 to 72 dB is 30 dB analogue plus digital gain; there is no
separate digital gain register. The driver only exposes
V4L2_CID_ANALOGUE_GAIN (0..100, 0-30 dB), so the range above 30 dB
cannot be used.

Add V4L2_CID_DIGITAL_GAIN (0..140, 0-42 dB in 0.3 dB steps). As in the
hardware, it applies only on top of the full analogue gain: it is
inactive while ANALOGUE_GAIN is below its maximum, and the register is
programmed with 100 + digital gain only at full analogue gain. Both
controls form a cluster, so the register is written once. The default
of 0 keeps the behaviour for existing users.

Assisted-by: Claude:claude-opus-5-5
Signed-off-by: Petr Kracík <petrkr@petrkr.net>
---
RFC: which way of exposing the digital range is preferred?

Motivation: 30 dB of analogue gain is not enough in low light; at the
maximum exposure the image stays dark. The full 72 dB range fixes that.

Same register layout elsewhere: imx290, imx335 and imx678 limit gain
to the analogue range (79d6b42e139b), imx334 exposes 0..240 as
ANALOGUE_GAIN.

Options:
1) DIGITAL_GAIN applies only at full analogue gain, inactive below
   (this patch).
2) DIGITAL_GAIN > 0 forces full analogue gain.
3) Values are added: again 5 + dgain 5 = 10, still analogue only.
4) 0..240 as ANALOGUE_GAIN, as imx334 does.

I prefer 1, as it matches the hardware and uses the standard inactive
flag.

Tested on SigmaStar SSC338Q (4-lane, 3840x2160).
---
 drivers/media/i2c/imx415.c | 40 +++++++++++++++++++++++++++++++++-------
 1 file changed, 33 insertions(+), 7 deletions(-)

diff --git a/drivers/media/i2c/imx415.c b/drivers/media/i2c/imx415.c
index 7bb27bdf1446..f3feaefcff54 100644
--- a/drivers/media/i2c/imx415.c
+++ b/drivers/media/i2c/imx415.c
@@ -64,6 +64,9 @@
 #define IMX415_AGAIN_MIN	  0
 #define IMX415_AGAIN_MAX	  100
 #define IMX415_AGAIN_STEP	  1
+#define IMX415_DGAIN_MIN	  0
+#define IMX415_DGAIN_MAX	  140
+#define IMX415_DGAIN_STEP	  1
 #define IMX415_BLKLEVEL		  CCI_REG16_LE(0x30e2)
 #define IMX415_BLKLEVEL_DEFAULT	  50
 #define IMX415_TPG_EN_DUOUT	  CCI_REG8(0x30e4)
@@ -565,6 +568,11 @@ struct imx415 {
 	struct v4l2_ctrl *hflip;
 	struct v4l2_ctrl *vflip;
 	struct v4l2_ctrl *exposure;
+	/* gain cluster, both in GAIN_PCG_0 */
+	struct {
+		struct v4l2_ctrl *again;
+		struct v4l2_ctrl *dgain;
+	};
 
 	unsigned int cur_mode;
 	unsigned int num_data_lanes;
@@ -712,6 +720,11 @@ static int imx415_s_ctrl(struct v4l2_ctrl *ctrl)
 					 sensor->exposure->default_value);
 	}
 
+	/* digital gain applies only on top of the full analogue gain */
+	if (ctrl->id == V4L2_CID_ANALOGUE_GAIN)
+		v4l2_ctrl_activate(sensor->dgain,
+				   sensor->again->val == IMX415_AGAIN_MAX);
+
 	if (!pm_runtime_get_if_in_use(sensor->dev))
 		return 0;
 
@@ -736,9 +749,14 @@ static int imx415_s_ctrl(struct v4l2_ctrl *ctrl)
 		break;
 
 	case V4L2_CID_ANALOGUE_GAIN:
-		/* analogue gain in 0.3 dB step size */
+		/*
+		 * Cluster master, also called for DIGITAL_GAIN. GAIN_PCG_0 is
+		 * analogue gain up to 30 dB with digital gain on top of it.
+		 */
 		ret = cci_write(sensor->regmap, IMX415_GAIN_PCG_0,
-				ctrl->val, NULL);
+				sensor->again->val == IMX415_AGAIN_MAX ?
+				IMX415_AGAIN_MAX + sensor->dgain->val :
+				sensor->again->val, NULL);
 		break;
 
 	case V4L2_CID_HFLIP:
@@ -790,7 +808,7 @@ static int imx415_ctrls_init(struct imx415 *sensor)
 	if (ret < 0)
 		return ret;
 
-	v4l2_ctrl_handler_init(&sensor->ctrls, 10);
+	v4l2_ctrl_handler_init(&sensor->ctrls, 11);
 
 	for (i = 0; i < ARRAY_SIZE(link_freq_menu_items); ++i) {
 		if (lane_rate == link_freq_menu_items[i] * 2)
@@ -814,10 +832,16 @@ static int imx415_ctrls_init(struct imx415 *sensor)
 					     V4L2_CID_EXPOSURE, 4,
 					     exposure_max, 1, exposure_max);
 
-	v4l2_ctrl_new_std(&sensor->ctrls, &imx415_ctrl_ops,
-			  V4L2_CID_ANALOGUE_GAIN, IMX415_AGAIN_MIN,
-			  IMX415_AGAIN_MAX, IMX415_AGAIN_STEP,
-			  IMX415_AGAIN_MIN);
+	sensor->again = v4l2_ctrl_new_std(&sensor->ctrls, &imx415_ctrl_ops,
+					  V4L2_CID_ANALOGUE_GAIN,
+					  IMX415_AGAIN_MIN, IMX415_AGAIN_MAX,
+					  IMX415_AGAIN_STEP, IMX415_AGAIN_MIN);
+
+	/* digital gain on top of the full analogue gain, 0.3 dB steps */
+	sensor->dgain = v4l2_ctrl_new_std(&sensor->ctrls, &imx415_ctrl_ops,
+					  V4L2_CID_DIGITAL_GAIN,
+					  IMX415_DGAIN_MIN, IMX415_DGAIN_MAX,
+					  IMX415_DGAIN_STEP, IMX415_DGAIN_MIN);
 
 	hblank_min = (cur_mode->hmax_min[sensor->num_data_lanes == 2 ? 0 : 1] *
 		      IMX415_HMAX_MULTIPLIER) - IMX415_PIXEL_ARRAY_WIDTH;
@@ -857,6 +881,8 @@ static int imx415_ctrls_init(struct imx415 *sensor)
 		v4l2_ctrl_handler_free(&sensor->ctrls);
 		return sensor->ctrls.error;
 	}
+	v4l2_ctrl_cluster(2, &sensor->again);	/* again + dgain */
+	sensor->dgain->flags |= V4L2_CTRL_FLAG_INACTIVE;
 	sensor->subdev.ctrl_handler = &sensor->ctrls;
 
 	return 0;

---
base-commit: 693c2e04e3f1d4c59af236e1211b7b8cb165a790
change-id: 20261202-imx415-dgain-000c89ba284b

Best regards,
--  
Petr Kracík <petrkr@petrkr.net>

