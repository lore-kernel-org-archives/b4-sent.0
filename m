From: Alexandru Marc Serdeliuc <serdeliuk@yahoo.com>
Date: Wed, 16 Dec 2026 12:37:03 +0100
Subject: [PATCH 2/3] platform: arm64: Add a driver for the EC of the ASUS
 Zenbook A14 UX3407QA
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261216-b4-asus-hamoa-ec-v1-2-54a0ac6944de@yahoo.com>
References: <20261216-b4-asus-hamoa-ec-v1-0-54a0ac6944de@yahoo.com>
In-Reply-To: <20261216-b4-asus-hamoa-ec-v1-0-54a0ac6944de@yahoo.com>
To: Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Hans de Goede <hansg@kernel.org>, 
 =?utf-8?q?Ilpo_J=C3=A4rvinen?= <ilpo.jarvinen@linux.intel.com>, 
 Bryan O'Donoghue <bryan.odonoghue@linaro.org>, 
 Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>
Cc: platform-driver-x86@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-arm-msm@vger.kernel.org, 
 Alexandru Marc Serdeliuc <serdeliuk@yahoo.com>
X-Mailer: b4 0.14.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797421021; l=12584;
 i=serdeliuk@yahoo.com; s=20240326; h=from:subject:message-id;
 bh=gxvH3uxxw9Jq9cGNY07mFOSU3C+8RATNXmMh1srpT70=;
 b=Z0Td3VEe8Sp0GE0CcydUTeSGXDtksZJxh4uS9SpQVnpbxfuUOWrS72WLynE/CBIRu2+n4sEb4
 +ZRHkH8elqFA2vWFJda1VfLGgy67ErPw4MfbH094NzJamaS/K0xFR8k
X-Developer-Key: i=serdeliuk@yahoo.com; a=ed25519;
 pk=aWyveUE11qfDOOlRIFayXukrNn39BvZ9k9uq94dAsgY=
X-Endpoint-Received: by B4 Relay for serdeliuk@yahoo.com/20240326 with auth_id=147
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The Zenbook A14 with a Snapdragon X1 (UX3407QA) has an ITE embedded
controller with ASUS firmware at 0x5b. It is the same custom ASUS
interface that asus-glymur-ec uses on the Snapdragon X2 models, but the
Qualcomm derived interface at 0x76 is missing. Its version, event, RAM
and temperature reads return 0xff or wrong values on this machine, so
asus-glymur-ec cannot be used.

Add a driver for the keyboard backlight. The mailbox access and the
backlight commands are the same as in asus-glymur-ec.

The backlight key (Fn+F4) arrives from the HID keyboard as
KEY_KBDILLUMTOGGLE, so userspace could only switch the light off and on.
Watch for the key with an input handler, step through the four levels
like asus-wmi does on x86, and report the new level with
LED_BRIGHT_HW_CHANGED.

Tested on a UX3407QA with GNOME, including suspend and resume.

Signed-off-by: Alexandru Marc Serdeliuc <serdeliuk@yahoo.com>
---
 MAINTAINERS                            |   7 +
 drivers/platform/arm64/Kconfig         |  15 ++
 drivers/platform/arm64/Makefile        |   1 +
 drivers/platform/arm64/asus-hamoa-ec.c | 322 +++++++++++++++++++++++++++++++++
 4 files changed, 345 insertions(+)

diff --git a/MAINTAINERS b/MAINTAINERS
index 38fdab4554c68108289c910b8ba1d336a1d8237a..713db73ee5dc20abc3c95793750ea95b540797b2 100644
--- a/MAINTAINERS
+++ b/MAINTAINERS
@@ -4255,6 +4255,13 @@ L:	linux-hwmon@vger.kernel.org
 S:	Maintained
 F:	drivers/hwmon/asus_wmi_sensors.c
 
