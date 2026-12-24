From: Erik Peterson <emcp@enser.io>
Date: Thu, 24 Dec 2026 03:29:06 +0000
Subject: [PATCH v2 2/4] media: i2c: dw9807-vcm: Power up in probe without
 runtime PM
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261224-b4-dw9808-v2-2-bd526d8a1176@enser.io>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798082947; l=7681;
 i=emcp@enser.io; s=ultron; h=from:subject:message-id;
 bh=/CL936r1/p/wtFmfU2vgYRrgratlEFUND/Uy7NiFUCM=;
 b=JuXfI4Ur5AhkPSuZjr9SyGLcAMKgTlIVHHBG6s5qUac2CrdNjWwWtYmfB/C0DGdIxFze1XM22
 3ovmGDDs6amBm5y7tGpOCyn0ndtNiRK+OB8mXi6sw8XmApAL+1w3URM
X-Developer-Key: i=emcp@enser.io; a=ed25519;
 pk=5sG48Lul+Vn7OzXu3VZrCWk5uvEFPYMXYnAV0TZR/tY=
X-Endpoint-Received: by B4 Relay for emcp@enser.io/ultron with auth_id=1598
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The driver powers the lens only through its runtime PM callbacks. Probe
marks the device active and lets runtime PM suspend it, and remove only
disables runtime PM. That has three problems:

 - Without CONFIG_PM the callbacks never run, so the lens is never
   powered up by the driver.
 - Remove disables runtime PM before it unregisters the subdev, and it
   leaves a device that is still on (an open subdev, or no runtime PM)
   powered.
 - A focus control written while the device is runtime-suspended goes
   to the bus anyway.

Do what dw9768 does. Probe powers the device up only if firmware left an
ACPI device in D0 or there is no runtime PM; otherwise the device starts
suspended, and probe does no bus traffic. Remove unregisters the subdev
first and then powers down a device that is still on. A focus control
written while suspended is only stored, and resume moves the lens to it.

Also use DEFINE_RUNTIME_DEV_PM_OPS() and pm_ptr() instead of the
__maybe_unused callbacks. System sleep now goes through
pm_runtime_force_suspend() and pm_runtime_force_resume(), so a suspended
lens is not written during system suspend.

Signed-off-by: Erik Peterson <emcp@enser.io>
---
 drivers/media/i2c/dw9807-vcm.c | 162 ++++++++++++++++++++++++++---------------
 1 file changed, 104 insertions(+), 58 deletions(-)

diff --git a/drivers/media/i2c/dw9807-vcm.c b/drivers/media/i2c/dw9807-vcm.c
index d119d7100e2e..840f08d698d2 100644
--- a/drivers/media/i2c/dw9807-vcm.c
+++ b/drivers/media/i2c/dw9807-vcm.c
@@ -116,9 +116,21 @@ static int dw9807_set_ctrl(struct v4l2_ctrl *ctrl)
 
 	if (ctrl->id == V4L2_CID_FOCUS_ABSOLUTE) {
 		struct i2c_client *client = v4l2_get_subdevdata(&dev_vcm->sd);
+		int pm, ret;
 
 		dev_vcm->current_val = ctrl->val;
-		return dw9807_set_dac(client, ctrl->val);
+
+		/* Powered down: resume moves the lens to current_val */
+		pm = pm_runtime_get_if_in_use(&client->dev);
+		if (!pm)
+			return 0;
+
+		ret = dw9807_set_dac(client, ctrl->val);
+
+		if (pm > 0)
+			pm_runtime_put(&client->dev);
+
+		return ret;
 	}
 
 	return -EINVAL;
@@ -175,62 +187,12 @@ static int dw9807_init_controls(struct dw9807_device *dev_vcm)
 	return 0;
 }
 
-static int dw9807_probe(struct i2c_client *client)
-{
-	struct dw9807_device *dw9807_dev;
-	int rval;
-
-	dw9807_dev = devm_kzalloc_obj(&client->dev, *dw9807_dev);
-	if (dw9807_dev == NULL)
-		return -ENOMEM;
-
-	v4l2_i2c_subdev_init(&dw9807_dev->sd, client, &dw9807_ops);
-	dw9807_dev->sd.flags |= V4L2_SUBDEV_FL_HAS_DEVNODE;
-	dw9807_dev->sd.internal_ops = &dw9807_int_ops;
-
-	rval = dw9807_init_controls(dw9807_dev);
-	if (rval)
-		goto err_cleanup;
-
-	rval = media_entity_pads_init(&dw9807_dev->sd.entity, 0, NULL);
-	if (rval < 0)
-		goto err_cleanup;
-
-	dw9807_dev->sd.entity.function = MEDIA_ENT_F_LENS;
-
-	rval = v4l2_async_register_subdev(&dw9807_dev->sd);
-	if (rval < 0)
-		goto err_cleanup;
-
-	pm_runtime_set_active(&client->dev);
-	pm_runtime_enable(&client->dev);
-	pm_runtime_idle(&client->dev);
-
-	return 0;
-
-err_cleanup:
-	v4l2_ctrl_handler_free(&dw9807_dev->ctrls_vcm);
-	media_entity_cleanup(&dw9807_dev->sd.entity);
-
-	return rval;
-}
-
-static void dw9807_remove(struct i2c_client *client)
-{
-	struct v4l2_subdev *sd = i2c_get_clientdata(client);
-	struct dw9807_device *dw9807_dev = sd_to_dw9807_vcm(sd);
-
-	pm_runtime_disable(&client->dev);
-
-	dw9807_subdev_cleanup(dw9807_dev);
-}
-
 /*
  * This function sets the vcm position, so it consumes least current
  * The lens position is gradually moved in units of DW9807_CTRL_STEPS,
  * to make the movements smoothly.
  */
