From: Jiang Tianyou <jiangtianyou189@gmail.com>
Date: Sun, 20 Dec 2026 09:05:05 +0000
Subject: [PATCH v3 2/2] Input: tm2-touchkey - add support for
 cypress,zeroflte-touchkey
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261220-input-tm2-touchkey-zeroflte-v3-2-bffffa0a47f3@gmail.com>
References: <20261220-input-tm2-touchkey-zeroflte-v3-0-bffffa0a47f3@gmail.com>
In-Reply-To: <20261220-input-tm2-touchkey-zeroflte-v3-0-bffffa0a47f3@gmail.com>
To: conor+dt@kernel.org, stephan@gerhold.net, krzk+dt@kernel.org, 
 robh@kernel.org, dmitry.torokhov@gmail.com
Cc: devicetree@vger.kernel.org, linux-input@vger.kernel.org, 
 linux-kernel@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797757504; l=3922;
 i=jiangtianyou189@gmail.com; s=default; h=from:subject:message-id;
 bh=k2Ej9APlXWLbe8E7PKs1kbwlA7ByGfosU/NFdXq3rEM=;
 b=ea+hih5PDmkg4BL9kWLOTZzdoBBIRVU4org8oucytl5KU5VA9htVnaFDu5gE0d/Hx5u9Bz9eO
 KBjPgnoiiW5DTdGePhv8weQpPpI1WB7IhxeV8gp9EJM6f90Y+LLAdj5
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

Decode the two-bit events, ignoring reserved values, and skip LED
registration for this variant. Let the input core filter duplicate
key transitions and release held keys on suspend.

Signed-off-by: Jiang Tianyou <jiangtianyou189@gmail.com>
---
 drivers/input/keyboard/tm2-touchkey.c | 53 +++++++++++++++++++++++++++++++++++
 1 file changed, 53 insertions(+)

diff --git a/drivers/input/keyboard/tm2-touchkey.c b/drivers/input/keyboard/tm2-touchkey.c
index 2f5ea04..094ce89 100644
--- a/drivers/input/keyboard/tm2-touchkey.c
+++ b/drivers/input/keyboard/tm2-touchkey.c
@@ -33,12 +33,24 @@
 #define TM2_TOUCHKEY_LED_VOLTAGE_MIN	2500000
 #define TM2_TOUCHKEY_LED_VOLTAGE_MAX	3300000
 
+/*
+ * Zeroflte Cypress touchkey register 0x03 uses a 2-bit status field per key:
+ *   0b00: no event
+ *   0b01: key pressed
+ *   0b10: key released
+ */
+#define ZEROFLTE_TOUCHKEY_KEY_MASK	GENMASK(1, 0)
+#define ZEROFLTE_TOUCHKEY_KEY_PRESS	0x1
+#define ZEROFLTE_TOUCHKEY_KEY_RELEASE	0x2
+
 struct touchkey_variant {
 	u8 keycode_reg;
 	u8 base_reg;
 	u8 cmd_led_on;
 	u8 cmd_led_off;
 	bool no_reg;
+	bool no_led;
+	bool bitmask_events;
 	bool fixed_regulator;
 };
 
@@ -82,6 +94,12 @@ static const struct touchkey_variant tc360_touchkey_variant = {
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
@@ -130,6 +148,30 @@ static void tm2_touchkey_power_disable(void *data)
 			       touchkey->regulators);
 }
 
+static void tm2_touchkey_report_bitmask(struct tm2_touchkey_data *touchkey,
+					u8 data)
+{
+	struct input_dev *input = touchkey->input_dev;
+	bool reported = false;
+	unsigned int state;
+	int i;
+
+	for (i = 0; i < touchkey->num_keycodes; i++) {
+		state = (data >> (2 * i)) & ZEROFLTE_TOUCHKEY_KEY_MASK;
+		if (state != ZEROFLTE_TOUCHKEY_KEY_PRESS &&
+		    state != ZEROFLTE_TOUCHKEY_KEY_RELEASE)
+			continue;
+
+		input_event(input, EV_MSC, MSC_SCAN, i);
+		input_report_key(input, touchkey->keycodes[i],
+				 state == ZEROFLTE_TOUCHKEY_KEY_PRESS);
+		reported = true;
+	}
+
+	if (reported)
+		input_sync(input);
+}
+
 static irqreturn_t tm2_touchkey_irq_handler(int irq, void *devid)
 {
 	struct tm2_touchkey_data *touchkey = devid;
@@ -148,6 +190,11 @@ static irqreturn_t tm2_touchkey_irq_handler(int irq, void *devid)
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
@@ -276,6 +323,9 @@ static int tm2_touchkey_probe(struct i2c_client *client)
 		return error;
 	}
 
+	if (touchkey->variant->no_led)
+		return 0;
+
 	/* led device */
 	touchkey->led_dev.name = TM2_TOUCHKEY_DEV_NAME;
 	touchkey->led_dev.brightness = LED_ON;
@@ -341,6 +391,9 @@ static const struct of_device_id tm2_touchkey_of_match[] = {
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