+ASUS ZENBOOK A14 (SNAPDRAGON X1) EMBEDDED CONTROLLER DRIVER
+M:	Alexandru Marc Serdeliuc <serdeliuk@yahoo.com>
+L:	platform-driver-x86@vger.kernel.org
+S:	Maintained
+F:	Documentation/devicetree/bindings/embedded-controller/asus,zenbook-a14-ux3407qa-ec.yaml
+F:	drivers/platform/arm64/asus-hamoa-ec.c
+
 ASYMMETRIC KEYS
 M:	David Howells <dhowells@redhat.com>
 M:	Lukas Wunner <lukas@wunner.de>
diff --git a/drivers/platform/arm64/Kconfig b/drivers/platform/arm64/Kconfig
index 3f879410b311f5d172d08e765c85c3c296aa1f59..055cd40fae8efd5c82f41044c505ac6a692661ea 100644
--- a/drivers/platform/arm64/Kconfig
+++ b/drivers/platform/arm64/Kconfig
@@ -33,6 +33,21 @@ config EC_ACER_ASPIRE1
 	  laptop where this information is not properly exposed via the
 	  standard ACPI devices.
 
+config EC_ASUS_HAMOA
+	tristate "ASUS Zenbook A14 (Snapdragon X1) Embedded Controller driver"
+	depends on ARCH_QCOM || COMPILE_TEST
+	depends on I2C
+	depends on INPUT
+	select NEW_LEDS
+	select LEDS_CLASS
+	help
+	  Say M or Y here to enable the EC driver for the ASUS Zenbook A14
+	  with a Snapdragon X1 (UX3407QA). It provides the keyboard backlight,
+	  with Fn+F4 stepping through its levels.
+
+	  To compile this driver as a module, choose M here: the module will
+	  be called asus-hamoa-ec.
+
 config EC_ASUS_GLYMUR
 	tristate "ASUS Zenbook A16 (Qualcomm) Embedded Controller driver"
 	depends on ARCH_QCOM || COMPILE_TEST
diff --git a/drivers/platform/arm64/Makefile b/drivers/platform/arm64/Makefile
index 3bc3d4669c27bdd097945e406a2c20495d3cb1fc..05ce840afc85b0a40479e423862d45f9362486d2 100644
--- a/drivers/platform/arm64/Makefile
+++ b/drivers/platform/arm64/Makefile
@@ -7,6 +7,7 @@
 
 obj-$(CONFIG_EC_ACER_ASPIRE1)	+= acer-aspire1-ec.o
 obj-$(CONFIG_EC_ASUS_GLYMUR) += asus-glymur-ec.o
+obj-$(CONFIG_EC_ASUS_HAMOA) += asus-hamoa-ec.o
 obj-$(CONFIG_EC_HUAWEI_GAOKUN)	+= huawei-gaokun-ec.o
 obj-$(CONFIG_EC_LENOVO_YOGA_C630) += lenovo-yoga-c630.o
 obj-$(CONFIG_EC_LENOVO_THINKPAD_T14S) += lenovo-thinkpad-t14s.o
