From: Hermes Wu <Hermes.wu@ite.com.tw>
Date: Mon, 14 Dec 2026 11:56:46 +0800
Subject: [PATCH v2 2/6] media: i2c: it6625: add a pixel rate control
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261214-upstream-it6625-link-freq-fix-v2-2-0054c464554d@ite.com.tw>
References: <20261214-upstream-it6625-link-freq-fix-v2-0-0054c464554d@ite.com.tw>
In-Reply-To: <20261214-upstream-it6625-link-freq-fix-v2-0-0054c464554d@ite.com.tw>
To: Hermes Wu <Hermes.Wu@ite.com.tw>, 
 Mauro Carvalho Chehab <mchehab@kernel.org>, 
 Hans Verkuil <hverkuil+cisco@kernel.org>
Cc: linux-media@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Hermes Wu <Hermes.wu@ite.com.tw>
X-Mailer: b4 0.14.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797220609; l=3425;
 i=Hermes.wu@ite.com.tw; s=20241230; h=from:subject:message-id;
 bh=PPYeXzzV0boV2/ce0a2US/bYUMRgGRZ0frrawDnSXfo=;
 b=EWA5Z/c15PWSAAgb9xCsu+a2aA5PtIyFDi5Yx40xNRpDnHOzDKNegwWO11+zBBXmpON9Jy1bM
 DiixjOcmvCsDejFbYO/gqgzLa/GPhudbWQtchO2OPZBjmFcWZQWB3JN
X-Developer-Key: i=Hermes.wu@ite.com.tw; a=ed25519;
 pk=qho5Dawp2WWj9CGyjtJ6/Y10xH8odjRdS6SXDaDAerU=
X-Endpoint-Received: by B4 Relay for Hermes.wu@ite.com.tw/20241230 with auth_id=310
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Some CSI-2 receivers, such as rkisp1, sun6i-mipi-csi2 and qcom-camss,
read V4L2_CID_PIXEL_RATE from the transmitter directly instead of using
v4l2_get_link_freq(). The driver has no such control, so it can't be
used with them.

Add a read-only V4L2_CID_PIXEL_RATE control that follows the pixel clock
the firmware reports for the HDMI input. In split mode each output port
carries half of the image, so the control reports half of that rate.
Input-change updates clear the control when no stable input is
observed.

Signed-off-by: Hermes Wu <Hermes.wu@ite.com.tw>
---
 drivers/media/i2c/it6625.c | 35 +++++++++++++++++++++++++++++++++--
 1 file changed, 33 insertions(+), 2 deletions(-)

diff --git a/drivers/media/i2c/it6625.c b/drivers/media/i2c/it6625.c
index 62bb8bd91077cf032f8c00ab4459c35329c3866d..34d3c44d1b30e39f9870e9da63658e2c4666a35e 100644
--- a/drivers/media/i2c/it6625.c
+++ b/drivers/media/i2c/it6625.c
@@ -336,6 +336,7 @@ struct it6625 {
 	struct v4l2_ctrl *ctrl_audio_sampling_rate;
 	struct v4l2_ctrl *ctrl_audio_present;
 	struct v4l2_ctrl *ctrl_audio_type;
+	struct v4l2_ctrl *ctrl_pixel_rate;
 
 	struct delayed_work hpd_delayed_work;
 
@@ -1169,6 +1170,25 @@ static int it6625_audio_event(struct it6625 *it6625)
 	return ret;
 }
 
+/*
+ * Pixel rate on each output port: the pixel clock the firmware measures
+ * on the HDMI input, halved in split mode where each port carries half
+ * of the image; 0 without a stable input.
+ */
+static int it6625_s_ctrl_pixel_rate(struct v4l2_subdev *sd)
+{
+	struct it6625 *it6625 = sd_to_6625(sd);
+	u64 pclk = 0;
+
+	if (!no_signal(it6625)) {
+		scoped_guard(mutex, &it6625->it6625_lock)
+			pclk = it6625_get_pclk(it6625);
+	}
+
+	return v4l2_ctrl_s_ctrl_int64(it6625->ctrl_pixel_rate,
+				      div_u64(pclk, it6625->port_num));
+}
+
 static int it6625_v4l2_sd_ctrl_update(struct v4l2_subdev *sd)
 {
 	int ret;
@@ -1177,7 +1197,11 @@ static int it6625_v4l2_sd_ctrl_update(struct v4l2_subdev *sd)
 	if (ret)
 		return ret;
 
-	return it6625_audio_event(sd_to_6625(sd));
+	ret = it6625_audio_event(sd_to_6625(sd));
+	if (ret)
+		return ret;
+
+	return it6625_s_ctrl_pixel_rate(sd);
 }
 
 static int it6625_enable_stream_locked(struct it6625 *it6625, bool enable)
@@ -1410,6 +1434,10 @@ static void it6625_irq_format_change(struct it6625 *it6625)
 	};
 	int ret;
 
+	ret = it6625_s_ctrl_pixel_rate(sd);
+	if (ret)
+		v4l2_dbg(1, debug, sd, "Failed to update the pixel rate");
+
 	/* the audio rate is only valid while the video is stable */
 	it6625_audio_event(it6625);
 
@@ -2169,7 +2197,7 @@ static int it6625_v4l2_init_controls(struct v4l2_subdev *sd)
 	struct it6625 *it6625 = sd_to_6625(sd);
 	struct v4l2_ctrl_handler *hdl = &it6625->hdl;
 
-	v4l2_ctrl_handler_init(hdl, 4);
+	v4l2_ctrl_handler_init(hdl, 5);
 
 	it6625->ctrl_5v_detect =
 		v4l2_ctrl_new_std(hdl, NULL, V4L2_CID_DV_RX_POWER_PRESENT,
@@ -2185,6 +2213,9 @@ static int it6625_v4l2_init_controls(struct v4l2_subdev *sd)
 		v4l2_ctrl_new_std_menu(hdl, NULL, V4L2_CID_DV_RX_AUDIO_TYPE,
 				       V4L2_DV_RX_AUDIO_TYPE_ONE_BIT, 0,
 				       V4L2_DV_RX_AUDIO_TYPE_LPCM);
+	it6625->ctrl_pixel_rate =
+		v4l2_ctrl_new_std(hdl, NULL, V4L2_CID_PIXEL_RATE, 0, INT_MAX, 1,
+				  0);
 	if (hdl->error) {
 		v4l2_err(sd, "Failed to initialize controls");
 		v4l2_ctrl_handler_free(hdl);

-- 
2.34.1

