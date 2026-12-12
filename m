From: Vasiliy Doylov <neko@altlinux.org>
Date: Sat, 12 Dec 2026 23:04:07 +0300
Subject: [PATCH 2/2] media: i2c: Add driver for LC89821x VCM
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261212-lc89821x-v1-2-6cf5f1e1f5e0@altlinux.org>
References: <20261212-lc89821x-v1-0-6cf5f1e1f5e0@altlinux.org>
In-Reply-To: <20261212-lc89821x-v1-0-6cf5f1e1f5e0@altlinux.org>
To: Frieder Hannenheim <git@fhannenheim.net>, 
 Mauro Carvalho Chehab <mchehab@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Sakari Ailus <sakari.ailus@linux.intel.com>
Cc: Dave Stevenson <dave.stevenson@raspberrypi.com>, 
 David Heidelberg <david@ixit.cz>, David Sultaniiazov <x1z53@altlinux.org>, 
 linux-media@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, phone-devel@vger.kernel.org, 
 ~postmarketos/upstreaming@lists.sr.ht, Vasiliy Doylov <neko@altlinux.org>, 
 Vasiliy Doylov <nekocwd@mainlining.org>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=14840; i=neko@altlinux.org;
 h=from:subject:message-id; bh=PLJ5Cbq+y3xyLLAVcTuiAfmFMH5z/AOB4G6wuHyAHwg=;
 b=owEBiQJ2/ZANAwAIARqnoh2z/c/oAcsmYgBrHajCQsy1qzqinopjEtkVGxgvF6ZjXmKv1277c
 R35YQOQgIyJAk8EAAEIADkWIQSoUhUyqEiYsiHywZ4ap6Ids/3P6AUCax2owhsUgAAAAAAEAA5t
 YW51MiwyLjUrMS4xMiwyLDIACgkQGqeiHbP9z+jtKQ//WD+3vPPvfgPSwq5jQc28bEwMbjL2t4F
 /FJvZoYywHk5fPkO9n6JjNsW2hbhtJozh69XkJOFLdwTK+/UIzerd2OqA24Wq7bCZpzhKbKCvXB
 1EBpkPPV5KV78OaXRVvyV1XDCkM2boRQ+3zY/n/fjM00TutYDhuf3X24vBJq3w4vPe0SkvinSbO
 b/ibWKWcJYthZTgiXDorBS2sB5VDpaVVXJ3zIUhiRpJ2VTjHgEYZ3Si+5LXYLelVpxQ8czIO5Oa
 du6vaBGaex0regqIm7PBwOES0+wRi+IocFX7HI09T/01qkn90Fx9aw8rty1H+TG9b4hALzmOqip
 AGnMSjDJ1r8/Ibe+2KNTYLyGcEfTewzGsgmBWV1jsSyphb95JTNC2BBbudWEFEYYZQnfHz6ioQb
 EPZThlD+m54EXdSCzmSnt2n6IRVF34OlDp/WAiV3MFgoybpky3VLaozParKsJab/CNdZ+m8zgUP
 EJr953Bkpy8TzA2limBvE5dawOCmv+fkTXWE6fCjdr41B9Ds50BwJBWzsGAVsXzT5pNL0s0OSCH
 PnCvinfyXs8KDIHh1grpMC/I9gJBMpISBL97KVNuAMOjI1rLAgwCdKvC15jJKQm4jxdULx3Xxi4
 fblQ9DGVXO+aT24Ze9+VOAMj/oO76Rlg8PxQCRNu9CSHuvmrvNqA=
X-Developer-Key: i=neko@altlinux.org; a=openpgp;
 fpr=A8521532A84898B221F2C19E1AA7A21DB3FDCFE8
X-Endpoint-Received: by B4 Relay for neko@altlinux.org/default with auth_id=966
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add a V4L2 subdevice driver for the ON Semiconductor LC89821x family of
closed-loop autofocus voice coil motor controllers, supporting the
LC898217XC and LC898219XI.

