From: Hermes Wu <Hermes.wu@ite.com.tw>
Date: Mon, 14 Dec 2026 11:56:45 +0800
Subject: [PATCH v2 1/6] media: i2c: it6625: report the real CSI-2 link
 frequency
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261214-upstream-it6625-link-freq-fix-v2-1-0054c464554d@ite.com.tw>
References: <20261214-upstream-it6625-link-freq-fix-v2-0-0054c464554d@ite.com.tw>
In-Reply-To: <20261214-upstream-it6625-link-freq-fix-v2-0-0054c464554d@ite.com.tw>
To: Hermes Wu <Hermes.Wu@ite.com.tw>, 
 Mauro Carvalho Chehab <mchehab@kernel.org>, 
 Hans Verkuil <hverkuil+cisco@kernel.org>
Cc: linux-media@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Hermes Wu <Hermes.wu@ite.com.tw>
X-Mailer: b4 0.14.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797220609; l=6158;
 i=Hermes.wu@ite.com.tw; s=20241230; h=from:subject:message-id;
 bh=rj1YRLFSyzSemOI2UaMFJgU0O/+Z2SXr7ZOaB2trNmE=;
 b=ldxnVK1Y8YdpyRbp3T/f586SuAZs36sXOCV0jpERbRsJLf5Jnyf4JrcrDeX2MCaeFLlv4NySB
 rPqOBhbzGRpDLP2s5ANH5/aUf3JB8T0QVksJ0h+agrnnWNNDhJkPSPZ
X-Developer-Key: i=Hermes.wu@ite.com.tw; a=ed25519;
 pk=qho5Dawp2WWj9CGyjtJ6/Y10xH8odjRdS6SXDaDAerU=
X-Endpoint-Received: by B4 Relay for Hermes.wu@ite.com.tw/20241230 with auth_id=310
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The IT6625 firmware sets the MIPI output rate from the input pixel clock
and the output format, but the driver reports a fixed V4L2_CID_LINK_FREQ
of 445.5 MHz (the 1080p60 RGB888 four-lane D-PHY rate), or 2.5 GHz for
three-trio C-PHY. Receivers that configure their PHY from
v4l2_get_link_freq() therefore pick the wrong rate whenever the actual
rate differs; 1080p60 UYVY8_1X16 on four lanes, for instance, runs at
about 297 MHz.

Report the link frequency through .get_mbus_config(), as
Documentation/driver-api/media/tx-rx.rst recommends for transmitters
without a user-configurable link frequency. Calculate it from the pixel
clock the firmware reports for the HDMI input, rather than from the
configured DV timings, which are never programmed into the chip; from
the active format; from the number of lanes or trios; and from split
mode, where each port carries half of the image at half the rate. Report
no link frequency while there is no stable input. Drop the fixed
link-frequency control, which no longer matches the bus.

Fixes: 142e5f00bd57 ("media: i2c: add driver for ITE IT6625/IT6626")
Signed-off-by: Hermes Wu <Hermes.wu@ite.com.tw>
---
 drivers/media/i2c/it6625.c | 74 +++++++++++++++++++++++++++++-----------------
 1 file changed, 47 insertions(+), 27 deletions(-)

diff --git a/drivers/media/i2c/it6625.c b/drivers/media/i2c/it6625.c
index 76d80bc72d9a6aea40615ee8391481a4109393b5..62bb8bd91077cf032f8c00ab4459c35329c3866d 100644
--- a/drivers/media/i2c/it6625.c
+++ b/drivers/media/i2c/it6625.c
@@ -12,6 +12,7 @@
 #include <linux/i2c.h>
 #include <linux/interrupt.h>
 #include <linux/kernel.h>
+#include <linux/math64.h>
 #include <linux/module.h>
 #include <linux/of_graph.h>
 #include <linux/regmap.h>
