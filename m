From: Erik Peterson <emcp@enser.io>
Date: Thu, 24 Dec 2026 03:29:08 +0000
Subject: [PATCH v2 4/4] media: i2c: dw9807-vcm: Add DW9808 support
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261224-b4-dw9808-v2-4-bd526d8a1176@enser.io>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798082947; l=5130;
 i=emcp@enser.io; s=ultron; h=from:subject:message-id;
 bh=Wpv13wZCShsB/+hmpwvH9BmkUTTR37UNdHx2fxEjjSs=;
 b=5LK9nI3oHUUPDfcTDMSd4wTtmXFI2HigcZL/R8hZpcqIyWYCrmO7rJy5ABQCibNLyT6BQHfXq
 un5PFBIFMt8DXI9EeEtNXPOND3tE+R8x5XUu9l9HKJDlq0HZGmBxfj9
X-Developer-Key: i=emcp@enser.io; a=ed25519;
 pk=5sG48Lul+Vn7OzXu3VZrCWk5uvEFPYMXYnAV0TZR/tY=
X-Endpoint-Received: by B4 Relay for emcp@enser.io/ultron with auth_id=1598
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The DW9808 is programmed through the DW9807 registers. The driver
writes only CTL and the DAC, and leaves MODE (0x06) and RESONANCE (0x07)
as the part comes out of power-up. Samsung's actuator driver for the
DW9808 on the Galaxy Tab S6 also sets up ringing control after every
power-up:

  CTL = 0x01 (power down), CTL = 0x00, wait 5 ms,
  MODE = 0x61, RESONANCE = 0x1f, wait 1 ms,
  CTL = 0x02 (RING_EN), wait 1 ms

Add a "dongwoon,dw9808" match whose data selects this sequence, and run
it in resume for that part only. If it fails, power the part down again
before turning the supplies off. The DW9807 path is unchanged.

Tested on a Samsung Galaxy Tab S6 (SM8150), on a downstream tree with
the same driver changes: opening the lens subdev powers the actuator and
a sweep of the focus control moves the lens, with a reproducible
contrast peak (2x) near code 337 on a close target. On a Galaxy Tab S7+
(SM8250), whose rear camera has the same actuator, a contrast-search
autofocus driving focus_absolute brings near and far objects into
focus.

Signed-off-by: Erik Peterson <emcp@enser.io>
---
 drivers/media/i2c/dw9807-vcm.c | 67 ++++++++++++++++++++++++++++++++++++++++++
 1 file changed, 67 insertions(+)

diff --git a/drivers/media/i2c/dw9807-vcm.c b/drivers/media/i2c/dw9807-vcm.c
index f4448288b210..caaff32a6181 100644
--- a/drivers/media/i2c/dw9807-vcm.c
+++ b/drivers/media/i2c/dw9807-vcm.c
@@ -39,12 +39,30 @@
 #define DW9807_MODE_ADDR	0x06
 #define DW9807_RESONANCE_ADDR	0x07
 
+/*
+ * DW9808 ringing control, set up after every power-up as Samsung's actuator
+ * driver does: MODE and RESONANCE, then CTL with PD clear and RING_EN set.
+ */
+#define DW9807_CTL_PD		0x01
+#define DW9808_CTL_RING_EN	0x02
+#define DW9808_MODE_VAL		0x61
+#define DW9808_RESONANCE_VAL	0x1f
+
 #define MAX_RETRY		10
 
+struct dw9807_chip_info {
+	bool ring_mode;
+};
+
+static const struct dw9807_chip_info dw9808_info = {
+	.ring_mode = true,
+};
+
 struct dw9807_device {
 	struct v4l2_ctrl_handler ctrls_vcm;
 	struct v4l2_subdev sd;
 	u16 current_val;
+	bool ring_mode;
 	struct regulator *vdd;
 	struct regulator *vio;
 };
@@ -78,6 +96,30 @@ static int dw9807_i2c_check(struct i2c_client *client)
 	return status_result;
 }
 