Both devices load factory calibration data from their on-chip EEPROM on
power-on and expose V4L2_CID_FOCUS_ABSOLUTE to set the target Hall
sensor position. The LC898217XC uses a 10-bit unsigned calibrated
control range, whereas the LC898219XI uses a 12-bit two's complement
offset from the centre of the range and requires releasing standby mode
before loading calibration data.

The LC898219XI wake-up sequence is derived from checkRearVCMLTC() in the
vendor kernel. Lens temperature correction is left disabled because it
requires seeding the reference temperature registers from a live reading
scaled by gain bits stored on a separate I2C address.

Tested on OnePlus 6 (oneplus-enchilada).
Tested on Google Pixel 3 (google-blueline).
Tested on Google Pixel 3a (google-sargo).

Signed-off-by: Vasiliy Doylov <nekocwd@mainlining.org>
Co-developed-by: Frieder Hannenheim <git@fhannenheim.net>
Signed-off-by: Frieder Hannenheim <git@fhannenheim.net>
Signed-off-by: David Heidelberg <david@ixit.cz>
---
 MAINTAINERS                  |   1 +
 drivers/media/i2c/Kconfig    |  10 ++
 drivers/media/i2c/Makefile   |   1 +
 drivers/media/i2c/lc89821x.c | 411 +++++++++++++++++++++++++++++++++++++++++++
 4 files changed, 423 insertions(+)

diff --git a/MAINTAINERS b/MAINTAINERS
index e9ec19b8c49d1..9f63f15d4ee22 100644
--- a/MAINTAINERS
+++ b/MAINTAINERS
@@ -21327,6 +21327,7 @@ M:	Frieder Hannenheim <git@fhannenheim.net>
 L:	linux-media@vger.kernel.org
 S:	Maintained
 F:	Documentation/devicetree/bindings/media/i2c/onnn,lc898217xc.yaml
+F:	drivers/media/i2c/lc89821x.c
 
 OP-TEE DRIVER
 M:	Jens Wiklander <jenswi@kernel.org>
diff --git a/drivers/media/i2c/Kconfig b/drivers/media/i2c/Kconfig
index 25fca08fcaab7..a509fbeffd804 100644
--- a/drivers/media/i2c/Kconfig
+++ b/drivers/media/i2c/Kconfig
@@ -1046,6 +1046,16 @@ config VIDEO_DW9807_VCM
 	  capability. This is designed for linear control of
 	  voice coil motors, controlled via I2C serial interface.
 
+config VIDEO_LC89821X
+	tristate "LC89821x lens voice coil support"
+	select V4L2_CCI_I2C
+	help
+	  This is a driver for the ON Semiconductor LC898217XC and
+	  LC898219XI camera lens voice coil controllers. They are
+	  closed-loop autofocus controllers with 110 mA and 140 mA
+	  constant-current drivers, controlled via an I2C serial
+	  interface.
+
 endif
 
 menu "Flash devices"
diff --git a/drivers/media/i2c/Makefile b/drivers/media/i2c/Makefile
index 338b67feb189a..75b4d496689d6 100644
--- a/drivers/media/i2c/Makefile
+++ b/drivers/media/i2c/Makefile
@@ -69,6 +69,7 @@ obj-$(CONFIG_VIDEO_IR_I2C) += ir-kbd-i2c.o
 obj-$(CONFIG_VIDEO_ISL7998X) += isl7998x.o
 obj-$(CONFIG_VIDEO_IT6625) += it6625.o
 obj-$(CONFIG_VIDEO_KS0127) += ks0127.o
+obj-$(CONFIG_VIDEO_LC89821X) += lc89821x.o
 obj-$(CONFIG_VIDEO_LM3560) += lm3560.o
 obj-$(CONFIG_VIDEO_LM3646) += lm3646.o
 obj-$(CONFIG_VIDEO_LT6911UXE) += lt6911uxe.o
