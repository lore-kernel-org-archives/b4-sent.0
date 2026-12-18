From: Jiang Tianyou <jiangtianyou189@gmail.com>
Date: Fri, 18 Dec 2026 15:48:33 +0000
Subject: [PATCH v2 2/2] Input: tm2-touchkey - add support for
 cypress,zeroflte-touchkey
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261218-input-tm2-touchkey-zeroflte-v2-2-3fd597b5c092@gmail.com>
References: <20261218-input-tm2-touchkey-zeroflte-v2-0-3fd597b5c092@gmail.com>
In-Reply-To: <20261218-input-tm2-touchkey-zeroflte-v2-0-3fd597b5c092@gmail.com>
To: stephan@gerhold.net, robh@kernel.org, krzk+dt@kernel.org, 
 dmitry.torokhov@gmail.com, conor+dt@kernel.org
Cc: linux-kernel@vger.kernel.org, linux-input@vger.kernel.org, 
 devicetree@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797608911; l=5091;
 i=jiangtianyou189@gmail.com; s=default; h=from:subject:message-id;
 bh=UiT2OEjh1DRpbw35SsSOPLhK0+mVmCBf028xdUDb/3g=;
 b=A21LcsaRofmJHt7GSvkd57wD90htTzv7aiGJ6MZ69Ks2diWg3oOctkjhh5fQ7tRxqjM0ocLnZ
 5dyUGyH0Xh1A4BPKOXiSm1Oz/Jiq42oNexFJQJ0SvJcDqHVPHWjNW9k
X-Developer-Key: i=jiangtianyou189@gmail.com; a=ed25519;
 pk=4uLehdKTyYvyZDq7e33C2k5cY7Jo95krjI//yU5NOKo=
X-Endpoint-Received: by B4 Relay for jiangtianyou189@gmail.com/default with auth_id=1914
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Samsung Galaxy S6 (zeroflte) boards use a Cypress capacitive touchkey
controller that shares the same I2C keycode register (0x03), regulator
power-up sequencing, and keycode mapping as the TM2 touchkey controller,
but encodes events in register 0x03 as a two-bit status field per key:

  0b00 - no event
  0b01 - key pressed
  0b10 - key released

It also does not implement the TM2 I2C LED control protocol.

Extend struct touchkey_variant with bitmask_events and no_led flags,
track per-key pressed state (releasing any held keys on suspend), and
add the "cypress,zeroflte-touchkey" match entry.

Signed-off-by: Jiang Tianyou <jiangtianyou189@gmail.com>
---
 drivers/input/keyboard/tm2-touchkey.c | 80 ++++++++++++++++++++++++++++++++++-
 1 file changed, 79 insertions(+), 1 deletion(-)

diff --git a/drivers/input/keyboard/tm2-touchkey.c b/drivers/input/keyboard/tm2-touchkey.c
index 2f5ea04..237bdd9 100644
--- a/drivers/input/keyboard/tm2-touchkey.c
+++ b/drivers/input/keyboard/tm2-touchkey.c
@@ -32,6 +32,17 @@
 #define TM2_TOUCHKEY_BIT_KEYCODE	GENMASK(2, 0)
 #define TM2_TOUCHKEY_LED_VOLTAGE_MIN	2500000
 #define TM2_TOUCHKEY_LED_VOLTAGE_MAX	3300000
+#define TM2_TOUCHKEY_MAX_KEYS		4
+
+/*
+ * Zeroflte Cypress touchkey register 0x03 uses a 2-bit status field per key:
+ *   0b00: no event
+ *   0b01: key pressed
+ *   0b10: key released
+ */
+#define ZEROFLTE_TOUCHKEY_KEY_MASK	GENMASK(1, 0)
+#define ZEROFLTE_TOUCHKEY_KEY_PRESS	0x1
+#define ZEROFLTE_TOUCHKEY_KEY_RELEASE	0x2
 
 struct touchkey_variant {
 	u8 keycode_reg;
@@ -39,6 +50,8 @@ struct touchkey_variant {
 	u8 cmd_led_on;
 	u8 cmd_led_off;
 	bool no_reg;
+	bool no_led;
+	bool bitmask_events;
 	bool fixed_regulator;
 };
 
@@ -49,7 +62,8 @@ struct tm2_touchkey_data {
 	struct regulator *vdd;
 	struct regulator_bulk_data regulators[3];
 	const struct touchkey_variant *variant;
-	u32 keycodes[4];
+	u32 keycodes[TM2_TOUCHKEY_MAX_KEYS];
+	bool pressed[TM2_TOUCHKEY_MAX_KEYS];
 	int num_keycodes;
 };
 
@@ -82,6 +96,12 @@ static const struct touchkey_variant tc360_touchkey_variant = {
 	.cmd_led_off = TM2_TOUCHKEY_CMD_LED_OFF,
 };
 
+static const struct touchkey_variant zeroflte_touchkey_variant = {
+	.keycode_reg = 0x03,
+	.no_led = true,
+	.bitmask_events = true,
+};
+
 static int tm2_touchkey_led_brightness_set(struct led_classdev *led_dev,
 					    enum led_brightness brightness)
 {
@@ -130,6 +150,40 @@ static void tm2_touchkey_power_disable(void *data)
 			       touchkey->regulators);
 }
 
