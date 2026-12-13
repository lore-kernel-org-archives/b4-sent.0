From: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
Date: Sun, 13 Dec 2026 22:20:58 +0530
Subject: [PATCH v2 07/12] power: supply: Add MediaTek MT6375 charger
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-aries-mt6375-v2-7-622da5156ad6@yahoo.com>
References: <20261213-aries-mt6375-v2-0-622da5156ad6@yahoo.com>
In-Reply-To: <20261213-aries-mt6375-v2-0-622da5156ad6@yahoo.com>
To: Sebastian Reichel <sre@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 Chunfeng Yun <chunfeng.yun@mediatek.com>, 
 Greg Kroah-Hartman <gregkh@linuxfoundation.org>, Lee Jones <lee@kernel.org>, 
 Jonathan Cameron <jic23@kernel.org>, David Lechner <dlechner@baylibre.com>, 
 =?utf-8?q?Nuno_S=C3=A1?= <nuno.sa@analog.com>, 
 Andy Shevchenko <andy@kernel.org>, 
 Badhri Jagan Sridharan <badhri@google.com>, 
 Heikki Krogerus <heikki.krogerus@linux.intel.com>, 
 Liam Girdwood <lgirdwood@gmail.com>, Mark Brown <broonie@kernel.org>
Cc: linux-pm@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-mediatek@lists.infradead.org, linux-usb@vger.kernel.org, 
 mfd@lists.linux.dev, linux-iio@vger.kernel.org, phone-devel@vger.kernel.org, 
 Venkat Yadlapati <venkat.yadlapati@yahoo.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797180652; l=17756;
 i=venkat.yadlapati@yahoo.com; s=20261023; h=from:subject:message-id;
 bh=RWuPSYh1cWXPLycxAWSj8nGFeJ8SkTiSWASDDuJ44Jg=;
 b=RG1NzOib7M3940z9jFAcunixKFjnfV0GHbsC86SPuBvi312RIsSNu12TY4P2tAw5/rg39v6Hi
 W6TtDzYbhaBBaAs8vSPcsv8WWozf0/0ly6E75FjhZKkc/CuQwm6dsZw
X-Developer-Key: i=venkat.yadlapati@yahoo.com; a=ed25519;
 pk=e8KStCtEMvUP1Se/riB/KVnDAQFEVR2Dw2PcuA8/eME=
X-Endpoint-Received: by B4 Relay for venkat.yadlapati@yahoo.com/20261023 with auth_id=1303
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add a driver for the switching battery charger of the MediaTek MT6375
SubPMIC.

It reports whether the charger input is powered, sets the charge voltage
and current from the monitored battery, and the input current limit from
the USB Type-C power supply of the TCPM port, so that it follows what
the source or the BC1.2 detection allows. It also provides the USB OTG
VBUS boost as a regulator.

Signed-off-by: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
---
 MAINTAINERS                           |   1 +
 drivers/power/supply/Kconfig          |   9 +
 drivers/power/supply/Makefile         |   1 +
 drivers/power/supply/mt6375-charger.c | 503 ++++++++++++++++++++++++++++++++++
 4 files changed, 514 insertions(+)

diff --git a/MAINTAINERS b/MAINTAINERS
index c22e6cb934cf..023c005daba2 100644
--- a/MAINTAINERS
+++ b/MAINTAINERS
@@ -17369,6 +17369,7 @@ F:	Documentation/devicetree/bindings/power/supply/mediatek,mt6375-*.yaml
 F:	Documentation/devicetree/bindings/usb/mediatek,mt6375-tcpc.yaml
 F:	drivers/iio/adc/mt6375-adc.c
 F:	drivers/mfd/mt6375.c
+F:	drivers/power/supply/mt6375-charger.*
 F:	include/dt-bindings/iio/adc/mediatek,mt6375-adc.h
 
 MEDIATEK MT6397 PMIC AUXADC DRIVER
