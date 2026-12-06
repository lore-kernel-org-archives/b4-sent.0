From: =?utf-8?q?Moln=C3=A1r_M=C3=A1t=C3=A9?= <matemolnar88@gmail.com>
Date: Sun, 06 Dec 2026 04:08:59 +0100
Subject: [PATCH v7 7/9] power: axp20x_battery: Estimate AXP192 capacity
 from the OCV table
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
Message-Id: <20261206-axp192-v7-7-0200fc77da53@gmail.com>
References: <20261206-axp192-v7-0-0200fc77da53@gmail.com>
In-Reply-To: <20261206-axp192-v7-0-0200fc77da53@gmail.com>
To: Jonathan Cameron <jic23@kernel.org>, 
 David Lechner <dlechner@baylibre.com>, 
 =?utf-8?q?Nuno_S=C3=A1?= <nuno.sa@analog.com>, 
 Andy Shevchenko <andy@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Chen-Yu Tsai <wens@kernel.org>, 
 Sebastian Reichel <sre@kernel.org>, Liam Girdwood <lgirdwood@gmail.com>, 
 Mark Brown <broonie@kernel.org>, 
 Dmitry Torokhov <dmitry.torokhov@gmail.com>, Lee Jones <lee@kernel.org>
Cc: linux-iio@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-pm@vger.kernel.org, 
 linux-input@vger.kernel.org, mfd@lists.linux.dev, 
 Aidan MacDonald <aidanmacdonald.0x0@gmail.com>, 
 Alex Bee <knaerzche@gmail.com>, 
 =?utf-8?q?Moln=C3=A1r_M=C3=A1t=C3=A9?= <matemolnar88@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796526534; l=4207;
 i=matemolnar88@gmail.com; s=20261206; h=from:subject:message-id;
 bh=h+Qu+IJbIL+YLMXUbnjoOaDuPKAcbbKIyz5Qa/HcyR8=;
 b=VJEQU1q0sVBery87S2fuj5kxmXjI3t3jLNVJ/4sIpuaKuEQ9uQthl7lyQ73kQgHiXPButcApA
 0mtguNLV2HnCGoMC/as2K2gncExUB/Whs4D9AUFT4Y1iHwaEbsqOS2p
X-Developer-Key: i=matemolnar88@gmail.com; a=ed25519;
 pk=o0eaP3d+Tu4uOuWOIB+3z9PU2PVp44IJx39jgd4q4F4=
X-Endpoint-Received: by B4 Relay for matemolnar88@gmail.com/20261206 with auth_id=1759
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The AXP192 has no fuel gauge, so the driver does not report a capacity
at all. Userspace then has no idea how full the battery is: UPower, for
example, reads 0% and powers the device off as soon as the battery
reports discharging.

Use the OCV table of the monitored battery, when one is given, to
estimate the capacity from the battery voltage. The voltage is corrected
for the drop across the battery's internal resistance when the battery
info has it. Keep the battery info around for this on PMICs without a
fuel gauge instead of releasing it after probe.

Signed-off-by: Molnár Máté <matemolnar88@gmail.com>
---
 drivers/power/supply/axp20x_battery.c | 58 ++++++++++++++++++++++++++++++++++-
 1 file changed, 57 insertions(+), 1 deletion(-)

diff --git a/drivers/power/supply/axp20x_battery.c b/drivers/power/supply/axp20x_battery.c
index b55089a81..3c3cf349f 100644
--- a/drivers/power/supply/axp20x_battery.c
+++ b/drivers/power/supply/axp20x_battery.c
@@ -21,6 +21,7 @@
 #include <linux/err.h>
 #include <linux/interrupt.h>
 #include <linux/irq.h>
+#include <linux/math64.h>
 #include <linux/module.h>
 #include <linux/of.h>
 #include <linux/platform_device.h>
@@ -128,6 +129,8 @@ struct axp20x_batt_ps {
 	/* Maximum constant charge current */
 	unsigned int max_ccc;
 	const struct axp_data	*data;
+	/* Battery info kept for the OCV capacity estimate on PMICs without FG */
+	struct power_supply_battery_info *bat_info;
 	bool ts_disable;
 };
 
@@ -285,6 +288,50 @@ static int axp717_get_constant_charge_current(struct axp20x_batt_ps *axp,
 	return 0;
 }
 
+static int axp20x_battery_get_prop(struct power_supply *psy,
+				   enum power_supply_property psp,
+				   union power_supply_propval *val);
+
+/*
+ * Estimate the capacity from the open circuit voltage for PMICs without a
+ * fuel gauge, using the OCV table of the monitored battery. The OCV is
+ * approximated from the battery voltage and current with the battery's
+ * internal resistance, when it is known.
+ */
+static int axp20x_battery_ocv_capacity(struct axp20x_batt_ps *axp20x_batt,
+				       int *val)
+{
+	struct power_supply_battery_info *info = axp20x_batt->bat_info;
+	union power_supply_propval v, i;
+	int ret;
+
+	if (!info || !info->ocv_table[0])
+		return -ENODATA;
+
+	ret = axp20x_battery_get_prop(axp20x_batt->batt,
+				      POWER_SUPPLY_PROP_VOLTAGE_NOW, &v);
+	if (ret)
+		return ret;
+
+	ret = axp20x_battery_get_prop(axp20x_batt->batt,
+				      POWER_SUPPLY_PROP_CURRENT_NOW, &i);
+	if (ret)
+		return ret;
+
+	if (info->factory_internal_resistance_uohm > 0)
+		v.intval -= div_s64((s64)i.intval *
+				    info->factory_internal_resistance_uohm,
+				    1000000);
+
+	/* ponytail: no temperature sensor wired up, assume 20 C */
+	ret = power_supply_batinfo_ocv2cap(info, v.intval, 20);
+	if (ret < 0)
+		return ret;
+
+	*val = ret;
+	return 0;
+}
+
 static int axp20x_battery_get_prop(struct power_supply *psy,
 				   enum power_supply_property psp,
 				   union power_supply_propval *val)
@@ -423,6 +470,10 @@ static int axp20x_battery_get_prop(struct power_supply *psy,
 			return 0;
 		}
 
+		if (!axp20x_batt->data->has_fg)
+			return axp20x_battery_ocv_capacity(axp20x_batt,
+							   &val->intval);
+
 		ret = regmap_read(axp20x_batt->regmap, AXP20X_FG_RES, &reg);
 		if (ret)
 			return ret;
@@ -955,6 +1006,7 @@ static enum power_supply_property axp192_battery_props[] = {
 	POWER_SUPPLY_PROP_HEALTH,
 	POWER_SUPPLY_PROP_VOLTAGE_MAX,
 	POWER_SUPPLY_PROP_VOLTAGE_MIN,
+	POWER_SUPPLY_PROP_CAPACITY,
 };
 
 static const struct power_supply_desc axp192_batt_ps_desc = {
@@ -1237,7 +1289,11 @@ static int axp20x_power_probe(struct platform_device *pdev)
 
 	if (!power_supply_get_battery_info(axp20x_batt->batt, &info)) {
 		axp20x_batt->data->set_bat_info(pdev, axp20x_batt, info);
-		power_supply_put_battery_info(axp20x_batt->batt, info);
+		/* Without a fuel gauge the OCV table is used for the capacity */
+		if (axp20x_batt->data->has_fg)
+			power_supply_put_battery_info(axp20x_batt->batt, info);
+		else
+			axp20x_batt->bat_info = info;
 	}
 
 	/*

-- 
2.43.0

