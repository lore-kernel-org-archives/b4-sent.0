From: Jiang Tianyou <jiangtianyou189@gmail.com>
Date: Mon, 21 Dec 2026 00:35:04 +0000
Subject: [PATCH v3 3/4] mfd: sec: Add support for Samsung S2MPB02
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261221-regulator-s2mpb02-v3-3-98160fd7eabf@gmail.com>
References: <20261221-regulator-s2mpb02-v3-0-98160fd7eabf@gmail.com>
In-Reply-To: <20261221-regulator-s2mpb02-v3-0-98160fd7eabf@gmail.com>
To: krzk+dt@kernel.org, andre.draszik@linaro.org, conor+dt@kernel.org, 
 lee@kernel.org, broonie@kernel.org, lgirdwood@gmail.com, robh@kernel.org
Cc: devicetree@vger.kernel.org, linux-kernel@vger.kernel.org, 
 linux-leds@vger.kernel.org, mfd@lists.linux.dev, 
 linux-samsung-soc@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797813301; l=4097;
 i=jiangtianyou189@gmail.com; s=default; h=from:subject:message-id;
 bh=ucVyC5xOIALQox1Sb8h65vozCVMx0vv/tQn08HOF4fA=;
 b=NV3t0HnxTWpCzIDqTVN6OvjG/JLCbSiKav4/hvzy9CWafT9XfYjoyWn34Y2ht2U1b9r3+suIx
 871mOO+L1WwBV318sLdv9omKM5ck9lv5lB3AnKwZFrPf3SC9D+goAy5
X-Developer-Key: i=jiangtianyou189@gmail.com; a=ed25519;
 pk=4uLehdKTyYvyZDq7e33C2k5cY7Jo95krjI//yU5NOKo=
X-Endpoint-Received: by B4 Relay for jiangtianyou189@gmail.com/default with auth_id=1914
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The S2MPB02 companion PMIC shares its I2C address between the
regulators and a flash controller. Match the PMIC in the Samsung
I2C transport and provide a common regmap to the regulator cell.
The regulators do not need an IRQ. Leave the flash controller and
its interrupts for a future driver.

Signed-off-by: Jiang Tianyou <jiangtianyou189@gmail.com>
---
 drivers/mfd/Kconfig              |  2 +-
 drivers/mfd/sec-common.c         |  8 ++++++++
 drivers/mfd/sec-i2c.c            | 11 +++++++++++
 drivers/mfd/sec-irq.c            |  1 +
 include/linux/mfd/samsung/core.h |  1 +
 5 files changed, 22 insertions(+), 1 deletion(-)

diff --git a/drivers/mfd/Kconfig b/drivers/mfd/Kconfig
index 87ed55c..246c744 100644
--- a/drivers/mfd/Kconfig
+++ b/drivers/mfd/Kconfig
@@ -1456,7 +1456,7 @@ config MFD_SEC_ACPM
 	  called sec-acpm.
 
 config MFD_SEC_I2C
-	tristate "Samsung Electronics S2MPA/S2MPS1X/S2MPU/S5M series PMICs"
+	tristate "Samsung Electronics S2MPA/S2MPB/S2MPS1X/S2MPU/S5M series PMICs"
 	depends on I2C=y
 	depends on OF
 	select MFD_SEC_CORE
diff --git a/drivers/mfd/sec-common.c b/drivers/mfd/sec-common.c
index 81d8ea8..96f6f49 100644
--- a/drivers/mfd/sec-common.c
+++ b/drivers/mfd/sec-common.c
@@ -93,6 +93,10 @@ static const struct mfd_cell s2mpa01_devs[] = {
 	MFD_CELL_RES("s2mps14-rtc", s2mps14_rtc_resources),
 };
 
+static const struct mfd_cell s2mpb02_devs[] = {
+	MFD_CELL_NAME("s2mpb02-regulator"),
+};
+
 static const struct mfd_cell s2mpu02_devs[] = {
 	MFD_CELL_NAME("s2mpu02-regulator"),
 };
@@ -241,6 +245,10 @@ int sec_pmic_probe(struct device *dev, int device_type, unsigned int irq,
 		sec_devs = s2mpa01_devs;
 		num_sec_devs = ARRAY_SIZE(s2mpa01_devs);
 		break;
+	case S2MPB02:
+		sec_devs = s2mpb02_devs;
+		num_sec_devs = ARRAY_SIZE(s2mpb02_devs);
+		break;
 	case S2MPG10:
 		sec_devs = s2mpg10_devs;
 		num_sec_devs = ARRAY_SIZE(s2mpg10_devs);
diff --git a/drivers/mfd/sec-i2c.c b/drivers/mfd/sec-i2c.c
index 4eec8f7..b9589a1 100644
--- a/drivers/mfd/sec-i2c.c
+++ b/drivers/mfd/sec-i2c.c
@@ -93,6 +93,11 @@ static const struct regmap_config s2mpa01_regmap_config = {
 	.cache_type = REGCACHE_FLAT,
 };
 
+static const struct regmap_config s2mpb02_regmap_config = {
+	.reg_bits = 8,
+	.val_bits = 8,
+};
+
 static const struct regmap_config s2mps11_regmap_config = {
 	.reg_bits = 8,
 	.val_bits = 8,
@@ -195,6 +200,11 @@ static const struct sec_pmic_i2c_platform_data s2mpa01_data = {
 	.device_type = S2MPA01,
 };
 
+static const struct sec_pmic_i2c_platform_data s2mpb02_data = {
+	.regmap_cfg = &s2mpb02_regmap_config,
+	.device_type = S2MPB02,
+};
+
 static const struct sec_pmic_i2c_platform_data s2mps11_data = {
 	.regmap_cfg = &s2mps11_regmap_config,
 	.device_type = S2MPS11X,
@@ -238,6 +248,7 @@ static const struct sec_pmic_i2c_platform_data s5m8767_data = {
 static const struct of_device_id sec_pmic_i2c_of_match[] = {
 	{ .compatible = "samsung,s2dos05", .data = &s2dos05_data, },
 	{ .compatible = "samsung,s2mpa01-pmic", .data = &s2mpa01_data, },
+	{ .compatible = "samsung,s2mpb02", .data = &s2mpb02_data, },
 	{ .compatible = "samsung,s2mps11-pmic", .data = &s2mps11_data, },
 	{ .compatible = "samsung,s2mps13-pmic", .data = &s2mps13_data, },
 	{ .compatible = "samsung,s2mps14-pmic", .data = &s2mps14_data, },
diff --git a/drivers/mfd/sec-irq.c b/drivers/mfd/sec-irq.c
index 4286280..6f5d2ac 100644
--- a/drivers/mfd/sec-irq.c
+++ b/drivers/mfd/sec-irq.c
@@ -487,6 +487,7 @@ struct regmap_irq_chip_data *sec_irq_init(struct sec_pmic_dev *sec_pmic)
 		sec_irq_chip = &s5m8767_irq_chip;
 		break;
 	case S2DOS05:
+	case S2MPB02:
 		return NULL;
 	case S2MPA01:
 		sec_irq_chip = &s2mps14_irq_chip;
diff --git a/include/linux/mfd/samsung/core.h b/include/linux/mfd/samsung/core.h
index e489ca0..8b571c6 100644
--- a/include/linux/mfd/samsung/core.h
+++ b/include/linux/mfd/samsung/core.h
@@ -39,6 +39,7 @@ enum sec_device_type {
 	S5M8767X,
 	S2DOS05,
 	S2MPA01,
+	S2MPB02,
 	S2MPG10,
 	S2MPG11,
 	S2MPS11X,

-- 
2.56.1