diff --git a/drivers/power/supply/Kconfig b/drivers/power/supply/Kconfig
index 4e2e862f8a49..c72f44e6d5b3 100644
--- a/drivers/power/supply/Kconfig
+++ b/drivers/power/supply/Kconfig
@@ -770,6 +770,15 @@ config CHARGER_MT6360
 	  Average Input Current Regulation, Battery Temperature Sensing,
 	  Over-Temperature Protection, DPDM Detection for BC1.2.
 
+config CHARGER_MT6375
+	tristate "MediaTek MT6375 charger"
+	depends on MFD_MT6375 && REGULATOR
+	help
+	  Say Y or M here to support the battery charger of the MediaTek
+	  MT6375 SubPMIC. It reports the charger input, applies the charge
+	  current and voltage limits of the battery and the USB port, and
+	  provides the USB OTG VBUS boost regulator.
+
 config CHARGER_MT6370
 	tristate "MediaTek MT6370 Charger Driver"
 	depends on MFD_MT6370
diff --git a/drivers/power/supply/Makefile b/drivers/power/supply/Makefile
index a28b3ffe5b4c..00859ea40a6e 100644
--- a/drivers/power/supply/Makefile
+++ b/drivers/power/supply/Makefile
@@ -100,6 +100,7 @@ obj-$(CONFIG_CHARGER_MAX8998)	+= max8998_charger.o
 obj-$(CONFIG_CHARGER_MP2629)	+= mp2629_charger.o
 obj-$(CONFIG_CHARGER_MT6360)	+= mt6360_charger.o
 obj-$(CONFIG_CHARGER_MT6370)	+= mt6370-charger.o
+obj-$(CONFIG_CHARGER_MT6375)	+= mt6375-charger.o
 obj-$(CONFIG_CHARGER_QCOM_SMBB)	+= qcom_smbb.o
 obj-$(CONFIG_BATTERY_PM8916_BMS_VM)	+= pm8916_bms_vm.o
 obj-$(CONFIG_CHARGER_PM8916_LBC)	+= pm8916_lbc.o