@@ -335,7 +336,6 @@ struct it6625 {
 	struct v4l2_ctrl *ctrl_audio_sampling_rate;
 	struct v4l2_ctrl *ctrl_audio_present;
 	struct v4l2_ctrl *ctrl_audio_type;
-	struct v4l2_ctrl *ctrl_link_freq;
 
 	struct delayed_work hpd_delayed_work;
 
@@ -399,22 +399,6 @@ struct it6625 {
 	struct delayed_work audio_refresh_work;
 };
 
-/*
- * Reported link frequency for every topology except the reference
- * exception below: D-PHY (any lane count) and one-/two-trio C-PHY.
- */
-static const s64 it6625_link_freq_default[] = {
-	445500000,
-};
-
-/*
- * IT6626 C-PHY, three trios: the confirmed hardware max C-PHY
- * capability, tested single-port/three-trio.
- */
-static const s64 it6626_cphy_3trio_link_freq[] = {
-	2500000000LL,
-};
-
 /*
  * Shared cap for every topology except the reference exception below:
  * IT6625 (no C-PHY support at all), IT6626 running D-PHY, and IT6626
@@ -462,11 +446,12 @@ it6625_get_timings_cap(struct it6625 *it6625)
 
 static const struct it6625_format_info {
 	u8 csi_format;
+	u8 bpp;
 	u32 mbus_fmt_code;
 } it6625_formats[] = {
-	{ CSI_YUV422_8b, MEDIA_BUS_FMT_UYVY8_1X16 },
-	{ CSI_RGB888, MEDIA_BUS_FMT_RGB888_1X24 },
-	{ CSI_YUV444_8b, MEDIA_BUS_FMT_YUV8_1X24 },
+	{ CSI_YUV422_8b, 16, MEDIA_BUS_FMT_UYVY8_1X16 },
+	{ CSI_RGB888, 24, MEDIA_BUS_FMT_RGB888_1X24 },
+	{ CSI_YUV444_8b, 24, MEDIA_BUS_FMT_YUV8_1X24 },
 };
 
 static inline int it6625_csi_format_idx(u8 csi_format)
@@ -489,6 +474,23 @@ static inline int it6625_csi_mbus_code_idx(u32 mbus_fmt_code)
 	return -EINVAL;
 }
 
+/*
+ * The firmware sets the MIPI rate from the HDMI pixel clock and the
+ * output format; report the matching link frequency as described in
+ * Documentation/driver-api/media/tx-rx.rst. In split mode each port
+ * carries half of the image at half the rate.
+ */
+static u64 it6625_link_freq(const struct it6625 *it6625, u64 pixelclock,
+			    unsigned int bpp)
+{
+	if (it6625->bus_type == V4L2_MBUS_CSI2_CPHY)
+		return div_u64(pixelclock * bpp * 7,
+			       32 * it6625->csi_lanes * it6625->port_num);
+
+	return div_u64(pixelclock * bpp,
+		       2 * it6625->csi_lanes * it6625->port_num);
+}
+
 static inline struct it6625 *sd_to_6625(struct v4l2_subdev *sd)
 {
 	return container_of(sd, struct it6625, sd);
@@ -1826,13 +1828,37 @@ static int it6625_get_mbus_config(struct v4l2_subdev *sd,
 				  struct v4l2_mbus_config *cfg)
 {
 	struct it6625 *it6625 = sd_to_6625(sd);
+	struct v4l2_subdev_state *state;
+	unsigned int bpp;
+	u64 pclk = 0;
+	u32 code;
+	int idx;
 
 	if (pad != 0)
 		return -EINVAL;
 
+	/*
+	 * .get_mbus_config isn't core-locked. Keep the active state locked
+	 * until the pixel clock has been read, so that the format and the
+	 * clock come from the same configuration.
+	 */
+	state = v4l2_subdev_lock_and_get_active_state(sd);
+	code = v4l2_subdev_state_get_format(state, 0)->code;
+	idx = it6625_csi_mbus_code_idx(code);
+	if (idx < 0)
+		idx = 0;
+	bpp = it6625_formats[idx].bpp;
+
+	if (!no_signal(it6625)) {
+		scoped_guard(mutex, &it6625->it6625_lock)
+			pclk = it6625_get_pclk(it6625);
+	}
+	v4l2_subdev_unlock_state(state);
+
 	cfg->type = it6625->bus_type;
 	cfg->bus.mipi_csi2.flags = 0;
 	cfg->bus.mipi_csi2.num_data_lanes = it6625->csi_lanes;
+	cfg->link_freq = pclk ? it6625_link_freq(it6625, pclk, bpp) : 0;
 
 	return 0;
 }
@@ -2142,10 +2168,8 @@ static int it6625_v4l2_init_controls(struct v4l2_subdev *sd)
 {
 	struct it6625 *it6625 = sd_to_6625(sd);
 	struct v4l2_ctrl_handler *hdl = &it6625->hdl;
-	bool cphy_3trio = it6625->bus_type == V4L2_MBUS_CSI2_CPHY &&
-			   it6625->csi_lanes == 3;
 
-	v4l2_ctrl_handler_init(hdl, 5);
+	v4l2_ctrl_handler_init(hdl, 4);
 
 	it6625->ctrl_5v_detect =
 		v4l2_ctrl_new_std(hdl, NULL, V4L2_CID_DV_RX_POWER_PRESENT,
@@ -2161,10 +2185,6 @@ static int it6625_v4l2_init_controls(struct v4l2_subdev *sd)
 		v4l2_ctrl_new_std_menu(hdl, NULL, V4L2_CID_DV_RX_AUDIO_TYPE,
 				       V4L2_DV_RX_AUDIO_TYPE_ONE_BIT, 0,
 				       V4L2_DV_RX_AUDIO_TYPE_LPCM);
-	it6625->ctrl_link_freq =
-		v4l2_ctrl_new_int_menu(hdl, NULL, V4L2_CID_LINK_FREQ, 0, 0,
-				       cphy_3trio ? it6626_cphy_3trio_link_freq :
-						    it6625_link_freq_default);
 	if (hdl->error) {
 		v4l2_err(sd, "Failed to initialize controls");
 		v4l2_ctrl_handler_free(hdl);

-- 
2.34.1

