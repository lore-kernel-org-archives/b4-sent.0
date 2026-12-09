From: Hermes Wu <Hermes.wu@ite.com.tw>
Subject: [PATCH 0/5] media: i2c: it6625: fix link rate, CEC and HPD
 handling
Date: Wed, 09 Dec 2026 13:10:16 +0800
Message-Id: <20261209-upstream-it6625-link-freq-fix-v1-0-01d5e1313154@ite.com.tw>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIALniGGsC/x2MQQqDMBAAvyJ7dsFEEqtfEQ+hrrpYo260FMS/u
 /QyMHOYCxIJU4Imu0Doy4nXqGLyDN5TiCMh9+pgC+uNAs8tHUJhQT68tw4/HGcchHYc+IfuVZe
 mCq6wNYE+NiHN/3/b3fcDWohW128AAAA=
X-Change-ID: 20261202-upstream-it6625-link-freq-fix-589317a5029e
To: Hermes Wu <Hermes.Wu@ite.com.tw>, 
 Mauro Carvalho Chehab <mchehab@kernel.org>, 
 Hans Verkuil <hverkuil+cisco@kernel.org>
Cc: linux-media@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Hermes Wu <Hermes.wu@ite.com.tw>
X-Mailer: b4 0.14.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796793020; l=2096;
 i=Hermes.wu@ite.com.tw; s=20241230; h=from:subject:message-id;
 bh=nz5SgZziWNC7YJtgmskyAirGP3JoxZjfv5nQbMX2wcU=;
 b=Zeyq/+2XT00k/7BnB3Thnv21cx7AMiPdTShOvwGeGkN8Ey44TOlN3AjV5xLbop7N4dAjk/U8J
 l07g6eMzG2cDezIcO1cR7d/L2JzCy4X9pCkgOv1HblC4F0X9lQT9r1q
X-Developer-Key: i=Hermes.wu@ite.com.tw; a=ed25519;
 pk=qho5Dawp2WWj9CGyjtJ6/Y10xH8odjRdS6SXDaDAerU=
X-Endpoint-Received: by B4 Relay for Hermes.wu@ite.com.tw/20241230 with auth_id=310
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The IT6625 driver reports a fixed V4L2_CID_LINK_FREQ, but the firmware
sets the MIPI rate from the HDMI pixel clock and the output format, so
CSI-2 receivers configure their PHY for the wrong rate in most modes.

Patch 1 fixes that: it reports the link frequency through
.get_mbus_config(), calculated from the pixel clock the firmware measures
on the HDMI input, and drops the fixed control.

Patch 2 adds a V4L2_CID_PIXEL_RATE control for receivers that read the
pixel rate directly instead of using v4l2_get_link_freq(), such as
rkisp1, sun6i-mipi-csi2 and qcom-camss.

Patch 3 fixes an older race on remove: a VIDIOC_S_EDID that arrives
before the subdev is unregistered can queue the HPD work again after
remove has cancelled it.

Patches 4 and 5 fix the CEC interrupt handling. Patch 4 reports the
transmit status before a received message is delivered, so a reply that
arrives in the same interrupt is matched to its transmit. Patch 5 drops
a received message whose I2C read failed instead of delivering it with
a zeroed buffer.

Tested on a Raspberry Pi 5 (rp1-cfe) with 1080p60 and 720p60 UYVY input
on four D-PHY lanes, on a 6.12 kernel with the series adapted to it:
the calculated rate follows the input, and with the matching rate
rp1-cfe no longer discards packets with corrupted headers. C-PHY and
split mode were not tested.

Signed-off-by: Hermes Wu <Hermes.wu@ite.com.tw>
---
Hermes Wu (5):
      media: i2c: it6625: report the real CSI-2 link frequency
      media: i2c: it6625: add a pixel rate control
      media: i2c: it6625: keep the HPD work disabled on remove
      media: i2c: it6625: complete CEC transmits before delivering received messages
      media: i2c: it6625: don't deliver a CEC message that failed to read

 drivers/media/i2c/it6625.c | 146 ++++++++++++++++++++++++++++++---------------
 1 file changed, 98 insertions(+), 48 deletions(-)
---
base-commit: fd568e1139cc43b39fad1108463d1f7681d82ce2
change-id: 20261202-upstream-it6625-link-freq-fix-589317a5029e

Best regards,
-- 
Hermes Wu <Hermes.wu@ite.com.tw>