diff --git a/drivers/power/supply/mt6375-charger.c b/drivers/power/supply/mt6375-charger.c
new file mode 100644
index 000000000000..f2ffae421753
--- /dev/null
+++ b/drivers/power/supply/mt6375-charger.c
@@ -0,0 +1,503 @@
+// SPDX-License-Identifier: GPL-2.0-only
+/*
+ * MediaTek MT6375 battery charger
+ *
+ * Reports the USB input, sets the charge voltage and current from the
+ * monitored battery and the input current limit from what the Type-C port
+ * advertises (through the TCPM power supply), and provides the OTG VBUS boost
+ * regulator. The charger watchdog is
+ * left disabled, as the bootloader leaves it.
+ */
+
+#include <linux/bits.h>
+#include <linux/interrupt.h>
+#include <linux/module.h>
+#include <linux/mutex.h>
+#include <linux/platform_device.h>
+#include <linux/power_supply.h>
+#include <linux/property.h>
+#include <linux/regmap.h>
+#include <linux/string.h>
+#include <linux/regulator/driver.h>
+
+#define MT6375_REG_TM_PAS_CODE1	0x107
+#define MT6375_REG_CHG_TOP1	0x120
+#define MT6375_OTG_EN_MASK	BIT(2)
+#define MT6375_REG_CHG_TOP2	0x121
+#define MT6375_REG_CHG_AICR	0x122
+#define MT6375_AICR_MASK	GENMASK(6, 0)
+#define MT6375_AICR_DEFAULT_UA	500000
+#define MT6375_ICHG_MIN_UA	300000
+#define MT6375_ICHG_MAX_UA	3150000
+#define MT6375_CV_MIN_UV	3900000
+#define MT6375_CV_MAX_UV	4710000
+#define MT6375_REG_CHG_VCHG	0x125
+#define MT6375_CV_MASK		GENMASK(6, 0)
+#define MT6375_REG_CHG_ICHG	0x126
+#define MT6375_ICHG_MASK	GENMASK(5, 0)
+#define MT6375_REG_CHG_VSYS	0x129
+#define MT6375_REG_OTG_V	0x131
+#define MT6375_REG_OTG_C	0x132
+#define MT6375_REG_CHG_DUMY0	0x135
+#define MT6375_REG_CHG_HD_BUCK5	0x140
+#define MT6375_REG_CHG_STAT0	0x1e0
+#define MT6375_PWR_RDY_MASK	BIT(0)
+
+struct mt6375_chg {
+	struct device *dev;
+	struct regmap *regmap;
+	struct mutex lock;	/* input current limit and boost mode */
+	struct power_supply *psy;
+	int aicr_max_ua;
+	int ichg_max_ua;
+	int cv_max_uv;
+	struct notifier_block psy_nb;
+};
+
+/* AICR: 100 mA + 25 mA steps from selector 2; ICHG: 300 mA + 50 mA steps
+ * from selector 6; CV: 3.9 V + 10 mV steps
+ */
+static int mt6375_chg_set_aicr(struct mt6375_chg *chg, int ua)
+{
+	unsigned int sel = clamp(ua, 100000, 3225000) / 25000 - 4 + 2;
+
+	return regmap_update_bits(chg->regmap, MT6375_REG_CHG_AICR,
+				  MT6375_AICR_MASK, sel);
+}
+
+static int mt6375_chg_get_aicr(struct mt6375_chg *chg, int *ua)
+{
+	unsigned int val;
+	int ret;
+
+	ret = regmap_read(chg->regmap, MT6375_REG_CHG_AICR, &val);
+	if (ret)
+		return ret;
+	val &= MT6375_AICR_MASK;
+	*ua = 100000 + (max(val, 2U) - 2) * 25000;
+	return 0;
+}
+
+static int mt6375_chg_set_ichg(struct mt6375_chg *chg, int ua)
+{
+	unsigned int sel = (clamp(ua, MT6375_ICHG_MIN_UA, MT6375_ICHG_MAX_UA) -
+			    MT6375_ICHG_MIN_UA) / 50000 + 6;
+
+	return regmap_update_bits(chg->regmap, MT6375_REG_CHG_ICHG,
+				  MT6375_ICHG_MASK, sel);
+}
+
+static int mt6375_chg_get_ichg(struct mt6375_chg *chg, int *ua)
+{
+	unsigned int val;
+	int ret;
+
+	ret = regmap_read(chg->regmap, MT6375_REG_CHG_ICHG, &val);
+	if (ret)
+		return ret;
+	val &= MT6375_ICHG_MASK;
+	*ua = MT6375_ICHG_MIN_UA + (max(val, 6U) - 6) * 50000;
+	return 0;
+}
+
+static int mt6375_chg_set_cv(struct mt6375_chg *chg, int uv)
+{
+	unsigned int sel = (clamp(uv, MT6375_CV_MIN_UV, MT6375_CV_MAX_UV) -
+			    MT6375_CV_MIN_UV) / 10000;
+
+	return regmap_update_bits(chg->regmap, MT6375_REG_CHG_VCHG,
+				  MT6375_CV_MASK, sel);
+}
+
+static int mt6375_chg_get_cv(struct mt6375_chg *chg, int *uv)
+{
+	unsigned int val;
+	int ret;
+
+	ret = regmap_read(chg->regmap, MT6375_REG_CHG_VCHG, &val);
+	if (ret)
+		return ret;
+	*uv = MT6375_CV_MIN_UV + (val & MT6375_CV_MASK) * 10000;
+	return 0;
+}
+
+/* Buck vs boost tuning of the power stage (hidden registers) */
+static int mt6375_chg_set_boost(struct mt6375_chg *chg, bool boost)
+{
+	static const struct {
+		u16 reg;
+		u8 mask;
+		u8 buck;
+		u8 boost;
+	} params[] = {
+		{ MT6375_REG_CHG_TOP2,     0xc0, 0x40, 0x00 },	/* clock frequency */
+		{ MT6375_REG_CHG_DUMY0,    0x03, 0x00, 0x03 },	/* comp clamp */
+		{ MT6375_REG_CHG_HD_BUCK5, 0xc0, 0x40, 0xc0 },	/* ramp offset */
+		{ MT6375_REG_CHG_VSYS,     0x80, 0x80, 0x00 },	/* bleed discharge */
+	};
+	int i, ret, ret2;
+
+	lockdep_assert_held(&chg->lock);
+
+	ret = regmap_write(chg->regmap, MT6375_REG_TM_PAS_CODE1, 0x69);
+	if (ret)
+		return ret;
+
+	for (i = 0; i < ARRAY_SIZE(params); i++) {
+		ret = regmap_update_bits(chg->regmap, params[i].reg, params[i].mask,
+					 boost ? params[i].boost : params[i].buck);
+		if (ret)
+			break;
+	}
+
+	ret2 = regmap_write(chg->regmap, MT6375_REG_TM_PAS_CODE1, 0);
+	return ret ?: ret2;
+}
+
+static int mt6375_otg_enable(struct regulator_dev *rdev)
+{
+	struct mt6375_chg *chg = rdev_get_drvdata(rdev);
+	int ret;
+
+	guard(mutex)(&chg->lock);
+
+	ret = mt6375_chg_set_boost(chg, true);
+	if (!ret)
+		ret = regulator_enable_regmap(rdev);
+	if (ret)
+		mt6375_chg_set_boost(chg, false);
+
+	return ret;
+}
+
+static int mt6375_otg_disable(struct regulator_dev *rdev)
+{
+	struct mt6375_chg *chg = rdev_get_drvdata(rdev);
+	int ret;
+
+	guard(mutex)(&chg->lock);
+
+	ret = regulator_disable_regmap(rdev);
+	if (ret)
+		return ret;
+
+	ret = mt6375_chg_set_boost(chg, false);
+	if (ret)
+		dev_err(chg->dev, "Failed to restore buck settings: %pe\n", ERR_PTR(ret));
+
+	return 0;
+}
+
+static const struct regulator_ops mt6375_otg_ops = {
+	.enable = mt6375_otg_enable,
+	.disable = mt6375_otg_disable,
+	.is_enabled = regulator_is_enabled_regmap,
+	.list_voltage = regulator_list_voltage_linear,
+	.set_voltage_sel = regulator_set_voltage_sel_regmap,
+	.get_voltage_sel = regulator_get_voltage_sel_regmap,
+	.set_current_limit = regulator_set_current_limit_regmap,
+	.get_current_limit = regulator_get_current_limit_regmap,
+};
+
+static const u32 mt6375_otg_cc_ua[] = {
+	500000, 700000, 1100000, 1300000, 1800000, 2100000, 2400000,
+};
+
+static const struct regulator_desc mt6375_otg_desc = {
+	.name = "mt6375-otg-vbus",
+	.of_match = "usb-otg-vbus-regulator",
+	.regulators_node = NULL,
+	.ops = &mt6375_otg_ops,
+	.owner = THIS_MODULE,
+	.type = REGULATOR_VOLTAGE,
+	.min_uV = 4850000,
+	.uV_step = 25000,
+	.n_voltages = 47,
+	.linear_min_sel = 20,
+	.vsel_reg = MT6375_REG_OTG_V,
+	.vsel_mask = 0x3f,
+	.curr_table = mt6375_otg_cc_ua,
+	.n_current_limits = ARRAY_SIZE(mt6375_otg_cc_ua),
+	.csel_reg = MT6375_REG_OTG_C,
+	.csel_mask = 0x07,
+	.enable_reg = MT6375_REG_CHG_TOP1,
+	.enable_mask = MT6375_OTG_EN_MASK,
+};
+
+static int mt6375_chg_get_property(struct power_supply *psy,
+				   enum power_supply_property psp,
+				   union power_supply_propval *val)
+{
+	struct mt6375_chg *chg = power_supply_get_drvdata(psy);
+	unsigned int stat0;
+	int ret;
+
+	switch (psp) {
+	case POWER_SUPPLY_PROP_ONLINE: {
+		/* Not while the OTG boost is being switched */
+		guard(mutex)(&chg->lock);
+
+		ret = regmap_test_bits(chg->regmap, MT6375_REG_CHG_TOP1,
+				       MT6375_OTG_EN_MASK);
+		if (ret < 0)
+			return ret;
+		if (ret) {
+			val->intval = 0;
+			return 0;
+		}
+
+		ret = regmap_read(chg->regmap, MT6375_REG_CHG_STAT0, &stat0);
+		if (ret)
+			return ret;
+		val->intval = !!(stat0 & MT6375_PWR_RDY_MASK);
+		return 0;
+	}
+	case POWER_SUPPLY_PROP_INPUT_CURRENT_LIMIT:
+		return mt6375_chg_get_aicr(chg, &val->intval);
+	case POWER_SUPPLY_PROP_CONSTANT_CHARGE_CURRENT:
+		return mt6375_chg_get_ichg(chg, &val->intval);
+	case POWER_SUPPLY_PROP_CONSTANT_CHARGE_CURRENT_MAX:
+		val->intval = chg->ichg_max_ua;
+		return 0;
+	case POWER_SUPPLY_PROP_CONSTANT_CHARGE_VOLTAGE:
+		return mt6375_chg_get_cv(chg, &val->intval);
+	case POWER_SUPPLY_PROP_CONSTANT_CHARGE_VOLTAGE_MAX:
+		val->intval = chg->cv_max_uv;
+		return 0;
+	default:
+		return -EINVAL;
+	}
+}
+
+static int mt6375_chg_set_property(struct power_supply *psy,
+				   enum power_supply_property psp,
+				   const union power_supply_propval *val)
+{
+	struct mt6375_chg *chg = power_supply_get_drvdata(psy);
+
+	guard(mutex)(&chg->lock);
+
+	switch (psp) {
+	case POWER_SUPPLY_PROP_INPUT_CURRENT_LIMIT:
+		return mt6375_chg_set_aicr(chg, min(val->intval, chg->aicr_max_ua));
+	case POWER_SUPPLY_PROP_CONSTANT_CHARGE_CURRENT:
+		return mt6375_chg_set_ichg(chg, min(val->intval, chg->ichg_max_ua));
+	case POWER_SUPPLY_PROP_CONSTANT_CHARGE_VOLTAGE:
+		return mt6375_chg_set_cv(chg, min(val->intval, chg->cv_max_uv));
+	default:
+		return -EINVAL;
+	}
+}
+
+static int mt6375_chg_property_is_writeable(struct power_supply *psy,
+					    enum power_supply_property psp)
+{
+	switch (psp) {
+	case POWER_SUPPLY_PROP_INPUT_CURRENT_LIMIT:
+	case POWER_SUPPLY_PROP_CONSTANT_CHARGE_CURRENT:
+	case POWER_SUPPLY_PROP_CONSTANT_CHARGE_VOLTAGE:
+		return 1;
+	default:
+		return 0;
+	}
+}
+
+/*
+ * Track the active sink current from the sibling TCPM port. The notifier
+ * allows this driver to register the OTG regulator before TCPM probes.
+ */
+static int mt6375_chg_update_aicr(struct power_supply *psy, void *data)
+{
+	struct mt6375_chg *chg = data;
+	struct device *tcpc = psy->dev.parent;
+	union power_supply_propval val;
+	int ua = MT6375_AICR_DEFAULT_UA;
+	int ret;
+
+	if (!tcpc || tcpc->parent != chg->dev->parent ||
+	    !strstarts(psy->desc->name, "tcpm-source-psy-"))
+		return 0;
+
+	if (!power_supply_get_property(psy, POWER_SUPPLY_PROP_ONLINE, &val) &&
+	    val.intval &&
+	    !power_supply_get_property(psy, POWER_SUPPLY_PROP_CURRENT_NOW, &val) &&
+	    val.intval > 0)
+		ua = val.intval;
+
+	scoped_guard(mutex, &chg->lock) {
+		chg->aicr_max_ua = ua;
+		ret = mt6375_chg_set_aicr(chg, ua);
+	}
+	if (ret)
+		dev_err_ratelimited(chg->dev, "Failed to set input current: %pe\n", ERR_PTR(ret));
+	else
+		power_supply_changed(chg->psy);
+
+	return 0;
+}
+
+static int mt6375_chg_psy_notifier(struct notifier_block *nb,
+				   unsigned long event, void *data)
+{
+	struct mt6375_chg *chg = container_of(nb, struct mt6375_chg, psy_nb);
+
+	if (event == PSY_EVENT_PROP_CHANGED)
+		mt6375_chg_update_aicr(data, chg);
+
+	return NOTIFY_OK;
+}
+
+static const enum power_supply_property mt6375_chg_props[] = {
+	POWER_SUPPLY_PROP_ONLINE,
+	POWER_SUPPLY_PROP_INPUT_CURRENT_LIMIT,
+	POWER_SUPPLY_PROP_CONSTANT_CHARGE_CURRENT,
+	POWER_SUPPLY_PROP_CONSTANT_CHARGE_CURRENT_MAX,
+	POWER_SUPPLY_PROP_CONSTANT_CHARGE_VOLTAGE,
+	POWER_SUPPLY_PROP_CONSTANT_CHARGE_VOLTAGE_MAX,
+};
+
+/* Charge limits from the monitored battery, set before the supply is used */
+static int mt6375_chg_init(struct power_supply *psy)
+{
+	struct mt6375_chg *chg = power_supply_get_drvdata(psy);
+	struct power_supply_battery_info *info;
+	int ret;
+
+	ret = power_supply_get_battery_info(psy, &info);
+	if (ret)
+		return dev_err_probe(chg->dev, ret, "Failed to get the battery info\n");
+
+	chg->ichg_max_ua = info->constant_charge_current_max_ua;
+	chg->cv_max_uv = info->constant_charge_voltage_max_uv;
+	power_supply_put_battery_info(psy, info);
+
+	if (chg->ichg_max_ua < MT6375_ICHG_MIN_UA ||
+	    chg->cv_max_uv < MT6375_CV_MIN_UV)
+		return dev_err_probe(chg->dev, -EINVAL,
+				     "Battery charge limits missing or too low\n");
+
+	chg->ichg_max_ua = min(chg->ichg_max_ua, MT6375_ICHG_MAX_UA);
+	chg->cv_max_uv = min(chg->cv_max_uv, MT6375_CV_MAX_UV);
+
+	ret = mt6375_chg_set_cv(chg, chg->cv_max_uv);
+	if (!ret)
+		ret = mt6375_chg_set_ichg(chg, chg->ichg_max_ua);
+	if (ret)
+		return dev_err_probe(chg->dev, ret, "Failed to set charge parameters\n");
+
+	return 0;
+}
+
+static const struct power_supply_desc mt6375_chg_desc = {
+	.name = "mt6375-charger",
+	.type = POWER_SUPPLY_TYPE_USB,
+	.properties = mt6375_chg_props,
+	.num_properties = ARRAY_SIZE(mt6375_chg_props),
+	.get_property = mt6375_chg_get_property,
+	.set_property = mt6375_chg_set_property,
+	.property_is_writeable = mt6375_chg_property_is_writeable,
+	.init = mt6375_chg_init,
+};
+
+static irqreturn_t mt6375_chg_power_irq(int irq, void *data)
+{
+	struct mt6375_chg *chg = data;
+
+	power_supply_changed(chg->psy);
+	return IRQ_HANDLED;
+}
+
+static void mt6375_chg_unreg_notifier(void *nb)
+{
+	power_supply_unreg_notifier(nb);
+}
+
+static int mt6375_chg_probe(struct platform_device *pdev)
+{
+	static const char * const irq_names[] = { "pwr-rdy", "detach" };
+	struct device *dev = &pdev->dev;
+	struct power_supply_config psy_cfg = {};
+	struct regulator_config reg_cfg = {};
+	struct regulator_dev *rdev;
+	struct mt6375_chg *chg;
+	int i, irq, ret;
+
+	chg = devm_kzalloc(dev, sizeof(*chg), GFP_KERNEL);
+	if (!chg)
+		return -ENOMEM;
+
+	chg->dev = dev;
+	chg->regmap = dev_get_regmap(dev->parent, NULL);
+	if (!chg->regmap)
+		return dev_err_probe(dev, -ENODEV, "No parent regmap\n");
+
+	ret = devm_mutex_init(dev, &chg->lock);
+	if (ret)
+		return ret;
+
+	chg->aicr_max_ua = MT6375_AICR_DEFAULT_UA;
+	ret = mt6375_chg_set_aicr(chg, chg->aicr_max_ua);
+	if (ret)
+		return dev_err_probe(dev, ret, "Failed to set initial input current\n");
+
+	reg_cfg.dev = dev;
+	reg_cfg.driver_data = chg;
+	reg_cfg.regmap = chg->regmap;
+	rdev = devm_regulator_register(dev, &mt6375_otg_desc, &reg_cfg);
+	if (IS_ERR(rdev))
+		return dev_err_probe(dev, PTR_ERR(rdev),
+				     "Failed to register the OTG regulator\n");
+
+	psy_cfg.drv_data = chg;
+	psy_cfg.fwnode = dev_fwnode(dev);
+	chg->psy = devm_power_supply_register(dev, &mt6375_chg_desc, &psy_cfg);
+	if (IS_ERR(chg->psy))
+		return dev_err_probe(dev, PTR_ERR(chg->psy),
+				     "Failed to register the power supply\n");
+
+	chg->psy_nb.notifier_call = mt6375_chg_psy_notifier;
+	ret = power_supply_reg_notifier(&chg->psy_nb);
+	if (ret)
+		return ret;
+	ret = devm_add_action_or_reset(dev, mt6375_chg_unreg_notifier, &chg->psy_nb);
+	if (ret)
+		return ret;
+
+	/* The Type-C port may have come up first */
+	power_supply_for_each_psy(chg, mt6375_chg_update_aicr);
+
+	for (i = 0; i < ARRAY_SIZE(irq_names); i++) {
+		irq = platform_get_irq_byname_optional(pdev, irq_names[i]);
+		if (irq == -ENXIO)
+			continue;
+		if (irq < 0)
+			return irq;
+
+		ret = devm_request_threaded_irq(dev, irq, NULL,
+						mt6375_chg_power_irq,
+						IRQF_ONESHOT, irq_names[i],
+						chg);
+		if (ret)
+			return ret;
+	}
+
+	return 0;
+}
+
+static const struct of_device_id mt6375_chg_of_match[] = {
+	{ .compatible = "mediatek,mt6375-charger" },
+	{ }
+};
+MODULE_DEVICE_TABLE(of, mt6375_chg_of_match);
+
+static struct platform_driver mt6375_chg_driver = {
+	.driver = {
+		.name = "mt6375-charger",
+		.of_match_table = mt6375_chg_of_match,
+	},
+	.probe = mt6375_chg_probe,
+};
+module_platform_driver(mt6375_chg_driver);
+
+MODULE_DESCRIPTION("MediaTek MT6375 charger driver");
+MODULE_LICENSE("GPL");

-- 
2.56.1