diff --git a/drivers/media/i2c/lc89821x.c b/drivers/media/i2c/lc89821x.c
new file mode 100644
index 0000000000000..f82e7b27521b0
--- /dev/null
+++ b/drivers/media/i2c/lc89821x.c
@@ -0,0 +1,411 @@
+// SPDX-License-Identifier: GPL-2.0-or-later
+// Copyright (c) 2025 Vasiliy Doylov <nekocwd@mainlining.org>
+
+#include <linux/bits.h>
+#include <linux/delay.h>
+#include <linux/i2c.h>
+#include <linux/iopoll.h>
+#include <linux/mod_devicetable.h>
+#include <linux/module.h>
+#include <linux/pm_runtime.h>
+#include <linux/regulator/consumer.h>
+#include <media/v4l2-cci.h>
+#include <media/v4l2-ctrls.h>
+#include <media/v4l2-subdev.h>
+
+#define LC89821X_FOCUS_STEPS		1
+#define LC89821X_DAC_ADDR		CCI_REG16(0x84)
+
+#define LC89821X_ID_ADDR		CCI_REG8(0xf0)
+#define LC898217XC_ID_VAL		0x72
+#define LC898219XI_ID_VAL		0xa5
+#define LC89821X_STANDBY_ADDR		CCI_REG8(0x81)
+#define LC89821X_STANDBY_RELEASE	0x80
+#define LC89821X_DOWNLOAD_ADDR		CCI_REG8(0xe0)
+#define LC89821X_DOWNLOAD_START		0x01
+#define LC89821X_STATUS_ADDR		CCI_REG8(0xb3)
+#define LC89821X_STATUS_BUSY		GENMASK(7, 5)
+#define LC89821X_DOWNLOAD_POLL_US	1000
+#define LC89821X_DOWNLOAD_TIMEOUT_US	200000
+
+/*
+ * The LC89821x are closed-loop autofocus controllers: the value written to
+ * LC89821X_DAC_ADDR is a target Hall sensor position, so the usable range
+ * differs per model.
+ */
+struct lc89821x_chip {
+	u16 focus_pos_max;
+	u8 chip_id;
+	/* Position is a two's complement offset from the centre of the range */
+	bool signed_pos;
+	/* Standby mode must be released before loading calibration data */
+	bool needs_standby_release;
+};
+
+static const char *const lc89821x_supply_names[] = {
+	"vdd",
+};
+
+struct lc89821x {
+	struct device *dev;
+	const struct lc89821x_chip *chip;
+	struct regulator_bulk_data supplies[ARRAY_SIZE(lc89821x_supply_names)];
+	struct v4l2_ctrl_handler ctrls;
+	struct v4l2_subdev sd;
+	struct regmap *regmap;
+};
+
+static inline struct lc89821x *sd_to_lc89821x(struct v4l2_subdev *subdev)
+{
+	return container_of(subdev, struct lc89821x, sd);
+}
+
+static int lc89821x_set_dac(struct lc89821x *lc89821x, u16 val)
+{
+	const struct lc89821x_chip *chip = lc89821x->chip;
+	int ret;
+
+	/*
+	 * Positive targets move the lens towards macro, like
+	 * V4L2_CID_FOCUS_ABSOLUTE, so map the control range straight onto
+	 * the two's complement offset from the centre. The usable window is
+	 * a per-module calibration matter left to userspace.
+	 */
+	if (chip->signed_pos)
+		val = (val - (chip->focus_pos_max + 1) / 2) &
+		      chip->focus_pos_max;
+
+	ret = cci_write(lc89821x->regmap, LC89821X_DAC_ADDR, val, NULL);
+	if (ret)
+		dev_err(lc89821x->dev, "failed to set DAC: %d\n", ret);
+
+	return ret;
+}
+
+/*
+ * Verify the chip ID and load the calibration data from the on-chip EEPROM
+ * into RAM, waiting for the controller to leave the busy state before target
+ * positions are written. On LC898219XI, the vendor driver additionally enables
+ * lens temperature correction here, but only after seeding the reference
+ * temperature registers from a live reading scaled by gain bits stored on a
+ * second I2C address. That is not implemented, so the correction is left
+ * disabled.
+ */
+static int lc89821x_wakeup(struct lc89821x *lc89821x)
+{
+	int poll_ret;
+	int ret = 0;
+	u64 val;
+
+	ret = cci_read(lc89821x->regmap, LC89821X_ID_ADDR, &val, NULL);
+	if (ret)
+		return ret;
+
+	if (val != lc89821x->chip->chip_id) {
+		dev_err(lc89821x->dev, "unexpected chip id 0x%llx\n", val);
+		return -ENODEV;
+	}
+
+	if (lc89821x->chip->needs_standby_release) {
+		fsleep(1000);
+		ret = cci_write(lc89821x->regmap, LC89821X_STANDBY_ADDR,
+				LC89821X_STANDBY_RELEASE, NULL);
+		if (ret)
+			return ret;
+		fsleep(1000);
+	}
+
+	ret = cci_write(lc89821x->regmap, LC89821X_DOWNLOAD_ADDR,
+			LC89821X_DOWNLOAD_START, NULL);
+	if (ret)
+		return ret;
+
+	fsleep(8000);
+
+	poll_ret = read_poll_timeout(cci_read, ret,
+				     ret || !(val & LC89821X_STATUS_BUSY),
+				     LC89821X_DOWNLOAD_POLL_US,
+				     LC89821X_DOWNLOAD_TIMEOUT_US, false,
+				     lc89821x->regmap, LC89821X_STATUS_ADDR,
+				     &val, NULL);
+	if (ret)
+		return ret;
+	if (poll_ret) {
+		dev_err(lc89821x->dev,
+			"timed out loading the calibration data\n");
+		return poll_ret;
+	}
+
+	return 0;
+}
+
+static void lc89821x_power_off(struct lc89821x *lc89821x)
+{
+	regulator_bulk_disable(ARRAY_SIZE(lc89821x_supply_names),
+			       lc89821x->supplies);
+}
+
+static int lc89821x_power_on(struct lc89821x *lc89821x)
+{
+	int ret;
+
+	ret = regulator_bulk_enable(ARRAY_SIZE(lc89821x_supply_names),
+				    lc89821x->supplies);
+	if (ret < 0) {
+		dev_err(lc89821x->dev, "failed to enable regulators: %d\n", ret);
+		return ret;
+	}
+
+	fsleep(10000);
+
+	ret = lc89821x_wakeup(lc89821x);
+	if (ret) {
+		lc89821x_power_off(lc89821x);
+		return ret;
+	}
+
+	return 0;
+}
+
+static int lc89821x_runtime_suspend(struct device *dev)
+{
+	struct v4l2_subdev *sd = dev_get_drvdata(dev);
+	struct lc89821x *lc89821x = sd_to_lc89821x(sd);
+
+	lc89821x_power_off(lc89821x);
+
+	return 0;
+}
+
+static int lc89821x_runtime_resume(struct device *dev)
+{
+	struct v4l2_subdev *sd = dev_get_drvdata(dev);
+	struct lc89821x *lc89821x = sd_to_lc89821x(sd);
+	int ret;
+
+	ret = lc89821x_power_on(lc89821x);
+	if (ret < 0)
+		return ret;
+
+	ret = v4l2_ctrl_handler_setup(&lc89821x->ctrls);
+	if (ret < 0)
+		lc89821x_power_off(lc89821x);
+
+	return ret;
+}
+
+static int lc89821x_set_ctrl(struct v4l2_ctrl *ctrl)
+{
+	struct lc89821x *lc89821x =
+		container_of(ctrl->handler, struct lc89821x, ctrls);
+
+	switch (ctrl->id) {
+	case V4L2_CID_FOCUS_ABSOLUTE:
+		return lc89821x_set_dac(lc89821x, ctrl->val);
+	default:
+		return -EINVAL;
+	}
+}
+
+static const struct v4l2_ctrl_ops lc89821x_ctrl_ops = {
+	.s_ctrl = lc89821x_set_ctrl,
+};
+
+static int lc89821x_open(struct v4l2_subdev *sd, struct v4l2_subdev_fh *fh)
+{
+	return pm_runtime_resume_and_get(sd->dev);
+}
+
+static int lc89821x_close(struct v4l2_subdev *sd, struct v4l2_subdev_fh *fh)
+{
+	pm_runtime_put_autosuspend(sd->dev);
+
+	return 0;
+}
+
+static const struct v4l2_subdev_internal_ops lc89821x_int_ops = {
+	.open = lc89821x_open,
+	.close = lc89821x_close,
+};
+
+static const struct v4l2_subdev_core_ops lc89821x_core_ops = {
+	.log_status = v4l2_ctrl_subdev_log_status,
+};
+
+static const struct v4l2_subdev_ops lc89821x_ops = {
+	.core = &lc89821x_core_ops,
+};
+
+static int lc89821x_init_controls(struct lc89821x *lc89821x)
+{
+	struct v4l2_ctrl_handler *hdl = &lc89821x->ctrls;
+	const struct v4l2_ctrl_ops *ops = &lc89821x_ctrl_ops;
+
+	v4l2_ctrl_handler_init(hdl, 1);
+
+	/*
+	 * A closed-loop controller drives full current at an unreachable
+	 * target, so rest the signed chips mid-stroke rather than against
+	 * the infinity stop.
+	 */
+	v4l2_ctrl_new_std(hdl, ops, V4L2_CID_FOCUS_ABSOLUTE, 0,
+			  lc89821x->chip->focus_pos_max, LC89821X_FOCUS_STEPS,
+			  lc89821x->chip->signed_pos ?
+			  (lc89821x->chip->focus_pos_max + 1) / 2 : 0);
+
+	if (hdl->error)
+		return hdl->error;
+
+	lc89821x->sd.ctrl_handler = hdl;
+
+	return 0;
+}
+
+static int lc89821x_probe(struct i2c_client *client)
+{
+	struct lc89821x *lc89821x;
+	int ret;
+
+	lc89821x = devm_kzalloc_obj(&client->dev, *lc89821x);
+	if (!lc89821x)
+		return -ENOMEM;
+
+	lc89821x->dev = &client->dev;
+
+	lc89821x->chip = i2c_get_match_data(client);
+	if (!lc89821x->chip)
+		return -ENODEV;
+
+	lc89821x->regmap = devm_cci_regmap_init_i2c(client, 8);
+	if (IS_ERR(lc89821x->regmap))
+		return dev_err_probe(lc89821x->dev, PTR_ERR(lc89821x->regmap),
+				     "failed to initialize CCI\n");
+
+	/* Initialize subdev */
+	v4l2_i2c_subdev_init(&lc89821x->sd, client, &lc89821x_ops);
+
+	for (int i = 0; i < ARRAY_SIZE(lc89821x_supply_names); i++)
+		lc89821x->supplies[i].supply = lc89821x_supply_names[i];
+
+	ret = devm_regulator_bulk_get(lc89821x->dev,
+				      ARRAY_SIZE(lc89821x_supply_names),
+				      lc89821x->supplies);
+	if (ret)
+		return dev_err_probe(lc89821x->dev, ret,
+				     "failed to get regulators\n");
+
+	ret = lc89821x_init_controls(lc89821x);
+	if (ret) {
+		dev_err_probe(lc89821x->dev, ret,
+			      "failed to init v4l2 controls\n");
+		goto err_free_handler;
+	}
+
+	lc89821x->sd.flags |= V4L2_SUBDEV_FL_HAS_DEVNODE;
+	lc89821x->sd.internal_ops = &lc89821x_int_ops;
+
+	ret = media_entity_pads_init(&lc89821x->sd.entity, 0, NULL);
+	if (ret < 0) {
+		dev_err_probe(lc89821x->dev, ret,
+			      "failed to init media entity pads\n");
+		goto err_free_handler;
+	}
+
+	lc89821x->sd.entity.function = MEDIA_ENT_F_LENS;
+
+	pm_runtime_set_autosuspend_delay(lc89821x->dev, 1000);
+	pm_runtime_use_autosuspend(lc89821x->dev);
+	pm_runtime_enable(lc89821x->dev);
+
+	if (!IS_ENABLED(CONFIG_PM)) {
+		ret = lc89821x_power_on(lc89821x);
+		if (ret)
+			goto err_pm;
+
+		ret = v4l2_ctrl_handler_setup(&lc89821x->ctrls);
+		if (ret)
+			goto err_power_off;
+	}
+
+	ret = v4l2_async_register_subdev(&lc89821x->sd);
+	if (ret < 0) {
+		dev_err_probe(lc89821x->dev, ret,
+			      "failed to register V4L2 subdev\n");
+		goto err_power_off;
+	}
+
+	return 0;
+
+err_power_off:
+	if (!IS_ENABLED(CONFIG_PM))
+		lc89821x_power_off(lc89821x);
+err_pm:
+	pm_runtime_disable(lc89821x->dev);
+	pm_runtime_dont_use_autosuspend(lc89821x->dev);
+	media_entity_cleanup(&lc89821x->sd.entity);
+err_free_handler:
+	v4l2_ctrl_handler_free(&lc89821x->ctrls);
+
+	return ret;
+}
+
+static void lc89821x_remove(struct i2c_client *client)
+{
+	struct v4l2_subdev *sd = i2c_get_clientdata(client);
+	struct lc89821x *lc89821x = sd_to_lc89821x(sd);
+	struct device *dev = &client->dev;
+
+	v4l2_async_unregister_subdev(&lc89821x->sd);
+	v4l2_ctrl_handler_free(&lc89821x->ctrls);
+	media_entity_cleanup(&lc89821x->sd.entity);
+
+	/*
+	 * Disable runtime PM. In case runtime PM is disabled in the kernel,
+	 * make sure to turn power off manually.
+	 */
+	pm_runtime_disable(dev);
+	pm_runtime_dont_use_autosuspend(dev);
+	if (!pm_runtime_status_suspended(dev))
+		lc89821x_power_off(lc89821x);
+	pm_runtime_set_suspended(dev);
+}
+
+static const struct lc89821x_chip lc898217xc_chip = {
+	/* 10-bit calibrated control range */
+	.focus_pos_max = 1023,
+	.chip_id = LC898217XC_ID_VAL,
+};
+
+static const struct lc89821x_chip lc898219xi_chip = {
+	/* 12-bit signed target position range */
+	.focus_pos_max = 4095,
+	.chip_id = LC898219XI_ID_VAL,
+	.signed_pos = true,
+	.needs_standby_release = true,
+};
+
+static const struct of_device_id lc89821x_of_table[] = {
+	{ .compatible = "onnn,lc898217xc", .data = &lc898217xc_chip },
+	{ .compatible = "onnn,lc898219xi", .data = &lc898219xi_chip },
+	{ /* sentinel */ }
+};
+MODULE_DEVICE_TABLE(of, lc89821x_of_table);
+
+static DEFINE_RUNTIME_DEV_PM_OPS(lc89821x_pm_ops, lc89821x_runtime_suspend,
+				 lc89821x_runtime_resume, NULL);
+
+static struct i2c_driver lc89821x_i2c_driver = {
+	.driver = {
+		.name = "lc89821x",
+		.pm = pm_ptr(&lc89821x_pm_ops),
+		.of_match_table = lc89821x_of_table,
+	},
+	.probe = lc89821x_probe,
+	.remove = lc89821x_remove,
+};
+module_i2c_driver(lc89821x_i2c_driver);
+
+MODULE_AUTHOR("Vasiliy Doylov <nekocwd@mainlining.org>");
+MODULE_AUTHOR("Frieder Hannenheim <git@fhannenheim.net>");
+MODULE_DESCRIPTION("Onsemi LC89821X VCM driver");
+MODULE_LICENSE("GPL");

-- 
2.50.1

