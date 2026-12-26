From: Jiang Tianyou <jiangtianyou189@gmail.com>
Date: Sat, 26 Dec 2026 11:49:33 +0000
Subject: [PATCH v4 5/5] power: supply: max77843: Report wired charger state
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261226-power-supply-max77843-charger-v4-5-3ed918e7fe64@gmail.com>
References: <20261226-power-supply-max77843-charger-v4-0-3ed918e7fe64@gmail.com>
In-Reply-To: <20261226-power-supply-max77843-charger-v4-0-3ed918e7fe64@gmail.com>
To: lee@kernel.org, sre@kernel.org, krzk@kernel.org, cw00.choi@samsung.com
Cc: linux-samsung-soc@vger.kernel.org, linux-kernel@vger.kernel.org, 
 linux-pm@vger.kernel.org, mfd@lists.linux.dev
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798285768; l=16228;
 i=jiangtianyou189@gmail.com; s=default; h=from:subject:message-id;
 bh=diOXgKHIWHEfWiSOSmj2j45Yc6ijPf4RnGXDYcADeMo=;
 b=9IDZgbNGm6yVLD+hEtuncxR0oimMxQODMsp6Ijnmh2RB6l+2bmBn2lxEZkUtajyzoIkKewsm6
 /XQ82y/4MABAmt1f3A1IhQSgah6+XJiH+EsUfiJA7G0mA/gatyWv39x
X-Developer-Key: i=jiangtianyou189@gmail.com; a=ed25519;
 pk=4uLehdKTyYvyZDq7e33C2k5cY7Jo95krjI//yU5NOKo=
X-Endpoint-Received: by B4 Relay for jiangtianyou189@gmail.com/default with auth_id=1914
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Bind to the MFD platform device and use the parent's firmware node
and charger regmap. No separate charger node or interrupt is needed.

Report wired CHGIN status, battery presence and health, programmed
fast-charge current and input current limit. Match the MAX77693
driver's status and charge-type mapping for top-off and
high-temperature foldback (both remain charging). Exclude VBUS driven
by the MUIC in OTG mode from wired input detection.

Poll on a freezable workqueue without acknowledging interrupts or
writing shared registers, and reschedule immediately on resume so
changes during suspend are reported promptly. Include role and
programmed current changes even when the status registers remain
unchanged. Discard partial samples and ignore unrelated bits. Route
future changes to the Maxim PMIC maintainers as well as the power
supply maintainers. Allow COMPILE_TEST builds since MFD_MAX77843
depends on I2C=y.

Signed-off-by: Jiang Tianyou <jiangtianyou189@gmail.com>
---
 MAINTAINERS                             |   1 +
 drivers/power/supply/Kconfig            |  11 +
 drivers/power/supply/Makefile           |   1 +
 drivers/power/supply/max77843-charger.c | 462 ++++++++++++++++++++++++++++++++
 4 files changed, 475 insertions(+)

