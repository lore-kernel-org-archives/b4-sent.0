From: Erik Peterson <emcp@enser.io>
Date: Mon, 21 Dec 2026 07:48:46 +0000
Subject: [PATCH 2/3] media: i2c: dw9807-vcm: Add optional power supplies
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261221-b4-dw9808-v1-2-515c0f1545ce@enser.io>
References: <20261221-b4-dw9808-v1-0-515c0f1545ce@enser.io>
In-Reply-To: <20261221-b4-dw9808-v1-0-515c0f1545ce@enser.io>
To: Sakari Ailus <sakari.ailus@linux.intel.com>, 
 Mauro Carvalho Chehab <mchehab@kernel.org>
Cc: Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Liam Girdwood <lgirdwood@gmail.com>, 
 Mark Brown <broonie@kernel.org>, linux-media@vger.kernel.org, 
 devicetree@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Erik Peterson <emcp@enser.io>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797839328; l=8258;
 i=emcp@enser.io; s=ultron; h=from:subject:message-id;
 bh=Bw+pcQNr+oiuX5H938oX2RL3rt78foPV5dhkFMZwC34=;
 b=1CGSX4bNS6SP+ntQR2NApwwxtO2neJM+peLwqmykxztvuhgX99NoqtE1ext1laCL+9C9VEsSg
 SgybyKFjvfABmKMUxQO2rdo6fmsnxN1j0R07+cI6AfnQQQAlqTEbqbQ
X-Developer-Key: i=emcp@enser.io; a=ed25519;
 pk=5sG48Lul+Vn7OzXu3VZrCWk5uvEFPYMXYnAV0TZR/tY=
X-Endpoint-Received: by B4 Relay for emcp@enser.io/ultron with auth_id=1598
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The driver never turns on the actuator's supplies. It writes the part
at probe and resume, and when the rails are switched off those
transfers fail. On the Samsung Galaxy Tab S6, the supplies are shared
with the rear camera sensor and stay off while the sensor is powered
down, so the first write timed out, the runtime resume failed, and every
later open of the subdev failed as well.

Add optional "vdd" and "vio" supplies. If either is described, the
driver manages the part's power:

 - Runtime resume enables vdd, then vio, and waits 5 ms before the first
   transfer. Runtime suspend disables them in reverse order.
 - Probe leaves the part unpowered and runtime-suspended, so there is no
   bus traffic until the subdev is opened.
 - System sleep goes through pm_runtime_force_suspend() and
   pm_runtime_force_resume(), so an already-suspended part is not
   written during system suspend, where a failed transfer would abort
   the suspend.
 - In suspend, a failed power-down write is not an error: cutting the
   rails is the power-down.

When neither supply is present, nothing changes.

Tested on a Samsung Galaxy Tab S7+ (SM8250), which has the same actuator
at the same bus address on the rear sensor's switched rails. The lens
binds with no bus traffic at probe, opening its subdev powers it, and
focus_absolute values from 0 to 768 are written and read back before it
suspends again.

The code and this changelog were prepared with the help of an AI coding
assistant. The submitter has reviewed both and takes responsibility for
them.

Signed-off-by: Erik Peterson <emcp@enser.io>
---
 drivers/media/i2c/dw9807-vcm.c | 132 ++++++++++++++++++++++++++++++++++++++++-
 1 file changed, 129 insertions(+), 3 deletions(-)

diff --git a/drivers/media/i2c/dw9807-vcm.c b/drivers/media/i2c/dw9807-vcm.c
index d119d7100e2e..e39561d68bc3 100644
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
+/* Rails on to first I2C transfer, when the driver owns the supplies */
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
@@ -50,6 +55,52 @@ static inline struct dw9807_device *sd_to_dw9807_vcm(
 	return container_of(subdev, struct dw9807_device, sd);
 }
 
