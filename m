From: Xingjian Du <xingjian.du97@gmail.com>
Date: Sun, 27 Dec 2026 23:38:53 -0500
Subject: [PATCH 2/2] regulator: isl6271a: add DT support, mask readback,
 keep slew rate
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261227-b4-series-2-isl6271a-v1-2-5854436b4ab5@gmail.com>
References: <20261227-b4-series-2-isl6271a-v1-0-5854436b4ab5@gmail.com>
In-Reply-To: <20261227-b4-series-2-isl6271a-v1-0-5854436b4ab5@gmail.com>
To: Liam Girdwood <lgirdwood@gmail.com>, Mark Brown <broonie@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: devicetree@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-kernel@vger.kernel.org, Xingjian Du <xingjian.du97@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798432731; l=5539;
 i=xingjian.du97@gmail.com; s=20261228; h=from:subject:message-id;
 bh=XGjVk4JPcHfdb9aUJS4suTW48tbrHRszjSQ+DyIjEHE=;
 b=IvdkT+l2M39ins1z9SJaBRYUpc2tkNdeq4kDzGRAzcZtxsjjjvhT/CKxKMn9fnGjnaFAoiUfU
 q/dML/y2tPBAMr8aGj737OumA5Qwu9rVKyB86BC6YmFDkVikiFOBlG6
X-Developer-Key: i=xingjian.du97@gmail.com; a=ed25519;
 pk=GpFy4vAWEcPF9KpjB4bG0NmCI97UaWCgbQow8i5E0gc=
X-Endpoint-Received: by B4 Relay for xingjian.du97@gmail.com/20261228 with auth_id=2024
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The ISL6271A driver previously only supported legacy board-file platform
data, which has been removed for PXA27x machines such as the Sharp
Zaurus SL-Cxx00 series. Add Device Tree matching (isil,isl6271a) with
regulator subnode names (core-buck, ldo1, ldo2), and fix register
handling and probing for reliable DVFS:

- Mask the readback value in isl6271a_get_voltage_sel() with 0x0f. Per
  the ISL6271A datasheet, bits 3:0 hold the 4-bit voltage DAC code while
  bits 5:4 hold the slew-rate setting. On Zaurus hardware the chip reads
  back 0x1a (1.35 V with 1 mV/us slew rate), which exceeds n_voltages
  (16) if left unmasked.
- Preserve bits D5:D4 = 01 (0x10, 1 mV/us default slew rate) when
  writing the voltage selector byte in isl6271a_set_voltage_sel(),
  rather than clearing them to 00 (0.5 mV/us).
- Set ramp_delay = 500 (500 uV/us, a 2x safety margin over the 1 mV/us
  nominal slew rate) on Core Buck so the regulator core waits for the
  core rail to settle before cpufreq-dt raises the CPU frequency.
- Check that the chip responds over I2C with an initial
  i2c_smbus_read_byte() in probe(), and log isl_rd[i].name via
  dev_err_probe() instead of dereferencing i2c_client_get_device_id(),
  which can be NULL on Device Tree probes.

Signed-off-by: Xingjian Du <xingjian.du97@gmail.com>
---
 drivers/regulator/isl6271a-regulator.c | 44 +++++++++++++++++++++++++++-------
 1 file changed, 36 insertions(+), 8 deletions(-)

diff --git a/drivers/regulator/isl6271a-regulator.c b/drivers/regulator/isl6271a-regulator.c
index 819324033..efcf82e3e 100644
--- a/drivers/regulator/isl6271a-regulator.c
+++ b/drivers/regulator/isl6271a-regulator.c
@@ -8,6 +8,7 @@
  */
 
 #include <linux/kernel.h>
+#include <linux/mod_devicetable.h>
 #include <linux/module.h>
 #include <linux/init.h>
 #include <linux/err.h>
@@ -19,6 +20,9 @@
 #define	ISL6271A_VOLTAGE_MIN	850000
 #define	ISL6271A_VOLTAGE_MAX	1600000
 #define	ISL6271A_VOLTAGE_STEP	50000