diff --git a/drivers/platform/arm64/asus-hamoa-ec.c b/drivers/platform/arm64/asus-hamoa-ec.c
new file mode 100644
index 0000000000000000000000000000000000000000..875d0b56005b637df8a43327edca1535aff8ce5c
--- /dev/null
+++ b/drivers/platform/arm64/asus-hamoa-ec.c
@@ -0,0 +1,322 @@
+// SPDX-License-Identifier: GPL-2.0-only
+/*
+ * Embedded Controller driver for the ASUS Zenbook A14 with a Snapdragon X1
+ * (UX3407QA).
+ *
+ * The EC is an ITE chip with ASUS firmware. It has a single I2C interface at
+ * 0x5b, the same one as the custom ASUS interface on the Snapdragon X2 models
+ * (see asus-glymur-ec.c, which this driver is based on). The Qualcomm derived
+ * interface at 0x76 of the X2 models does not exist here.
+ *
+ * Registers are read and written in pages: write the page and the register
+ * to 0x10, then read or write the data byte at 0x11. Commands go through a
+ * mailbox on page 0xc4, the same way the ACPI tables of the laptop do it.
+ */
+
+#include <linux/cleanup.h>
+#include <linux/container_of.h>
+#include <linux/delay.h>
+#include <linux/device.h>
+#include <linux/err.h>
+#include <linux/i2c.h>
+#include <linux/input.h>
+#include <linux/leds.h>
+#include <linux/lockdep.h>
+#include <linux/module.h>
+#include <linux/mutex.h>
+#include <linux/slab.h>
+
+#define ASUS_EC_REQ_REG			0x10
+#define ASUS_EC_RESP_REG		0x11
+
+#define ASUS_EC_PAGE_MAILBOX		0xc4
+ #define ASUS_EC_MBOX_REG_CMD		0x30
+ #define ASUS_EC_MBOX_REG_SUBCMD	0x31
+ #define ASUS_EC_MBOX_REG_DATA		0x32
+
+#define ASUS_EC_MBOX_CMD_KBD		0x01
+ #define ASUS_EC_MBOX_SUBCMD_KBD_EN	0x81
+  #define ASUS_EC_MBOX_DATA_KBD_EN	0x04
+ #define ASUS_EC_MBOX_SUBCMD_KBD_LVL	0x87
+
+#define ASUS_EC_KBD_MAX_BRIGHTNESS	3
+
+static const u8 asus_ec_kbd_levels[] = {
+	[0] = 0x00,
+	[1] = 0x55,
+	[2] = 0xaa,
+	[3] = 0xff,
+};
+
+struct asus_ec {
+	struct i2c_client *client;
+	/* Serializes all EC access, a mailbox command takes several transfers */
+	struct mutex lock;
+	struct led_classdev kbd_led;
+	struct input_handler kbd_handler;
+};
+
+static int asus_ec_readb(struct asus_ec *ec, u8 page, u8 reg, u8 *out)
+{
+	u8 sel[2] = { page, reg };
+	int ret;
+
+	lockdep_assert_held(&ec->lock);
+
+	ret = i2c_smbus_write_i2c_block_data(ec->client, ASUS_EC_REQ_REG,
+					     sizeof(sel), sel);
+	if (ret < 0)
+		return ret;
+
+	ret = i2c_smbus_read_byte_data(ec->client, ASUS_EC_RESP_REG);
+	if (ret < 0)
+		return ret;
+
+	*out = ret;
+
+	return 0;
+}
+
+static int asus_ec_writeb(struct asus_ec *ec, u8 page, u8 reg, u8 data)
+{
+	u8 sel[2] = { page, reg };
+	int ret;
+
+	lockdep_assert_held(&ec->lock);
+
+	ret = i2c_smbus_write_i2c_block_data(ec->client, ASUS_EC_REQ_REG,
+					     sizeof(sel), sel);
+	if (ret < 0)
+		return ret;
+
+	return i2c_smbus_write_byte_data(ec->client, ASUS_EC_RESP_REG, data);
+}
+
+static int asus_ec_wait_mailbox(struct asus_ec *ec)
+{
+	int ret, tries;
+	u8 status;
+
+	lockdep_assert_held(&ec->lock);
+
+	for (tries = 5; tries > 0; tries--) {
+		ret = asus_ec_readb(ec, ASUS_EC_PAGE_MAILBOX,
+				    ASUS_EC_MBOX_REG_CMD, &status);
+		if (ret < 0)
+			return ret;
+		if (!status)
+			return 0;
+		usleep_range(5000, 6000);
+	}
+
+	return -ETIMEDOUT;
+}
+
+static int asus_ec_mailbox_write(struct asus_ec *ec, u8 cmd, u8 sub, u8 data)
+{
+	int ret;
+
+	lockdep_assert_held(&ec->lock);
+
+	ret = asus_ec_wait_mailbox(ec);
+	if (ret < 0)
+		return ret == -ETIMEDOUT ? -EBUSY : ret;
+
+	ret = asus_ec_writeb(ec, ASUS_EC_PAGE_MAILBOX, ASUS_EC_MBOX_REG_SUBCMD, sub);
+	if (ret < 0)
+		return ret;
+
+	ret = asus_ec_writeb(ec, ASUS_EC_PAGE_MAILBOX, ASUS_EC_MBOX_REG_DATA, data);
+	if (ret < 0)
+		return ret;
+
+	ret = asus_ec_writeb(ec, ASUS_EC_PAGE_MAILBOX, ASUS_EC_MBOX_REG_CMD, cmd);
+	if (ret < 0)
+		return ret;
+
+	return asus_ec_wait_mailbox(ec);
+}
+
+static int asus_ec_kbd_led_set(struct led_classdev *led,
+			       enum led_brightness brightness)
+{
+	struct asus_ec *ec = container_of(led, struct asus_ec, kbd_led);
+	int ret;
+
+	if (brightness > ASUS_EC_KBD_MAX_BRIGHTNESS)
+		brightness = ASUS_EC_KBD_MAX_BRIGHTNESS;
+
+	guard(mutex)(&ec->lock);
+
+	/* Take the backlight over from the HID side of the EC */
+	ret = asus_ec_mailbox_write(ec, ASUS_EC_MBOX_CMD_KBD,
+				    ASUS_EC_MBOX_SUBCMD_KBD_EN,
+				    ASUS_EC_MBOX_DATA_KBD_EN);
+	if (ret < 0)
+		return ret;
+
+	return asus_ec_mailbox_write(ec, ASUS_EC_MBOX_CMD_KBD,
+				     ASUS_EC_MBOX_SUBCMD_KBD_LVL,
+				     asus_ec_kbd_levels[brightness]);
+}
+
+/*
+ * The backlight key comes from the HID keyboard, not from the EC. Watch for
+ * it on the input devices, go one level up and from the highest back to off,
+ * and keep the key from userspace, so it does not toggle the light as well.
+ */
+static bool asus_ec_kbd_filter(struct input_handle *handle, unsigned int type,
+			       unsigned int code, int value)
+{
+	struct asus_ec *ec = handle->private;
+	struct led_classdev *led = &ec->kbd_led;
+	unsigned int level;
+
+	if (type != EV_KEY || code != KEY_KBDILLUMTOGGLE)
+		return false;
+
+	if (value == 1) {
+		level = (led->brightness + 1) % (led->max_brightness + 1);
+		led_set_brightness(led, level);
+		led_classdev_notify_brightness_hw_changed(led, level);
+	}
+
+	return true;
+}
+
+static int asus_ec_kbd_connect(struct input_handler *handler,
+			       struct input_dev *dev,
+			       const struct input_device_id *id)
+{
+	struct input_handle *handle;
+	int ret;
+
+	handle = kzalloc_obj(*handle, GFP_KERNEL);
+	if (!handle)
+		return -ENOMEM;
+
+	handle->dev = dev;
+	handle->handler = handler;
+	handle->name = handler->name;
+	handle->private = container_of(handler, struct asus_ec, kbd_handler);
+
+	ret = input_register_handle(handle);
+	if (ret)
+		goto err_free;
+
+	ret = input_open_device(handle);
+	if (ret)
+		goto err_unregister;
+
+	return 0;
+
+err_unregister:
+	input_unregister_handle(handle);
+err_free:
+	kfree(handle);
+	return ret;
+}
+
+static void asus_ec_kbd_disconnect(struct input_handle *handle)
+{
+	input_close_device(handle);
+	input_unregister_handle(handle);
+	kfree(handle);
+}
+
+static const struct input_device_id asus_ec_kbd_ids[] = {
+	{
+		.flags = INPUT_DEVICE_ID_MATCH_EVBIT | INPUT_DEVICE_ID_MATCH_KEYBIT,
+		.evbit = { BIT_MASK(EV_KEY) },
+		.keybit = { [BIT_WORD(KEY_KBDILLUMTOGGLE)] = BIT_MASK(KEY_KBDILLUMTOGGLE) },
+	},
+	{}
+};
+
+static void asus_ec_kbd_handler_unregister(void *data)
+{
+	input_unregister_handler(data);
+}
+
+static int asus_ec_kbd_handler_register(struct device *dev, struct asus_ec *ec)
+{
+	int ret;
+
+	ec->kbd_handler.filter = asus_ec_kbd_filter;
+	ec->kbd_handler.connect = asus_ec_kbd_connect;
+	ec->kbd_handler.disconnect = asus_ec_kbd_disconnect;
+	ec->kbd_handler.name = "asus-hamoa-ec";
+	ec->kbd_handler.id_table = asus_ec_kbd_ids;
+
+	ret = input_register_handler(&ec->kbd_handler);
+	if (ret)
+		return ret;
+
+	return devm_add_action_or_reset(dev, asus_ec_kbd_handler_unregister,
+					&ec->kbd_handler);
+}
+
+static int asus_hamoa_ec_probe(struct i2c_client *client)
+{
+	struct device *dev = &client->dev;
+	struct asus_ec *ec;
+	int ret;
+
+	ec = devm_kzalloc_obj(dev, *ec);
+	if (!ec)
+		return -ENOMEM;
+
+	ec->client = client;
+	i2c_set_clientdata(client, ec);
+
+	ret = devm_mutex_init(dev, &ec->lock);
+	if (ret)
+		return ret;
+
+	/* Make sure the EC answers before registering anything */
+	scoped_guard(mutex, &ec->lock)
+		ret = asus_ec_wait_mailbox(ec);
+	if (ret < 0)
+		return dev_err_probe(dev, ret, "EC mailbox not ready\n");
+
+	ec->kbd_led.name = "asus::kbd_backlight";
+	ec->kbd_led.max_brightness = ASUS_EC_KBD_MAX_BRIGHTNESS;
+	ec->kbd_led.brightness_set_blocking = asus_ec_kbd_led_set;
+	ec->kbd_led.flags = LED_CORE_SUSPENDRESUME | LED_BRIGHT_HW_CHANGED;
+
+	ret = devm_led_classdev_register(dev, &ec->kbd_led);
+	if (ret)
+		return dev_err_probe(dev, ret, "Failed to register keyboard LED\n");
+
+	ret = asus_ec_kbd_handler_register(dev, ec);
+	if (ret)
+		return dev_err_probe(dev, ret, "Failed to watch the backlight key\n");
+
+	return 0;
+}
+
+static const struct of_device_id asus_hamoa_ec_of_match[] = {
+	{ .compatible = "asus,zenbook-a14-ux3407qa-ec" },
+	{}
+};
+MODULE_DEVICE_TABLE(of, asus_hamoa_ec_of_match);
+
+static const struct i2c_device_id asus_hamoa_ec_id[] = {
+	{ "asus-hamoa-ec" },
+	{}
+};
+MODULE_DEVICE_TABLE(i2c, asus_hamoa_ec_id);
+
+static struct i2c_driver asus_hamoa_ec_driver = {
+	.driver = {
+		.name = "asus-hamoa-ec",
+		.of_match_table = asus_hamoa_ec_of_match,
+	},
+	.probe = asus_hamoa_ec_probe,
+	.id_table = asus_hamoa_ec_id,
+};
+module_i2c_driver(asus_hamoa_ec_driver);
+
+MODULE_AUTHOR("Alexandru Marc Serdeliuc");
+MODULE_DESCRIPTION("ASUS Zenbook A14 (Snapdragon X1) Embedded Controller driver");
+MODULE_LICENSE("GPL");

-- 
2.51.0