diff --git a/MAINTAINERS b/MAINTAINERS
index 38fdab4..1f042ea 100644
--- a/MAINTAINERS
+++ b/MAINTAINERS
@@ -16599,6 +16599,7 @@ F:	drivers/*/max77705*.c
 F:	drivers/clk/clk-max77686.c
 F:	drivers/extcon/extcon-max14577.c
 F:	drivers/extcon/extcon-max77693.c
+F:	drivers/power/supply/max77843-charger.c
 F:	drivers/rtc/rtc-max77686.c
 F:	include/linux/mfd/max14577*.h
 F:	include/linux/mfd/max77686*.h
diff --git a/drivers/power/supply/Kconfig b/drivers/power/supply/Kconfig
index ee7dc5f..0649c40 100644
--- a/drivers/power/supply/Kconfig
+++ b/drivers/power/supply/Kconfig
@@ -653,6 +653,17 @@ config CHARGER_MAX77759
 
 	  If built as a module, it will be called max77759_charger.
 
+config CHARGER_MAX77843
+	tristate "Maxim MAX77843 battery charger driver"
+	depends on MFD_MAX77843 || COMPILE_TEST
+	help
+	  Say Y or M here to enable support for the battery charger block of
+	  the Maxim MAX77843 companion PMIC. The driver reports wired input
+	  status, battery health, charge state and programmed charge and
+	  input currents. It never writes settings.
+
+	  If built as a module, it will be called max77843-charger.
+
 config CHARGER_MAX77976
 	tristate "Maxim MAX77976 battery charger driver"
 	depends on I2C
diff --git a/drivers/power/supply/Makefile b/drivers/power/supply/Makefile
index f3c0d10..991bc9b 100644
--- a/drivers/power/supply/Makefile
+++ b/drivers/power/supply/Makefile
@@ -87,6 +87,7 @@ obj-$(CONFIG_CHARGER_DETECTOR_MAX14656)	+= max14656_charger_detector.o
 obj-$(CONFIG_CHARGER_MAX77650)	+= max77650-charger.o
 obj-$(CONFIG_CHARGER_MAX77693)	+= max77693_charger.o
 obj-$(CONFIG_CHARGER_MAX77705)	+= max77705_charger.o
+obj-$(CONFIG_CHARGER_MAX77843)	+= max77843-charger.o
 obj-$(CONFIG_CHARGER_MAX77976)	+= max77976_charger.o
 obj-$(CONFIG_CHARGER_MAX8971)	+= max8971_charger.o
 obj-$(CONFIG_CHARGER_MAX8997)	+= max8997_charger.o
diff --git a/drivers/power/supply/max77843-charger.c b/drivers/power/supply/max77843-charger.c
new file mode 100644
index 0000000..c238849
--- /dev/null
+++ b/drivers/power/supply/max77843-charger.c
@@ -0,0 +1,462 @@
+// SPDX-License-Identifier: GPL-2.0-or-later
+/*
+ * Battery charger driver for the Maxim MAX77843 companion PMIC
+ *
+ * Copyright (C) 2026 Jiang Tianyou <jiangtianyou189@gmail.com>
+ */
+
+#include <linux/array_size.h>
+#include <linux/bitfield.h>
+#include <linux/bits.h>
+#include <linux/container_of.h>
+#include <linux/dev_printk.h>
+#include <linux/device.h>
+#include <linux/device/devres.h>
+#include <linux/devm-helpers.h>
+#include <linux/err.h>
+#include <linux/jiffies.h>
+#include <linux/mfd/max77693-common.h>
+#include <linux/mfd/max77843-private.h>
+#include <linux/minmax.h>
+#include <linux/module.h>
+#include <linux/platform_device.h>
+#include <linux/pm.h>
+#include <linux/power_supply.h>
+#include <linux/property.h>
+#include <linux/regmap.h>
+#include <linux/string.h>
+#include <linux/workqueue.h>
+
+#define MAX77843_CHARGER_NAME			"max77843-charger"
+
+/* CHG_DTLS_00 (0xB3) */
+#define MAX77843_CHG_CHGIN_DTLS_MASK		GENMASK(6, 5)
+#define MAX77843_CHG_CHGIN_DTLS_UVLO		0x00
+#define MAX77843_CHG_CHGIN_DTLS_WEAK		0x01
+#define MAX77843_CHG_CHGIN_DTLS_OVP		0x02
+#define MAX77843_CHG_CHGIN_DTLS_VALID		0x03
+
+/* CHG_DTLS_01 (0xB4) */
+#define MAX77843_CHG_OVER_TEMP_MODE		0x0a
+#define MAX77843_CHG_WDT_EXPIRED_MODE		0x0b
+#define MAX77843_CHG_BAT_STATE_MASK		GENMASK(6, 4)
+
+/* CHG_CNFG_09 (0xC0) */
+#define MAX77843_CHG_CHGIN_ILIM_MASK		GENMASK(6, 0)
+#define MAX77843_CHG_CHGIN_ILIM_MAX_CODE	0x78
+
+static const char max77843_charger_model[] = "MAX77843";
+static const char max77843_charger_manufacturer[] = "Maxim Integrated";
+
+struct max77843_chg_state {
+	u8 status[3];
+	u8 otg;
+	u8 fast_current;
+	u8 input_limit;
+};
+
+struct max77843_charger {
+	struct delayed_work poll;
+	struct max77843_chg_state state;
+	struct regmap *regmap;
+	struct power_supply *psy;
+};
+
+static int max77843_chg_get_otg(struct max77843_charger *chg, u8 *otg)
+{
+	unsigned int mode;
+	unsigned int mask = MAX77843_CHG_OTG_MASK | MAX77843_CHG_BOOST_MASK;
+	int ret;
+
+	ret = regmap_read(chg->regmap, MAX77843_CHG_REG_CHG_CNFG_00, &mode);
+	if (ret)
+		return ret;
+
+	*otg = (mode & mask) == mask;
+	return 0;
+}
+
+static int max77843_chg_get_online(struct max77843_charger *chg, int *val)
+{
+	unsigned int reg;
+	u8 otg;
+	int ret;
+
+	/* In host mode the PMIC itself supplies VBUS. */
+	ret = max77843_chg_get_otg(chg, &otg);
+	if (ret)
+		return ret;
+	if (otg) {
+		*val = 0;
+		return 0;
+	}
+
+	ret = regmap_read(chg->regmap, MAX77843_CHG_REG_CHG_DTLS_00, &reg);
+	if (ret)
+		return ret;
+
+	*val = FIELD_GET(MAX77843_CHG_CHGIN_DTLS_MASK, reg) ==
+	       MAX77843_CHG_CHGIN_DTLS_VALID;
+
+	return 0;
+}
+
+static int max77843_chg_get_present(struct max77843_charger *chg, int *val)
+{
+	unsigned int int_ok, dtls;
+	int ret;
+
+	ret = regmap_read(chg->regmap, MAX77843_CHG_REG_CHG_INT_OK, &int_ok);
+	if (ret)
+		return ret;
+
+	ret = regmap_read(chg->regmap, MAX77843_CHG_REG_CHG_DTLS_00, &dtls);
+	if (ret)
+		return ret;
+
+	*val = (int_ok & MAX77843_CHG_BATP_OK) ||
+	       !(dtls & MAX77843_CHG_BAT_DTLS);
+
+	return 0;
+}
+
+static int max77843_chg_get_status(struct max77843_charger *chg, int *val)
+{
+	unsigned int reg;
+	int ret, online;
+
+	ret = regmap_read(chg->regmap, MAX77843_CHG_REG_CHG_DTLS_01, &reg);
+	if (ret)
+		return ret;
+
+	switch (reg & MAX77843_CHG_DTLS_MASK) {
+	case MAX77843_CHG_PQ_MODE:
+	case MAX77843_CHG_CC_MODE:
+	case MAX77843_CHG_CV_MODE:
+	case MAX77843_CHG_TO_MODE:
+	/* Top-off and high-temperature foldback still charge. */
+	case MAX77843_CHG_HT_MODE:
+		*val = POWER_SUPPLY_STATUS_CHARGING;
+		break;
+	case MAX77843_CHG_DO_MODE:
+		*val = POWER_SUPPLY_STATUS_FULL;
+		break;
+	case MAX77843_CHG_TF_MODE:
+	case MAX77843_CHG_TS_MODE:
+		*val = POWER_SUPPLY_STATUS_NOT_CHARGING;
+		break;
+	case MAX77843_CHG_OFF_MODE:
+	case MAX77843_CHG_OVER_TEMP_MODE:
+	case MAX77843_CHG_WDT_EXPIRED_MODE:
+		*val = POWER_SUPPLY_STATUS_DISCHARGING;
+		break;
+	default:
+		*val = POWER_SUPPLY_STATUS_UNKNOWN;
+		break;
+	}
+
+	if (*val == POWER_SUPPLY_STATUS_NOT_CHARGING) {
+		ret = max77843_chg_get_online(chg, &online);
+		if (ret)
+			return ret;
+		if (!online)
+			*val = POWER_SUPPLY_STATUS_DISCHARGING;
+	}
+
+	return 0;
+}
+
+static int max77843_chg_get_charge_type(struct max77843_charger *chg, int *val)
+{
+	unsigned int reg;
+	int ret;
+
+	ret = regmap_read(chg->regmap, MAX77843_CHG_REG_CHG_DTLS_01, &reg);
+	if (ret)
+		return ret;
+
+	switch (reg & MAX77843_CHG_DTLS_MASK) {
+	case MAX77843_CHG_PQ_MODE:
+	case MAX77843_CHG_TO_MODE:
+		*val = POWER_SUPPLY_CHARGE_TYPE_TRICKLE;
+		break;
+	case MAX77843_CHG_CC_MODE:
+	case MAX77843_CHG_CV_MODE:
+	case MAX77843_CHG_HT_MODE:
+		*val = POWER_SUPPLY_CHARGE_TYPE_FAST;
+		break;
+	case MAX77843_CHG_DO_MODE:
+	case MAX77843_CHG_TF_MODE:
+	case MAX77843_CHG_TS_MODE:
+	case MAX77843_CHG_OFF_MODE:
+	case MAX77843_CHG_OVER_TEMP_MODE:
+	case MAX77843_CHG_WDT_EXPIRED_MODE:
+		*val = POWER_SUPPLY_CHARGE_TYPE_NONE;
+		break;
+	default:
+		*val = POWER_SUPPLY_CHARGE_TYPE_UNKNOWN;
+		break;
+	}
+
+	return 0;
+}
+
+static int max77843_chg_get_health(struct max77843_charger *chg, int *val)
+{
+	unsigned int dtls00, dtls01;
+	int ret;
+
+	ret = regmap_read(chg->regmap, MAX77843_CHG_REG_CHG_DTLS_00, &dtls00);
+	if (ret)
+		return ret;
+
+	if (FIELD_GET(MAX77843_CHG_CHGIN_DTLS_MASK, dtls00) ==
+	    MAX77843_CHG_CHGIN_DTLS_OVP) {
+		*val = POWER_SUPPLY_HEALTH_OVERVOLTAGE;
+		return 0;
+	}
+
+	ret = regmap_read(chg->regmap, MAX77843_CHG_REG_CHG_DTLS_01, &dtls01);
+	if (ret)
+		return ret;
+
+	switch (dtls01 & MAX77843_CHG_BAT_STATE_MASK) {
+	case MAX77843_CHG_NO_BAT:
+		*val = POWER_SUPPLY_HEALTH_NO_BATTERY;
+		break;
+	case MAX77843_CHG_LOW_VOLT_BAT:
+	case MAX77843_CHG_OK_BAT:
+	case MAX77843_CHG_OK_LOW_VOLT_BAT:
+		*val = POWER_SUPPLY_HEALTH_GOOD;
+		break;
+	case MAX77843_CHG_LONG_BAT_TIME:
+		*val = POWER_SUPPLY_HEALTH_SAFETY_TIMER_EXPIRE;
+		break;
+	case MAX77843_CHG_OVER_VOLT_BAT:
+		*val = POWER_SUPPLY_HEALTH_OVERVOLTAGE;
+		break;
+	case MAX77843_CHG_OVER_CURRENT_BAT:
+		*val = POWER_SUPPLY_HEALTH_OVERCURRENT;
+		break;
+	default:
+		*val = POWER_SUPPLY_HEALTH_UNKNOWN;
+		break;
+	}
+
+	return 0;
+}
+
+static int max77843_chg_get_fast_chg_current(struct max77843_charger *chg,
+					     int *val)
+{
+	unsigned int reg, code;
+	int ret;
+
+	ret = regmap_read(chg->regmap, MAX77843_CHG_REG_CHG_CNFG_02, &reg);
+	if (ret)
+		return ret;
+
+	code = reg & MAX77843_CHG_FAST_CHG_CURRENT_MASK;
+	if (code <= 2)
+		*val = MAX77843_CHG_FAST_CHG_CURRENT_MIN;
+	else
+		*val = code * MAX77843_CHG_FAST_CHG_CURRENT_STEP;
+
+	return 0;
+}
+
+static int max77843_chg_get_input_current_limit(struct max77843_charger *chg,
+						int *val)
+{
+	unsigned int reg, code;
+	int ret;
+
+	ret = regmap_read(chg->regmap, MAX77843_CHG_REG_CHG_CNFG_09, &reg);
+	if (ret)
+		return ret;
+
+	code = FIELD_GET(MAX77843_CHG_CHGIN_ILIM_MASK, reg);
+	if (code <= 3) {
+		*val = MAX77843_CHG_INPUT_CURRENT_LIMIT_MIN;
+	} else if (code >= MAX77843_CHG_CHGIN_ILIM_MAX_CODE) {
+		*val = MAX77843_CHG_INPUT_CURRENT_LIMIT_MAX;
+	} else {
+		unsigned int quotient = code / 3;
+		unsigned int remainder = code % 3;
+
+		*val = quotient * 100000;
+		if (remainder == 1)
+			*val += 33000;
+		else if (remainder == 2)
+			*val += 67000;
+	}
+
+	return 0;
+}
+
+static int max77843_chg_get_property(struct power_supply *psy,
+				     enum power_supply_property psp,
+				     union power_supply_propval *val)
+{
+	struct max77843_charger *chg = power_supply_get_drvdata(psy);
+
+	switch (psp) {
+	case POWER_SUPPLY_PROP_STATUS:
+		return max77843_chg_get_status(chg, &val->intval);
+	case POWER_SUPPLY_PROP_ONLINE:
+		return max77843_chg_get_online(chg, &val->intval);
+	case POWER_SUPPLY_PROP_PRESENT:
+		return max77843_chg_get_present(chg, &val->intval);
+	case POWER_SUPPLY_PROP_CHARGE_TYPE:
+		return max77843_chg_get_charge_type(chg, &val->intval);
+	case POWER_SUPPLY_PROP_HEALTH:
+		return max77843_chg_get_health(chg, &val->intval);
+	case POWER_SUPPLY_PROP_CONSTANT_CHARGE_CURRENT:
+		return max77843_chg_get_fast_chg_current(chg, &val->intval);
+	case POWER_SUPPLY_PROP_INPUT_CURRENT_LIMIT:
+		return max77843_chg_get_input_current_limit(chg, &val->intval);
+	case POWER_SUPPLY_PROP_MODEL_NAME:
+		val->strval = max77843_charger_model;
+		return 0;
+	case POWER_SUPPLY_PROP_MANUFACTURER:
+		val->strval = max77843_charger_manufacturer;
+		return 0;
+	default:
+		return -EINVAL;
+	}
+}
+
+static enum power_supply_property max77843_chg_props[] = {
+	POWER_SUPPLY_PROP_STATUS,
+	POWER_SUPPLY_PROP_ONLINE,
+	POWER_SUPPLY_PROP_PRESENT,
+	POWER_SUPPLY_PROP_CHARGE_TYPE,
+	POWER_SUPPLY_PROP_HEALTH,
+	POWER_SUPPLY_PROP_CONSTANT_CHARGE_CURRENT,
+	POWER_SUPPLY_PROP_INPUT_CURRENT_LIMIT,
+	POWER_SUPPLY_PROP_MODEL_NAME,
+	POWER_SUPPLY_PROP_MANUFACTURER,
+};
+
+static const struct power_supply_desc max77843_chg_desc = {
+	.name = MAX77843_CHARGER_NAME,
+	.type = POWER_SUPPLY_TYPE_USB,
+	.properties = max77843_chg_props,
+	.num_properties = ARRAY_SIZE(max77843_chg_props),
+	.get_property = max77843_chg_get_property,
+};
+
+static int max77843_chg_read_state(struct max77843_charger *chg,
+				   struct max77843_chg_state *state)
+{
+	unsigned int reg;
+	int ret;
+
+	ret = regmap_bulk_read(chg->regmap, MAX77843_CHG_REG_CHG_INT_OK,
+			       state->status, sizeof(state->status));
+	if (ret)
+		return ret;
+
+	/* Keep only fields used by the power supply properties. */
+	state->status[0] &= MAX77843_CHG_BATP_OK;
+	state->status[1] &= MAX77843_CHG_BAT_DTLS | MAX77843_CHG_CHGIN_DTLS_MASK;
+	state->status[2] &= MAX77843_CHG_DTLS_MASK | MAX77843_CHG_BAT_STATE_MASK;
+
+	ret = max77843_chg_get_otg(chg, &state->otg);
+	if (ret)
+		return ret;
+
+	ret = regmap_read(chg->regmap, MAX77843_CHG_REG_CHG_CNFG_02, &reg);
+	if (ret)
+		return ret;
+	state->fast_current = max_t(u8, reg & MAX77843_CHG_FAST_CHG_CURRENT_MASK, 2);
+
+	ret = regmap_read(chg->regmap, MAX77843_CHG_REG_CHG_CNFG_09, &reg);
+	if (ret)
+		return ret;
+	state->input_limit = clamp_t(u8, FIELD_GET(MAX77843_CHG_CHGIN_ILIM_MASK, reg),
+				     3, MAX77843_CHG_CHGIN_ILIM_MAX_CODE);
+
+	return 0;
+}
+
+static void max77843_chg_poll(struct work_struct *work)
+{
+	struct max77843_charger *chg = container_of(to_delayed_work(work),
+						    struct max77843_charger, poll);
+	struct max77843_chg_state state = {};
+	int ret;
+
+	ret = max77843_chg_read_state(chg, &state);
+	if (!ret && memcmp(&state, &chg->state, sizeof(state))) {
+		chg->state = state;
+		power_supply_changed(chg->psy);
+	}
+
+	queue_delayed_work(system_freezable_wq, &chg->poll, 5 * HZ);
+}
+
+static int max77843_chg_probe(struct platform_device *pdev)
+{
+	struct max77693_dev *max77843 = dev_get_drvdata(pdev->dev.parent);
+	struct power_supply_config psy_cfg = {};
+	struct device *dev = &pdev->dev;
+	struct max77843_charger *chg;
+	int ret;
+
+	if (!max77843 || !max77843->regmap_chg)
+		return -ENODEV;
+
+	chg = devm_kzalloc_obj(dev, *chg);
+	if (!chg)
+		return -ENOMEM;
+
+	chg->regmap = max77843->regmap_chg;
+	platform_set_drvdata(pdev, chg);
+
+	ret = max77843_chg_read_state(chg, &chg->state);
+	if (ret)
+		return dev_err_probe(dev, ret,
+				     "failed to read charger status register\n");
+
+	psy_cfg.fwnode = dev_fwnode(dev->parent);
+	psy_cfg.drv_data = chg;
+
+	chg->psy = devm_power_supply_register(dev, &max77843_chg_desc,
+					      &psy_cfg);
+	if (IS_ERR(chg->psy))
+		return dev_err_probe(dev, PTR_ERR(chg->psy),
+				     "failed to register power supply\n");
+
+	ret = devm_delayed_work_autocancel(dev, &chg->poll, max77843_chg_poll);
+	if (ret)
+		return ret;
+
+	queue_delayed_work(system_freezable_wq, &chg->poll, 5 * HZ);
+	return 0;
+}
+
+static int max77843_chg_resume(struct device *dev)
+{
+	struct max77843_charger *chg = dev_get_drvdata(dev);
+
+	mod_delayed_work(system_freezable_wq, &chg->poll, 0);
+	return 0;
+}
+
+static DEFINE_SIMPLE_DEV_PM_OPS(max77843_chg_pm_ops, NULL,
+				max77843_chg_resume);
+
+static struct platform_driver max77843_chg_driver = {
+	.driver = {
+		.name = MAX77843_CHARGER_NAME,
+		.pm = pm_sleep_ptr(&max77843_chg_pm_ops),
+	},
+	.probe = max77843_chg_probe,
+};
+module_platform_driver(max77843_chg_driver);
+
+MODULE_ALIAS("platform:" MAX77843_CHARGER_NAME);
+MODULE_AUTHOR("Jiang Tianyou <jiangtianyou189@gmail.com>");
+MODULE_DESCRIPTION("Maxim MAX77843 battery charger driver");
+MODULE_LICENSE("GPL");

-- 
2.98.0

