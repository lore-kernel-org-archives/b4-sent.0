From: Jialin Yang <zeshimengxin71453@gmail.com>
To: Sakari Ailus <sakari.ailus@linux.intel.com>, 
 Arec Kao <arec.kao@intel.com>, Mauro Carvalho Chehab <mchehab@kernel.org>, 
 linux-media@vger.kernel.org
Cc: linux-kernel@vger.kernel.org, Jialin Yang <zeshimengxin71453@gmail.com>, 
 stable@vger.kernel.org
Subject: [PATCH] media: i2c: ov13b10: assert reset GPIO before enabling
 regulators
Date: Wed, 30 Dec 2026 00:22:50 +0800
Message-Id: <20261229-ov13b10-reset-power-on-v1-0-39c210ca26af@gmail.com>
X-Mailer: b4 0.16.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
MIME-Version: 1.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798561370; l=2126;
 i=zeshimengxin71453@gmail.com; s=20261218; h=from:subject:message-id;
 bh=ZcWEodXSxHFhMFh1y/x/n0XUscKT+ENncAu3FR0lSxA=;
 b=bd4oesIeunej5MrGoAS8nTuTF8v1tM4xJDoIc37UX3UiTBNNAZ79x0qJWxarsaEUjixv4bNur
 BAxEmriY3kNDn49Oo9gyfqJvUilXUGiG4bcgcW2Fiaqk17YT2IHT0QP
X-Developer-Key: i=zeshimengxin71453@gmail.com; a=ed25519;
 pk=xGA/zC6CKBm/ULj4hGbl9eLGeKlmdx5kfHaEtEOCjVI=
X-Endpoint-Received: by B4 Relay for zeshimengxin71453@gmail.com/20261218 with auth_id=1923
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

ov13b10_get_pm_resources() requests the reset GPIO with GPIOD_OUT_LOW
(deasserted for an active-low XSHUTDN line), and ov13b10_power_on()
enables the sensor regulators without asserting reset first.

When a shared rail such as DOVDD is toggled by another device on the
same I2C bus (observed on Xiaomi Mi Pad 5 Pro where OV13B10 shares
1.8 V DOVDD and CCI0 with an AT24 EEPROM), leaving XSHUTDN deasserted
across power-on can leave the sensor unresponsive during probe/resume.

Request the reset GPIO asserted (GPIOD_OUT_HIGH), assert it and wait
1-2 ms before enabling regulators (keeping it asserted on regulator
enable failure), and wait 1-2 ms before deasserting reset, keeping the
existing 5 ms post-reset settle delay.

Fixes: 6e28afd15228 ("media: ov13b10: add PM control support based on power resources")
Cc: stable@vger.kernel.org
Signed-off-by: Jialin Yang <zeshimengxin71453@gmail.com>
---
 drivers/media/i2c/ov13b10.c | 9 ++++++++-
 1 file changed, 8 insertions(+), 1 deletion(-)

diff --git a/drivers/media/i2c/ov13b10.c b/drivers/media/i2c/ov13b10.c
--- a/drivers/media/i2c/ov13b10.c
+++ b/drivers/media/i2c/ov13b10.c
@@ -1221,14 +1221,21 @@
 		dev_err(dev, "failed to enable imaging clock: %d", ret);
 		return ret;
 	}
+	if (ov13b10->reset) {
+		gpiod_set_value_cansleep(ov13b10->reset, 1);
+		usleep_range(1000, 2000);
+	}
 	ret = regulator_bulk_enable(ARRAY_SIZE(ov13b10_supply_names),
 				    ov13b10->supplies);
 	if (ret < 0) {
 		dev_err(dev, "failed to enable regulators\n");
+		gpiod_set_value_cansleep(ov13b10->reset, 1);
 		clk_disable_unprepare(ov13b10->img_clk);
 		return ret;
 	}
 
+	if (ov13b10->reset)
+		usleep_range(1000, 2000);
 	gpiod_set_value_cansleep(ov13b10->reset, 0);
 	/* 5ms to wait ready after XSHUTDN assert */
 	usleep_range(5000, 5500);
@@ -1481,7 +1488,7 @@
 	int ret;
 
 	ov13b->reset = devm_gpiod_get_optional(ov13b->dev, "reset",
-					       GPIOD_OUT_LOW);
+					       GPIOD_OUT_HIGH);
 	if (IS_ERR(ov13b->reset))
 		return dev_err_probe(ov13b->dev, PTR_ERR(ov13b->reset),
 				     "failed to get reset gpio\n");