-static int __maybe_unused dw9807_vcm_suspend(struct device *dev)
+static int dw9807_vcm_suspend(struct device *dev)
 {
 	struct i2c_client *client = to_i2c_client(dev);
 	struct v4l2_subdev *sd = i2c_get_clientdata(client);
@@ -262,7 +224,7 @@ static int __maybe_unused dw9807_vcm_suspend(struct device *dev)
  * The lens position is gradually moved in units of DW9807_CTRL_STEPS,
  * to make the movements smoothly.
  */
-static int  __maybe_unused dw9807_vcm_resume(struct device *dev)
+static int dw9807_vcm_resume(struct device *dev)
 {
 	struct i2c_client *client = to_i2c_client(dev);
 	struct v4l2_subdev *sd = i2c_get_clientdata(client);
@@ -290,6 +252,92 @@ static int  __maybe_unused dw9807_vcm_resume(struct device *dev)
 	return 0;
 }
 
+/*
+ * Whether probe powers the device up and remove powers it down: an ACPI
+ * device that firmware left in D0, or a DT system without runtime PM.
+ * Otherwise the device starts suspended and runtime PM powers it while the
+ * subdev is open.
+ */
+static bool dw9807_full_power(struct device *dev)
+{
+	return (is_acpi_node(dev_fwnode(dev)) && acpi_dev_state_d0(dev)) ||
+	       (is_of_node(dev_fwnode(dev)) && !IS_ENABLED(CONFIG_PM));
+}
+
+static int dw9807_probe(struct i2c_client *client)
+{
+	struct dw9807_device *dw9807_dev;
+	bool full_power;
+	int rval;
+
+	dw9807_dev = devm_kzalloc_obj(&client->dev, *dw9807_dev);
+	if (!dw9807_dev)
+		return -ENOMEM;
+
+	v4l2_i2c_subdev_init(&dw9807_dev->sd, client, &dw9807_ops);
+	dw9807_dev->sd.flags |= V4L2_SUBDEV_FL_HAS_DEVNODE;
+	dw9807_dev->sd.internal_ops = &dw9807_int_ops;
+
+	rval = dw9807_init_controls(dw9807_dev);
+	if (rval)
+		goto err_cleanup;
+
+	rval = media_entity_pads_init(&dw9807_dev->sd.entity, 0, NULL);
+	if (rval < 0)
+		goto err_cleanup;
+
+	dw9807_dev->sd.entity.function = MEDIA_ENT_F_LENS;
+
+	full_power = dw9807_full_power(&client->dev);
+	if (full_power) {
+		rval = dw9807_vcm_resume(&client->dev);
+		if (rval < 0)
+			goto err_cleanup;
+		pm_runtime_set_active(&client->dev);
+	}
+
+	pm_runtime_enable(&client->dev);
+
+	rval = v4l2_async_register_subdev(&dw9807_dev->sd);
+	if (rval < 0)
+		goto err_power_off;
+
+	pm_runtime_idle(&client->dev);
+
+	return 0;
+
+err_power_off:
+	pm_runtime_disable(&client->dev);
+	if (full_power) {
+		dw9807_vcm_suspend(&client->dev);
+		pm_runtime_set_suspended(&client->dev);
+	}
+err_cleanup:
+	v4l2_ctrl_handler_free(&dw9807_dev->ctrls_vcm);
+	media_entity_cleanup(&dw9807_dev->sd.entity);
+
+	return rval;
+}
+
+static void dw9807_remove(struct i2c_client *client)
+{
+	struct v4l2_subdev *sd = i2c_get_clientdata(client);
+	struct dw9807_device *dw9807_dev = sd_to_dw9807_vcm(sd);
+
+	dw9807_subdev_cleanup(dw9807_dev);
+
+	/*
+	 * Power down a device left on: by an open subdev under runtime PM, or
+	 * by probe without it.
+	 */
+	pm_runtime_disable(&client->dev);
+	if (IS_ENABLED(CONFIG_PM) ? !pm_runtime_status_suspended(&client->dev) :
+				    dw9807_full_power(&client->dev)) {
+		dw9807_vcm_suspend(&client->dev);
+		pm_runtime_set_suspended(&client->dev);
+	}
+}
+
 static const struct of_device_id dw9807_of_table[] = {
 	{ .compatible = "dongwoon,dw9807-vcm" },
 	/* Compatibility for older firmware, NEVER USE THIS IN FIRMWARE! */
@@ -298,15 +346,13 @@ static const struct of_device_id dw9807_of_table[] = {
 };
 MODULE_DEVICE_TABLE(of, dw9807_of_table);
 
-static const struct dev_pm_ops dw9807_pm_ops = {
-	SET_SYSTEM_SLEEP_PM_OPS(dw9807_vcm_suspend, dw9807_vcm_resume)
-	SET_RUNTIME_PM_OPS(dw9807_vcm_suspend, dw9807_vcm_resume, NULL)
-};
+static DEFINE_RUNTIME_DEV_PM_OPS(dw9807_pm_ops, dw9807_vcm_suspend,
+				 dw9807_vcm_resume, NULL);
 
 static struct i2c_driver dw9807_i2c_driver = {
 	.driver = {
 		.name = "dw9807",
-		.pm = &dw9807_pm_ops,
+		.pm = pm_ptr(&dw9807_pm_ops),
 		.of_match_table = dw9807_of_table,
 	},
 	.probe = dw9807_probe,

-- 
2.56.1