+/*
+ * Both supplies are optional. When either is described, the driver owns the
+ * part's power: it starts unpowered and runtime-suspended, and the rails are
+ * switched in the runtime PM callbacks.
+ */
+static bool dw9807_owns_rails(struct dw9807_device *dw9807_dev)
+{
+	return dw9807_dev->vdd || dw9807_dev->vio;
+}
+
+/* VDD first, then VIO (the I2C I/O rail) */
+static int dw9807_rails_on(struct dw9807_device *dw9807_dev)
+{
+	int ret;
+
+	if (!dw9807_owns_rails(dw9807_dev))
+		return 0;
+
+	if (dw9807_dev->vdd) {
+		ret = regulator_enable(dw9807_dev->vdd);
+		if (ret)
+			return ret;
+	}
+
+	if (dw9807_dev->vio) {
+		ret = regulator_enable(dw9807_dev->vio);
+		if (ret) {
+			if (dw9807_dev->vdd)
+				regulator_disable(dw9807_dev->vdd);
+			return ret;
+		}
+	}
+
+	usleep_range(DW9807_POWER_SETTLE_US, DW9807_POWER_SETTLE_US + 1000);
+
+	return 0;
+}
+
+static void dw9807_rails_off(struct dw9807_device *dw9807_dev)
+{
+	if (dw9807_dev->vio)
+		regulator_disable(dw9807_dev->vio);
+	if (dw9807_dev->vdd)
+		regulator_disable(dw9807_dev->vdd);
+}
+
 static int dw9807_i2c_check(struct i2c_client *client)
 {
 	const char status_addr = DW9807_STATUS_ADDR;
@@ -184,6 +235,24 @@ static int dw9807_probe(struct i2c_client *client)
 	if (dw9807_dev == NULL)
 		return -ENOMEM;
 
+	dw9807_dev->vdd = devm_regulator_get_optional(&client->dev, "vdd");
+	if (IS_ERR(dw9807_dev->vdd)) {
+		if (PTR_ERR(dw9807_dev->vdd) != -ENODEV)
+			return dev_err_probe(&client->dev,
+					     PTR_ERR(dw9807_dev->vdd),
+					     "failed to get vdd regulator\n");
+		dw9807_dev->vdd = NULL;
+	}
+
+	dw9807_dev->vio = devm_regulator_get_optional(&client->dev, "vio");
+	if (IS_ERR(dw9807_dev->vio)) {
+		if (PTR_ERR(dw9807_dev->vio) != -ENODEV)
+			return dev_err_probe(&client->dev,
+					     PTR_ERR(dw9807_dev->vio),
+					     "failed to get vio regulator\n");
+		dw9807_dev->vio = NULL;
+	}
+
 	v4l2_i2c_subdev_init(&dw9807_dev->sd, client, &dw9807_ops);
 	dw9807_dev->sd.flags |= V4L2_SUBDEV_FL_HAS_DEVNODE;
 	dw9807_dev->sd.internal_ops = &dw9807_int_ops;
@@ -202,6 +271,16 @@ static int dw9807_probe(struct i2c_client *client)
 	if (rval < 0)
 		goto err_cleanup;
 
+	if (dw9807_owns_rails(dw9807_dev)) {
+		/*
+		 * The driver owns the rails, so the part starts unpowered and
+		 * runtime-suspended: no bus traffic until the subdev is opened.
+		 */
+		pm_runtime_set_suspended(&client->dev);
+		pm_runtime_enable(&client->dev);
+		return 0;
+	}
+
 	pm_runtime_set_active(&client->dev);
 	pm_runtime_enable(&client->dev);
 	pm_runtime_idle(&client->dev);
@@ -222,6 +301,12 @@ static void dw9807_remove(struct i2c_client *client)
 
 	pm_runtime_disable(&client->dev);
 
+	if (dw9807_owns_rails(dw9807_dev)) {
+		if (!pm_runtime_status_suspended(&client->dev))
+			dw9807_rails_off(dw9807_dev);
+		pm_runtime_set_suspended(&client->dev);
+	}
+
 	dw9807_subdev_cleanup(dw9807_dev);
 }
 
@@ -250,9 +335,16 @@ static int __maybe_unused dw9807_vcm_suspend(struct device *dev)
 	ret = i2c_master_send(client, tx_data, sizeof(tx_data));
 	if (ret < 0) {
 		dev_err(&client->dev, "I2C write CTL fail ret = %d\n", ret);
-		return ret;
+		/*
+		 * With driver-owned rails, cutting them is the power-down.
+		 * Failing here would latch runtime_error with the rails on.
+		 */
+		if (!dw9807_owns_rails(dw9807_dev))
+			return ret;
 	}
 
+	dw9807_rails_off(dw9807_dev);
+
 	return 0;
 }
 
@@ -270,11 +362,15 @@ static int  __maybe_unused dw9807_vcm_resume(struct device *dev)
 	const char tx_data[2] = { DW9807_CTL_ADDR, 0x00 };
 	int ret, val;
 
+	ret = dw9807_rails_on(dw9807_dev);
+	if (ret)
+		return ret;
+
 	/* Power on */
 	ret = i2c_master_send(client, tx_data, sizeof(tx_data));
 	if (ret < 0) {
 		dev_err(&client->dev, "I2C write CTL fail ret = %d\n", ret);
-		return ret;
+		goto err_power_off;
 	}
 
 	for (val = dw9807_dev->current_val % DW9807_CTRL_STEPS;
@@ -288,6 +384,36 @@ static int  __maybe_unused dw9807_vcm_resume(struct device *dev)
 	}
 
 	return 0;
+
+err_power_off:
+	dw9807_rails_off(dw9807_dev);
+
+	return ret;
+}
+
+/*
+ * With a driver-owned rail the part may be runtime-suspended and unpowered at
+ * system sleep, where the plain callbacks would talk to it anyway (and a
+ * failed transfer would abort the suspend). Let runtime PM decide instead.
+ */
+static int __maybe_unused dw9807_system_suspend(struct device *dev)
+{
+	struct v4l2_subdev *sd = i2c_get_clientdata(to_i2c_client(dev));
+
+	if (dw9807_owns_rails(sd_to_dw9807_vcm(sd)))
+		return pm_runtime_force_suspend(dev);
+
+	return dw9807_vcm_suspend(dev);
+}
+
+static int __maybe_unused dw9807_system_resume(struct device *dev)
+{
+	struct v4l2_subdev *sd = i2c_get_clientdata(to_i2c_client(dev));
+
+	if (dw9807_owns_rails(sd_to_dw9807_vcm(sd)))
+		return pm_runtime_force_resume(dev);
+
+	return dw9807_vcm_resume(dev);
 }
 
 static const struct of_device_id dw9807_of_table[] = {
@@ -299,7 +425,7 @@ static const struct of_device_id dw9807_of_table[] = {
 MODULE_DEVICE_TABLE(of, dw9807_of_table);
 
 static const struct dev_pm_ops dw9807_pm_ops = {
-	SET_SYSTEM_SLEEP_PM_OPS(dw9807_vcm_suspend, dw9807_vcm_resume)
+	SET_SYSTEM_SLEEP_PM_OPS(dw9807_system_suspend, dw9807_system_resume)
 	SET_RUNTIME_PM_OPS(dw9807_vcm_suspend, dw9807_vcm_resume, NULL)
 };
 

-- 
2.56.1

