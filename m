From: Erik Peterson <emcp@enser.io>
Date: Mon, 21 Dec 2026 07:48:47 +0000
Subject: [PATCH 3/3] media: i2c: dw9807-vcm: Add DW9808 support
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261221-b4-dw9808-v1-3-515c0f1545ce@enser.io>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797839328; l=4874;
 i=emcp@enser.io; s=ultron; h=from:subject:message-id;
 bh=zuH6+PLu/2DvGI8dX7Q0UabexyHTjeKOLkcNCp3KNyI=;
 b=efaVb3Smn7bU0sGUrHMAe/GysQLHdGQQFXzypslOWIBvGRfWcMR7R1Bor+b9P6a9t2XswFf4y
 rP6VNIa6lKoCoAvZHvpDVtyZnH3JJT/nyg6OH2RM439m2cNEveA3E1W
X-Developer-Key: i=emcp@enser.io; a=ed25519;
 pk=5sG48Lul+Vn7OzXu3VZrCWk5uvEFPYMXYnAV0TZR/tY=
X-Endpoint-Received: by B4 Relay for emcp@enser.io/ultron with auth_id=1598
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The DW9808 shares the DW9807 register map (CTL 0x02, MSB/LSB 0x03/0x04,
STATUS 0x05) but needs its ring (SAC) mode set up after every power-up.
This sequence is taken from Samsung's actuator driver for the Galaxy
Tab S6:

  CTL = 0x01 (power down), CTL = 0x00, wait 5 ms,
  MODE (0x06) = 0x61, RESONANCE (0x07) = 0x1f, wait 1 ms,
  CTL = 0x02 (RING_EN), wait 1 ms

Add a "dongwoon,dw9808" compatible whose match data selects ring mode,
and run the sequence on resume for that part only. The DW9807 path does
not change.

Tested on a Samsung Galaxy Tab S6 (SM8150), on a downstream tree with
the same driver changes: opening the lens subdev powers the actuator,
and sweeping the focus control moves the lens, with a repeatable
contrast peak (2x) near code 337 on a close target. On a Galaxy Tab S7+
(SM8250), whose rear camera has the same actuator, contrast-search
autofocus through focus_absolute brings near and far objects into focus.

The code and this changelog were prepared with the help of an AI coding
assistant. The submitter has reviewed both and takes responsibility for
them.

Signed-off-by: Erik Peterson <emcp@enser.io>
---
 drivers/media/i2c/dw9807-vcm.c | 62 ++++++++++++++++++++++++++++++++++++++++++
 1 file changed, 62 insertions(+)

diff --git a/drivers/media/i2c/dw9807-vcm.c b/drivers/media/i2c/dw9807-vcm.c
index e39561d68bc3..86ba4eb804f9 100644
--- a/drivers/media/i2c/dw9807-vcm.c
+++ b/drivers/media/i2c/dw9807-vcm.c
@@ -39,12 +39,29 @@
 #define DW9807_MODE_ADDR	0x06
 #define DW9807_RESONANCE_ADDR	0x07
 
+/*
+ * DW9808 ring (SAC) mode, programmed after every power-up: MODE and
+ * RESONANCE, then CTL with PD clear and RING_EN set.
+ */
+#define DW9808_MODE_VAL		0x61
+#define DW9808_RESONANCE_VAL	0x1f
+#define DW9808_CTL_RING_EN	0x02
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
@@ -124,6 +141,21 @@ static int dw9807_i2c_check(struct i2c_client *client)
 	return status_result;
 }
 
+static int dw9807_write_reg(struct i2c_client *client, u8 reg, u8 val)
+{
+	const char tx_data[2] = { reg, val };
+	int ret;
+
+	ret = i2c_master_send(client, tx_data, sizeof(tx_data));
+	if (ret < 0) {
+		dev_err(&client->dev, "I2C write 0x%02x fail ret = %d\n",
+			reg, ret);
+		return ret;
+	}
+
+	return 0;
+}
+
 static int dw9807_set_dac(struct i2c_client *client, u16 data)
 {
 	const char tx_data[3] = {
@@ -228,6 +260,7 @@ static int dw9807_init_controls(struct dw9807_device *dev_vcm)
 
 static int dw9807_probe(struct i2c_client *client)
 {
+	const struct dw9807_chip_info *info;
 	struct dw9807_device *dw9807_dev;
 	int rval;
 
@@ -235,6 +268,9 @@ static int dw9807_probe(struct i2c_client *client)
 	if (dw9807_dev == NULL)
 		return -ENOMEM;
 
+	info = i2c_get_match_data(client);
+	dw9807_dev->ring_mode = info && info->ring_mode;
+
 	dw9807_dev->vdd = devm_regulator_get_optional(&client->dev, "vdd");
 	if (IS_ERR(dw9807_dev->vdd)) {
 		if (PTR_ERR(dw9807_dev->vdd) != -ENODEV)
@@ -366,6 +402,13 @@ static int  __maybe_unused dw9807_vcm_resume(struct device *dev)
 	if (ret)
 		return ret;
 
+	/* DW9808: pulse power-down first, as the vendor sequence does */
+	if (dw9807_dev->ring_mode) {
+		ret = dw9807_write_reg(client, DW9807_CTL_ADDR, 0x01);
+		if (ret)
+			goto err_power_off;
+	}
+
 	/* Power on */
 	ret = i2c_master_send(client, tx_data, sizeof(tx_data));
 	if (ret < 0) {
@@ -373,6 +416,24 @@ static int  __maybe_unused dw9807_vcm_resume(struct device *dev)
 		goto err_power_off;
 	}
 
+	if (dw9807_dev->ring_mode) {
+		usleep_range(5000, 5500);
+		ret = dw9807_write_reg(client, DW9807_MODE_ADDR,
+				       DW9808_MODE_VAL);
+		if (!ret)
+			ret = dw9807_write_reg(client, DW9807_RESONANCE_ADDR,
+					       DW9808_RESONANCE_VAL);
+		if (ret)
+			goto err_power_off;
+		usleep_range(1000, 1100);
+
+		ret = dw9807_write_reg(client, DW9807_CTL_ADDR,
+				       DW9808_CTL_RING_EN);
+		if (ret)
+			goto err_power_off;
+		usleep_range(1000, 1100);
+	}
+
 	for (val = dw9807_dev->current_val % DW9807_CTRL_STEPS;
 	     val < dw9807_dev->current_val + DW9807_CTRL_STEPS - 1;
 	     val += DW9807_CTRL_STEPS) {
@@ -420,6 +481,7 @@ static const struct of_device_id dw9807_of_table[] = {
 	{ .compatible = "dongwoon,dw9807-vcm" },
 	/* Compatibility for older firmware, NEVER USE THIS IN FIRMWARE! */
 	{ .compatible = "dongwoon,dw9807" },
+	{ .compatible = "dongwoon,dw9808", .data = &dw9808_info },
 	{ /* sentinel */ }
 };
 MODULE_DEVICE_TABLE(of, dw9807_of_table);

-- 
2.56.1