+static void tm2_touchkey_report_bitmask(struct tm2_touchkey_data *touchkey,
+					int data)
+{
+	unsigned int state;
+	bool press, updated = false;
+	int i;
+
+	for (i = 0; i < touchkey->num_keycodes; i++) {
+		state = (data >> (2 * i)) & ZEROFLTE_TOUCHKEY_KEY_MASK;
+		switch (state) {
+		case ZEROFLTE_TOUCHKEY_KEY_PRESS:
+			press = true;
+			break;
+		case ZEROFLTE_TOUCHKEY_KEY_RELEASE:
+			press = false;
+			break;
+		default:
+			continue;
+		}
+
+		if (press == touchkey->pressed[i])
+			continue;
+
+		touchkey->pressed[i] = press;
+		input_event(touchkey->input_dev, EV_MSC, MSC_SCAN, i);
+		input_report_key(touchkey->input_dev, touchkey->keycodes[i],
+				 press);
+		updated = true;
+	}
+
+	if (updated)
+		input_sync(touchkey->input_dev);
+}
+
 static irqreturn_t tm2_touchkey_irq_handler(int irq, void *devid)
 {
 	struct tm2_touchkey_data *touchkey = devid;
@@ -148,6 +202,11 @@ static irqreturn_t tm2_touchkey_irq_handler(int irq, void *devid)
 		goto out;
 	}
 
+	if (touchkey->variant->bitmask_events) {
+		tm2_touchkey_report_bitmask(touchkey, data);
+		return IRQ_HANDLED;
+	}
+
 	index = (data & TM2_TOUCHKEY_BIT_KEYCODE) - 1;
 	if (index < 0 || index >= touchkey->num_keycodes) {
 		dev_warn(&touchkey->client->dev,
@@ -276,6 +335,9 @@ static int tm2_touchkey_probe(struct i2c_client *client)
 		return error;
 	}
 
+	if (touchkey->variant->no_led)
+		return 0;
+
 	/* led device */
 	touchkey->led_dev.name = TM2_TOUCHKEY_DEV_NAME;
 	touchkey->led_dev.brightness = LED_ON;
@@ -300,8 +362,21 @@ static int tm2_touchkey_suspend(struct device *dev)
 {
 	struct i2c_client *client = to_i2c_client(dev);
 	struct tm2_touchkey_data *touchkey = i2c_get_clientdata(client);
+	int i;
 
 	disable_irq(client->irq);
+
+	if (touchkey->variant->bitmask_events) {
+		for (i = 0; i < touchkey->num_keycodes; i++) {
+			if (!touchkey->pressed[i])
+				continue;
+			touchkey->pressed[i] = false;
+			input_report_key(touchkey->input_dev,
+					 touchkey->keycodes[i], 0);
+		}
+		input_sync(touchkey->input_dev);
+	}
+
 	tm2_touchkey_power_disable(touchkey);
 
 	return 0;
@@ -341,6 +416,9 @@ static const struct of_device_id tm2_touchkey_of_match[] = {
 	}, {
 		.compatible = "cypress,aries-touchkey",
 		.data = &aries_touchkey_variant,
+	}, {
+		.compatible = "cypress,zeroflte-touchkey",
+		.data = &zeroflte_touchkey_variant,
 	}, {
 		.compatible = "coreriver,tc360-touchkey",
 		.data = &tc360_touchkey_variant,

-- 
2.56.1