+#define	ISL6271A_VOLTAGE_MASK	0x0f
+/* D5:D4 = 01 selects the default 1 mV/us slew rate (matching Sharp 0x1a). */
+#define	ISL6271A_SLEW_1MV_US	0x10
 
 /* PMIC details */
 struct isl_pmic {
@@ -38,7 +42,11 @@ static int isl6271a_get_voltage_sel(struct regulator_dev *dev)
 		dev_err(&pmic->client->dev, "Error getting voltage\n");
 
 	mutex_unlock(&pmic->mtx);
-	return idx;
+	if (idx < 0)
+		return idx;
+
+	/* Voltage DAC code is in bits 3:0; bits 5:4 hold the slew rate. */
+	return idx & ISL6271A_VOLTAGE_MASK;
 }
 
 static int isl6271a_set_voltage_sel(struct regulator_dev *dev,
@@ -49,7 +57,9 @@ static int isl6271a_set_voltage_sel(struct regulator_dev *dev,
 
 	mutex_lock(&pmic->mtx);
 
-	err = i2c_smbus_write_byte(pmic->client, selector);
+	err = i2c_smbus_write_byte(pmic->client,
+				   (selector & ISL6271A_VOLTAGE_MASK) |
+				   ISL6271A_SLEW_1MV_US);
 	if (err < 0)
 		dev_err(&pmic->client->dev, "Error setting voltage\n");
 
@@ -71,6 +81,8 @@ static const struct regulator_ops isl_fixed_ops = {
 static const struct regulator_desc isl_rd[] = {
 	{
 		.name		= "Core Buck",
+		.of_match	= "core-buck",
+		.regulators_node = "regulators",
 		.id		= 0,
 		.n_voltages	= 16,
 		.ops		= &isl_core_ops,
@@ -78,8 +90,11 @@ static const struct regulator_desc isl_rd[] = {
 		.owner		= THIS_MODULE,
 		.min_uV		= ISL6271A_VOLTAGE_MIN,
 		.uV_step	= ISL6271A_VOLTAGE_STEP,
+		.ramp_delay	= 500,
 	}, {
 		.name		= "LDO1",
+		.of_match	= "ldo1",
+		.regulators_node = "regulators",
 		.id		= 1,
 		.n_voltages	= 1,
 		.ops		= &isl_fixed_ops,
@@ -88,6 +103,8 @@ static const struct regulator_desc isl_rd[] = {
 		.min_uV		= 1100000,
 	}, {
 		.name		= "LDO2",
+		.of_match	= "ldo2",
+		.regulators_node = "regulators",
 		.id		= 2,
 		.n_voltages	= 1,
 		.ops		= &isl_fixed_ops,
@@ -99,16 +116,20 @@ static const struct regulator_desc isl_rd[] = {
 
 static int isl6271a_probe(struct i2c_client *i2c)
 {
-	const struct i2c_device_id *id = i2c_client_get_device_id(i2c);
 	struct regulator_dev *rdev;
 	struct regulator_config config = { };
 	struct regulator_init_data *init_data	= dev_get_platdata(&i2c->dev);
 	struct isl_pmic *pmic;
-	int i;
+	int i, ret;
 
 	if (!i2c_check_functionality(i2c->adapter, I2C_FUNC_SMBUS_BYTE_DATA))
 		return -EIO;
 
+	ret = i2c_smbus_read_byte(i2c);
+	if (ret < 0)
+		return dev_err_probe(&i2c->dev, ret,
+				     "failed to read initial voltage\n");
+
 	pmic = devm_kzalloc_obj(&i2c->dev, struct isl_pmic);
 	if (!pmic)
 		return -ENOMEM;
@@ -126,10 +147,10 @@ static int isl6271a_probe(struct i2c_client *i2c)
 		config.driver_data = pmic;
 
 		rdev = devm_regulator_register(&i2c->dev, &isl_rd[i], &config);
-		if (IS_ERR(rdev)) {
-			dev_err(&i2c->dev, "failed to register %s\n", id->name);
-			return PTR_ERR(rdev);
-		}
+		if (IS_ERR(rdev))
+			return dev_err_probe(&i2c->dev, PTR_ERR(rdev),
+					     "failed to register %s\n",
+					     isl_rd[i].name);
 	}
 
 	i2c_set_clientdata(i2c, pmic);
@@ -144,9 +165,16 @@ static const struct i2c_device_id isl6271a_id[] = {
 
 MODULE_DEVICE_TABLE(i2c, isl6271a_id);
 
+static const struct of_device_id isl6271a_of_match[] = {
+	{ .compatible = "isil,isl6271a" },
+	{ }
+};
+MODULE_DEVICE_TABLE(of, isl6271a_of_match);
+
 static struct i2c_driver isl6271a_i2c_driver = {
 	.driver = {
 		.name = "isl6271a",
+		.of_match_table = isl6271a_of_match,
 		.probe_type = PROBE_PREFER_ASYNCHRONOUS,
 	},
 	.probe = isl6271a_probe,

-- 
2.98.0

