From: Jiang Tianyou <jiangtianyou189@gmail.com>
Date: Sat, 26 Dec 2026 11:49:20 +0000
Subject: [PATCH v5 3/4] mfd: sec: Add support for Samsung S2MPB02
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261226-regulator-s2mpb02-v5-3-85b0775f4213@gmail.com>
References: <20261226-regulator-s2mpb02-v5-0-85b0775f4213@gmail.com>
In-Reply-To: <20261226-regulator-s2mpb02-v5-0-85b0775f4213@gmail.com>
To: broonie@kernel.org, krzk+dt@kernel.org, lgirdwood@gmail.com, 
 conor+dt@kernel.org, robh@kernel.org, andre.draszik@linaro.org, 
 lee@kernel.org
Cc: dsankouski@gmail.com, linux-kernel@vger.kernel.org, 
 linux-leds@vger.kernel.org, mfd@lists.linux.dev, 
 linux-samsung-soc@vger.kernel.org, devicetree@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798285757; l=10255;
 i=jiangtianyou189@gmail.com; s=default; h=from:subject:message-id;
 bh=NauufEgInhtWGB+ekeb5dphjU2f1d4ziIHrHNyHWuEg=;
 b=h9ALlTaAwtLvKyYnUQ09spp553omx0ENcYulQKOjVPin1ZQQQK85hcuDZeEWA2uJ8vroaKM7/
 7WA+m4GoQ9/DBJT+RlubHaWsAqxT71Aw/bMd5CGkItYATO/AaMpikIF
X-Developer-Key: i=jiangtianyou189@gmail.com; a=ed25519;
 pk=4uLehdKTyYvyZDq7e33C2k5cY7Jo95krjI//yU5NOKo=
X-Endpoint-Received: by B4 Relay for jiangtianyou189@gmail.com/default with auth_id=1914
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The S2MPB02 companion PMIC shares its I2C address between the
regulators and a flash controller. Match it in the Samsung I2C
transport and limit accesses to the common register range through
LDO_DSCH3. As on S2MPS11 the revision register is at offset zero.

Add a regmap_irq_chip for S2MPB02 in sec-irq.c so that, when
interrupts is present in DT, all eight bits of INT1M (0x02) are
masked at probe while future child drivers can consume the domain.
Cover the documented IRLED_END source (bit 5) and group the seven
undocumented bits under an explicit 8-bit _UNUSED mask matching the
S2MPG10/S2MPG11 convention. INT1 (0x01) is clear-on-read in
Samsung's vendor driver, so omit ack_base, set .init_ack_masked = true
to perform an initial status read during probe, mark INT1 precious,
and keep INT1M non-volatile under REGCACHE_FLAT_S so incidental reads
do not clear pending status or trigger zero-initialized cache warnings.
When interrupts is absent in DT, sec_irq_init() still returns NULL.

Define the register offsets, regulator bitfield masks and regulator
IDs shared with the regulator driver in
include/linux/mfd/samsung/s2mpb02.h.

Signed-off-by: Jiang Tianyou <jiangtianyou189@gmail.com>
---
 drivers/mfd/Kconfig                 |  2 +-
 drivers/mfd/sec-common.c            |  8 +++++
 drivers/mfd/sec-i2c.c               | 32 ++++++++++++++++++
 drivers/mfd/sec-irq.c               | 20 ++++++++++++
 include/linux/mfd/samsung/core.h    |  1 +
 include/linux/mfd/samsung/irq.h     | 12 +++++++
 include/linux/mfd/samsung/s2mpb02.h | 65 +++++++++++++++++++++++++++++++++++++
 7 files changed, 139 insertions(+), 1 deletion(-)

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
index 362d582..ff6ef70 100644
--- a/drivers/mfd/sec-common.c
+++ b/drivers/mfd/sec-common.c
@@ -96,6 +96,10 @@ static const struct mfd_cell s2mpa01_devs[] = {
 	MFD_CELL_RES("s2mps14-rtc", s2mps14_rtc_resources),
 };
 
+static const struct mfd_cell s2mpb02_devs[] = {
+	MFD_CELL_NAME("s2mpb02-regulator"),
+};
+
 static const struct mfd_cell s2mpu02_devs[] = {
 	MFD_CELL_NAME("s2mpu02-regulator"),
 };
@@ -299,6 +303,10 @@ int sec_pmic_probe(struct device *dev, int device_type, unsigned int irq,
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
index 4eec8f7..df20abe 100644
--- a/drivers/mfd/sec-i2c.c
+++ b/drivers/mfd/sec-i2c.c
@@ -12,6 +12,7 @@
 #include <linux/i2c.h>
 #include <linux/mfd/samsung/core.h>
 #include <linux/mfd/samsung/s2mpa01.h>
+#include <linux/mfd/samsung/s2mpb02.h>
 #include <linux/mfd/samsung/s2mps11.h>
 #include <linux/mfd/samsung/s2mps13.h>
 #include <linux/mfd/samsung/s2mps14.h>
@@ -42,6 +43,21 @@ static bool s2mpa01_volatile(struct device *dev, unsigned int reg)
 	}
 }
 
