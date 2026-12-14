From: Hermes Wu <Hermes.wu@ite.com.tw>
Subject: [PATCH v2 0/6] media: i2c: it6625: fix link rate, CEC and HPD
 handling
Date: Mon, 14 Dec 2026 11:56:44 +0800
Message-Id: <20261214-upstream-it6625-link-freq-fix-v2-0-0054c464554d@ite.com.tw>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAPxoH2sC/4WNwQ6CMBBEf4Xs2SVtsSic/A/DgcAiG4ViW1FD+
 HdXEs9mkkneHN4sEMgzBSiTBTzNHNiNAmaXQNPX44WQW2EwyuRaCh9TiJ7qATnmubF44/GKnac
 7dvxCeywyfaitMgWBOCZPMm/+cyXcc4jOv7e7WX/Xn7n4Y541KlS6taQzid2fOFLauCGNT6jWd
 f0ABLG7sMsAAAA=
X-Change-ID: 20261202-upstream-it6625-link-freq-fix-589317a5029e
To: Hermes Wu <Hermes.Wu@ite.com.tw>, 
 Mauro Carvalho Chehab <mchehab@kernel.org>, 
 Hans Verkuil <hverkuil+cisco@kernel.org>
Cc: linux-media@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Hermes Wu <Hermes.wu@ite.com.tw>
X-Mailer: b4 0.14.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797220609; l=3117;
 i=Hermes.wu@ite.com.tw; s=20241230; h=from:subject:message-id;
 bh=nx3KvZTqnJB+I4xojGoXBSVUlXwr3ICWHPt+33gAT6M=;
 b=luM15urG3YHwHiE0Bys9WcUw1C0wT0/rfCcxCvy9XMUgWDYMAIUvsJ7feaYbUn8gO0csDokR+
 7bIAwNkda5yB0ILjdx/hm5pu3YNAmDMibYMlAIEpr3mfXVW5JqMZxni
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

Patch 6 fixes an older probe race: probe created the debugfs files
before setting the initial control values, and reading an InfoFrame
file handles the pending interrupts, so probe could overwrite newer
control values with older ones.

Tested on a Raspberry Pi 5 (rp1-cfe) with 1080p60 and 720p60 UYVY input
on four D-PHY lanes, on a 6.12 kernel with the series adapted to it:
the calculated rate follows the input, and with the matching rate
rp1-cfe no longer discards packets with corrupted headers. C-PHY and
split mode were not tested.

Signed-off-by: Hermes Wu <Hermes.wu@ite.com.tw>
---
Changes in v2:
- New patch 6: create the debugfs files after the initial control
  update, so that probe can't overwrite control values updated by a
  debugfs InfoFrame read during probe.
- Patch 2: unchanged. The pixel rate control is a cached read-only value
  as in other HDMI bridges (adv748x, lt6911uxe), updated at probe and on
  5V and video change interrupts, before the source change event is
  sent. v4l2_get_link_freq() falls back to it only when
  .get_mbus_config() reports no link frequency, that is without a
  stable input or after a failed register read.
- Link to v1: https://lore.kernel.org/r/20261209-upstream-it6625-link-freq-fix-v1-0-01d5e1313154@ite.com.tw

---
Hermes Wu (6):
      media: i2c: it6625: report the real CSI-2 link frequency
      media: i2c: it6625: add a pixel rate control
      media: i2c: it6625: keep the HPD work disabled on remove
      media: i2c: it6625: complete CEC transmits before delivering received messages
      media: i2c: it6625: don't deliver a CEC message that failed to read
      media: i2c: it6625: create debugfs files after the initial control update

 drivers/media/i2c/it6625.c | 154 ++++++++++++++++++++++++++++++---------------
 1 file changed, 104 insertions(+), 50 deletions(-)
---
base-commit: 8fd1cd28e9f96e85d2381a046ba2519dbd46c606
change-id: 20261202-upstream-it6625-link-freq-fix-589317a5029e

Best regards,
-- 
Hermes Wu <Hermes.wu@ite.com.tw>

