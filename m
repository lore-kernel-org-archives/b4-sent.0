From: Erik Peterson <emcp@enser.io>
Date: Thu, 24 Dec 2026 03:29:07 +0000
Subject: [PATCH v2 3/4] media: i2c: dw9807-vcm: Add power supplies
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261224-b4-dw9808-v2-3-bd526d8a1176@enser.io>
References: <20261224-b4-dw9808-v2-0-bd526d8a1176@enser.io>
In-Reply-To: <20261224-b4-dw9808-v2-0-bd526d8a1176@enser.io>
To: Sakari Ailus <sakari.ailus@linux.intel.com>, 
 Mauro Carvalho Chehab <mchehab@kernel.org>
Cc: Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Liam Girdwood <lgirdwood@gmail.com>, 
 Mark Brown <broonie@kernel.org>, linux-media@vger.kernel.org, 
 devicetree@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Erik Peterson <emcp@enser.io>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798082947; l=4281;
 i=emcp@enser.io; s=ultron; h=from:subject:message-id;
 bh=Qi8HLK8PjDoo3pRWEC76qxKxhxTM+5RWOn/vOeAQbq0=;
 b=rtUv4hbsjhWUii51sR1lE6ZrBsH6uuRyHSJx9rCnpg/u+PPkND1Px+Fvi+z1ase5tbCf5smw9
 lyRyb1vbD8BCfGp1Rj3RIZRsA5HAhCi1tfLudigUnSxaSPzWhLu+Lsg
X-Developer-Key: i=emcp@enser.io; a=ed25519;
 pk=5sG48Lul+Vn7OzXu3VZrCWk5uvEFPYMXYnAV0TZR/tY=
X-Endpoint-Received: by B4 Relay for emcp@enser.io/ultron with auth_id=1598
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

On boards where the actuator's supplies are switched, the driver must
turn them on before it can talk to the part, and today it never does.
On the Samsung Galaxy Tab S6 and Tab S7+ the supplies are shared with the
rear camera sensor and stay off while the sensor is powered down, so the
first write after an open timed out and the runtime resume failed.

Get the "vdd" and "vio" supplies. Without them in the firmware these are
dummy regulators, and nothing changes for existing users except a 5 ms
wait at power-up. Resume enables vdd, then vio, and waits before the
first transfer; on a failed transfer it turns them off again. Suspend
turns them off in reverse order. A failed power-down write in suspend is
no longer an error, since the supplies are cut anyway, and an error
there would leave the device marked active for good.

On the Galaxy Tab S7+ (SM8250) the lens binds with no bus traffic at
probe, opening its subdev powers it, and focus_absolute 0 to 768 is
written and read back before it suspends again.

Signed-off-by: Erik Peterson <emcp@enser.io>
---
 drivers/media/i2c/dw9807-vcm.c | 46 +++++++++++++++++++++++++++++++++++++-----
 1 file changed, 41 insertions(+), 5 deletions(-)

diff --git a/drivers/media/i2c/dw9807-vcm.c b/drivers/media/i2c/dw9807-vcm.c
index 840f08d698d2..f4448288b210 100644
--- a/drivers/media/i2c/dw9807-vcm.c
+++ b/drivers/media/i2c/dw9807-vcm.c
@@ -7,6 +7,7 @@
 #include <linux/iopoll.h>
 #include <linux/module.h>
 #include <linux/pm_runtime.h>
+#include <linux/regulator/consumer.h>
 #include <media/v4l2-ctrls.h>
 #include <media/v4l2-device.h>
 
@@ -24,6 +25,8 @@
  */
 #define DW9807_CTRL_STEPS	16
 #define DW9807_CTRL_DELAY_US	1000
+/* Supplies on to the first I2C transfer */
+#define DW9807_POWER_SETTLE_US	5000
 
 #define DW9807_CTL_ADDR		0x02
 /*
@@ -42,6 +45,8 @@ struct dw9807_device {
 	struct v4l2_ctrl_handler ctrls_vcm;
 	struct v4l2_subdev sd;
 	u16 current_val;
+	struct regulator *vdd;
+	struct regulator *vio;
 };
 
 static inline struct dw9807_device *sd_to_dw9807_vcm(
@@ -208,12 +213,16 @@ static int dw9807_vcm_suspend(struct device *dev)
 		usleep_range(DW9807_CTRL_DELAY_US, DW9807_CTRL_DELAY_US + 10);
 	}
 
-	/* Power down */
+	/*
+	 * Power down. A failure is not fatal: the supplies are cut below, and
+	 * an error here would leave the device marked active for good.
+	 */
 	ret = i2c_master_send(client, tx_data, sizeof(tx_data));
-	if (ret < 0) {
+	if (ret < 0)
 		dev_err(&client->dev, "I2C write CTL fail ret = %d\n", ret);
-		return ret;
-	}
+
+	regulator_disable(dw9807_dev->vio);
+	regulator_disable(dw9807_dev->vdd);
 
 	return 0;
 }
@@ -232,11 +241,21 @@ static int dw9807_vcm_resume(struct device *dev)
 	const char tx_data[2] = { DW9807_CTL_ADDR, 0x00 };
 	int ret, val;
 
+	ret = regulator_enable(dw9807_dev->vdd);
+	if (ret)
+		return ret;
+
+	ret = regulator_enable(dw9807_dev->vio);
+	if (ret)
+		goto err_vdd_off;
+
+	usleep_range(DW9807_POWER_SETTLE_US, DW9807_POWER_SETTLE_US + 1000);
+
 	/* Power on */
 	ret = i2c_master_send(client, tx_data, sizeof(tx_data));
 	if (ret < 0) {
 		dev_err(&client->dev, "I2C write CTL fail ret = %d\n", ret);
-		return ret;
+		goto err_vio_off;
 	}
 
 	for (val = dw9807_dev->current_val % DW9807_CTRL_STEPS;
@@ -250,6 +269,13 @@ static int dw9807_vcm_resume(struct device *dev)
 	}
 
 	return 0;
+
+err_vio_off:
+	regulator_disable(dw9807_dev->vio);
+err_vdd_off:
+	regulator_disable(dw9807_dev->vdd);
+
+	return ret;
 }
 
 /*
@@ -274,6 +300,16 @@ static int dw9807_probe(struct i2c_client *client)
 	if (!dw9807_dev)
 		return -ENOMEM;
 
+	dw9807_dev->vdd = devm_regulator_get(&client->dev, "vdd");
+	if (IS_ERR(dw9807_dev->vdd))
+		return dev_err_probe(&client->dev, PTR_ERR(dw9807_dev->vdd),
+				     "failed to get vdd regulator\n");
+
+	dw9807_dev->vio = devm_regulator_get(&client->dev, "vio");
+	if (IS_ERR(dw9807_dev->vio))
+		return dev_err_probe(&client->dev, PTR_ERR(dw9807_dev->vio),
+				     "failed to get vio regulator\n");
+
 	v4l2_i2c_subdev_init(&dw9807_dev->sd, client, &dw9807_ops);
 	dw9807_dev->sd.flags |= V4L2_SUBDEV_FL_HAS_DEVNODE;
 	dw9807_dev->sd.internal_ops = &dw9807_int_ops;

-- 
2.56.1