+static int dw9808_setup_ring(struct i2c_client *client)
+{
+	int ret;
+
+	ret = i2c_smbus_write_byte_data(client, DW9807_MODE_ADDR,
+					DW9808_MODE_VAL);
+	if (ret)
+		return ret;
+
+	ret = i2c_smbus_write_byte_data(client, DW9807_RESONANCE_ADDR,
+					DW9808_RESONANCE_VAL);
+	if (ret)
+		return ret;
+	usleep_range(1000, 1100);
+
+	ret = i2c_smbus_write_byte_data(client, DW9807_CTL_ADDR,
+					DW9808_CTL_RING_EN);
+	if (ret)
+		return ret;
+	usleep_range(1000, 1100);
+
+	return 0;
+}
+
 static int dw9807_set_dac(struct i2c_client *client, u16 data)
 {
 	const char tx_data[3] = {
@@ -251,6 +293,14 @@ static int dw9807_vcm_resume(struct device *dev)
 
 	usleep_range(DW9807_POWER_SETTLE_US, DW9807_POWER_SETTLE_US + 1000);
 
+	/* DW9808: a power-down first, as Samsung's sequence does */
+	if (dw9807_dev->ring_mode) {
+		ret = i2c_smbus_write_byte_data(client, DW9807_CTL_ADDR,
+						DW9807_CTL_PD);
+		if (ret)
+			goto err_vio_off;
+	}
+
 	/* Power on */
 	ret = i2c_master_send(client, tx_data, sizeof(tx_data));
 	if (ret < 0) {
@@ -258,6 +308,15 @@ static int dw9807_vcm_resume(struct device *dev)
 		goto err_vio_off;
 	}
 
+	if (dw9807_dev->ring_mode) {
+		usleep_range(5000, 5500);
+		ret = dw9808_setup_ring(client);
+		if (ret) {
+			dev_err(dev, "ring mode setup failed: %d\n", ret);
+			goto err_power_down;
+		}
+	}
+
 	for (val = dw9807_dev->current_val % DW9807_CTRL_STEPS;
 	     val < dw9807_dev->current_val + DW9807_CTRL_STEPS - 1;
 	     val += DW9807_CTRL_STEPS) {
@@ -270,6 +329,9 @@ static int dw9807_vcm_resume(struct device *dev)
 
 	return 0;
 
+err_power_down:
+	/* Best effort: the supplies may be always on */
+	i2c_smbus_write_byte_data(client, DW9807_CTL_ADDR, DW9807_CTL_PD);
 err_vio_off:
 	regulator_disable(dw9807_dev->vio);
 err_vdd_off:
@@ -292,6 +354,7 @@ static bool dw9807_full_power(struct device *dev)
 
 static int dw9807_probe(struct i2c_client *client)
 {
+	const struct dw9807_chip_info *info;
 	struct dw9807_device *dw9807_dev;
 	bool full_power;
 	int rval;
@@ -300,6 +363,9 @@ static int dw9807_probe(struct i2c_client *client)
 	if (!dw9807_dev)
 		return -ENOMEM;
 
+	info = i2c_get_match_data(client);
+	dw9807_dev->ring_mode = info && info->ring_mode;
+
 	dw9807_dev->vdd = devm_regulator_get(&client->dev, "vdd");
 	if (IS_ERR(dw9807_dev->vdd))
 		return dev_err_probe(&client->dev, PTR_ERR(dw9807_dev->vdd),
@@ -378,6 +444,7 @@ static const struct of_device_id dw9807_of_table[] = {
 	{ .compatible = "dongwoon,dw9807-vcm" },
 	/* Compatibility for older firmware, NEVER USE THIS IN FIRMWARE! */
 	{ .compatible = "dongwoon,dw9807" },
+	{ .compatible = "dongwoon,dw9808", .data = &dw9808_info },
 	{ /* sentinel */ }
 };
 MODULE_DEVICE_TABLE(of, dw9807_of_table);

-- 
2.56.1