+static bool s2mpb02_volatile(struct device *dev, unsigned int reg)
+{
+	switch (reg) {
+	case S2MPB02_REG_INT1M:
+		return false;
+	default:
+		return true;
+	}
+}
+
+static bool s2mpb02_precious(struct device *dev, unsigned int reg)
+{
+	return reg == S2MPB02_REG_INT1;
+}
+
 static bool s2mps11_volatile(struct device *dev, unsigned int reg)
 {
 	switch (reg) {
@@ -93,6 +109,16 @@ static const struct regmap_config s2mpa01_regmap_config = {
 	.cache_type = REGCACHE_FLAT,
 };
 
+static const struct regmap_config s2mpb02_regmap_config = {
+	.reg_bits = 8,
+	.val_bits = 8,
+
+	.max_register = S2MPB02_REG_LDO_DSCH3,
+	.volatile_reg = s2mpb02_volatile,
+	.precious_reg = s2mpb02_precious,
+	.cache_type = REGCACHE_FLAT_S,
+};
+
 static const struct regmap_config s2mps11_regmap_config = {
 	.reg_bits = 8,
 	.val_bits = 8,
@@ -195,6 +221,11 @@ static const struct sec_pmic_i2c_platform_data s2mpa01_data = {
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
@@ -238,6 +269,7 @@ static const struct sec_pmic_i2c_platform_data s5m8767_data = {
 static const struct of_device_id sec_pmic_i2c_of_match[] = {
 	{ .compatible = "samsung,s2dos05", .data = &s2dos05_data, },
 	{ .compatible = "samsung,s2mpa01-pmic", .data = &s2mpa01_data, },
+	{ .compatible = "samsung,s2mpb02", .data = &s2mpb02_data, },
 	{ .compatible = "samsung,s2mps11-pmic", .data = &s2mps11_data, },
 	{ .compatible = "samsung,s2mps13-pmic", .data = &s2mps13_data, },
 	{ .compatible = "samsung,s2mps14-pmic", .data = &s2mps14_data, },
diff --git a/drivers/mfd/sec-irq.c b/drivers/mfd/sec-irq.c
index 4286280..9aa9115 100644
--- a/drivers/mfd/sec-irq.c
+++ b/drivers/mfd/sec-irq.c
@@ -10,6 +10,7 @@
 #include <linux/irq.h>
 #include <linux/mfd/samsung/core.h>
 #include <linux/mfd/samsung/irq.h>
+#include <linux/mfd/samsung/s2mpb02.h>
 #include <linux/mfd/samsung/s2mpg10.h>
 #include <linux/mfd/samsung/s2mpg11.h>
 #include <linux/mfd/samsung/s2mps11.h>
@@ -21,6 +22,12 @@
 #include <linux/regmap.h>
 #include "sec-core.h"
 
+static const struct regmap_irq s2mpb02_irqs[] = {
+	REGMAP_IRQ_REG(S2MPB02_IRQ_IRLED_END, 0, S2MPB02_IRQ_IRLED_END_MASK),
+	/* No documentation or other reference for remaining bits */
+	REGMAP_IRQ_REG(S2MPB02_IRQ_UNUSED, 0, S2MPB02_IRQ_UNUSED_MASK),
+};
+
 static const struct regmap_irq s2mpg10_irqs[] = {
 	REGMAP_IRQ_REG(S2MPG10_COMMON_IRQ_PMIC, 0, S2MPG10_COMMON_INT_SRC_PMIC),
 	/* No documentation or other reference for remaining bits */
@@ -305,6 +312,16 @@ static const struct regmap_irq s5m8767_irqs[] = {
 	REGMAP_IRQ_REG(S5M8767_IRQ_WTSR, 2, S5M8767_IRQ_WTSR_MASK),
 };
 
+static const struct regmap_irq_chip s2mpb02_irq_chip = {
+	.name = "s2mpb02",
+	.status_base = S2MPB02_REG_INT1,
+	.mask_base = S2MPB02_REG_INT1M,
+	.num_regs = 1,
+	.irqs = s2mpb02_irqs,
+	.num_irqs = ARRAY_SIZE(s2mpb02_irqs),
+	.init_ack_masked = true,
+};
+
 /* All S2MPG1x interrupt sources are read-only and don't require clearing */
 static const struct regmap_irq_chip s2mpg10_irq_chip = {
 	.name = "s2mpg10",
@@ -491,6 +508,9 @@ struct regmap_irq_chip_data *sec_irq_init(struct sec_pmic_dev *sec_pmic)
 	case S2MPA01:
 		sec_irq_chip = &s2mps14_irq_chip;
 		break;
+	case S2MPB02:
+		sec_irq_chip = &s2mpb02_irq_chip;
+		break;
 	case S2MPG10:
 	case S2MPG11:
 		return sec_irq_init_s2mpg1x(sec_pmic);
diff --git a/include/linux/mfd/samsung/core.h b/include/linux/mfd/samsung/core.h
index 0308032..9eff3c0 100644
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
diff --git a/include/linux/mfd/samsung/irq.h b/include/linux/mfd/samsung/irq.h
index 19d0f0e..c499960 100644
--- a/include/linux/mfd/samsung/irq.h
+++ b/include/linux/mfd/samsung/irq.h
@@ -7,6 +7,8 @@
 #ifndef __LINUX_MFD_SEC_IRQ_H
 #define __LINUX_MFD_SEC_IRQ_H
 
+#include <linux/bits.h>
+
 enum s2mpa01_irq {
 	S2MPA01_IRQ_PWRONF,
 	S2MPA01_IRQ_PWRONR,
@@ -57,6 +59,16 @@ enum s2mpa01_irq {
 #define S2MPA01_IRQ_B24_TSD_MASK	(1 << 4)
 #define S2MPA01_IRQ_B35_TSD_MASK	(1 << 5)
 
+enum s2mpb02_irq {
+	S2MPB02_IRQ_IRLED_END,
+	S2MPB02_IRQ_UNUSED,
+
+	S2MPB02_IRQ_NR,
+};
+
+#define S2MPB02_IRQ_IRLED_END_MASK	BIT(5)
+#define S2MPB02_IRQ_UNUSED_MASK		(GENMASK(7, 6) | GENMASK(4, 0))
+
 enum s2mpg10_common_irq {
 	/* Top-level (common) block */
 	S2MPG10_COMMON_IRQ_PMIC,
diff --git a/include/linux/mfd/samsung/s2mpb02.h b/include/linux/mfd/samsung/s2mpb02.h
new file mode 100644
index 0000000..5c2f0f6
--- /dev/null
+++ b/include/linux/mfd/samsung/s2mpb02.h
@@ -0,0 +1,65 @@
+/* SPDX-License-Identifier: GPL-2.0-only */
+#ifndef __LINUX_MFD_SAMSUNG_S2MPB02_H
+#define __LINUX_MFD_SAMSUNG_S2MPB02_H
+
+#include <linux/bits.h>
+
+#define S2MPB02_REG_ID			0x00
+#define S2MPB02_REG_INT1		0x01
+#define S2MPB02_REG_INT1M		0x02
+#define S2MPB02_REG_B1CTRL1		0x0b
+#define S2MPB02_REG_B1CTRL2		0x0c
+#define S2MPB02_REG_B2CTRL1		0x0d
+#define S2MPB02_REG_B2CTRL2		0x0e
+#define S2MPB02_REG_BB1CTRL1		0x0f
+#define S2MPB02_REG_BB1CTRL2		0x10
+#define S2MPB02_REG_LDO1		0x1e
+#define S2MPB02_REG_LDO2		0x1f
+#define S2MPB02_REG_LDO3		0x20
+#define S2MPB02_REG_LDO4		0x21
+#define S2MPB02_REG_LDO5		0x22
+#define S2MPB02_REG_LDO6		0x23
+#define S2MPB02_REG_LDO7		0x24
+#define S2MPB02_REG_LDO8		0x25
+#define S2MPB02_REG_LDO9		0x26
+#define S2MPB02_REG_LDO10		0x27
+#define S2MPB02_REG_LDO11		0x28
+#define S2MPB02_REG_LDO12		0x29
+#define S2MPB02_REG_LDO13		0x2a
+#define S2MPB02_REG_LDO14		0x2b
+#define S2MPB02_REG_LDO15		0x2c
+#define S2MPB02_REG_LDO16		0x2d
+#define S2MPB02_REG_LDO17		0x2e
+#define S2MPB02_REG_LDO18		0x2f
+#define S2MPB02_REG_LDO_DSCH3		0x32
+
+#define S2MPB02_BUCK_ENABLE_MASK	GENMASK(7, 6)
+#define S2MPB02_BUCK_VSEL_MASK		GENMASK(7, 0)
+#define S2MPB02_LDO_VSEL_MASK		GENMASK(6, 0)
+#define S2MPB02_LDO_ENABLE_MASK		BIT(7)
+
+enum s2mpb02_regulators {
+	S2MPB02_BUCK1,
+	S2MPB02_BUCK2,
+	S2MPB02_BB1,
+	S2MPB02_LDO1,
+	S2MPB02_LDO2,
+	S2MPB02_LDO3,
+	S2MPB02_LDO4,
+	S2MPB02_LDO5,
+	S2MPB02_LDO6,
+	S2MPB02_LDO7,
+	S2MPB02_LDO8,
+	S2MPB02_LDO9,
+	S2MPB02_LDO10,
+	S2MPB02_LDO11,
+	S2MPB02_LDO12,
+	S2MPB02_LDO13,
+	S2MPB02_LDO14,
+	S2MPB02_LDO15,
+	S2MPB02_LDO16,
+	S2MPB02_LDO17,
+	S2MPB02_LDO18,
+};
+
+#endif /* __LINUX_MFD_SAMSUNG_S2MPB02_H */

-- 
2.98.0

