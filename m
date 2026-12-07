From: =?utf-8?q?Moln=C3=A1r_M=C3=A1t=C3=A9?= <r4nd3l8888@gmail.com>
Date: Mon, 07 Dec 2026 13:39:26 +0100
Subject: [PATCH v8 06/10] power: axp20x_battery: Support battery status
 without fuel gauge
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
Message-Id: <20261207-axp192-v8-6-26fc6a4890b4@gmail.com>
References: <20261207-axp192-v8-0-26fc6a4890b4@gmail.com>
In-Reply-To: <20261207-axp192-v8-0-26fc6a4890b4@gmail.com>
To: Jonathan Cameron <jic23@kernel.org>, Andy Shevchenko <andy@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Chen-Yu Tsai <wens@kernel.org>, 
 Sebastian Reichel <sre@kernel.org>, Liam Girdwood <lgirdwood@gmail.com>, 
 Mark Brown <broonie@kernel.org>, 
 Dmitry Torokhov <dmitry.torokhov@gmail.com>, Lee Jones <lee@kernel.org>
Cc: devicetree@vger.kernel.org, linux-kernel@vger.kernel.org, 
 linux-pm@vger.kernel.org, linux-input@vger.kernel.org, mfd@lists.linux.dev, 
 Aidan MacDonald <aidanmacdonald.0x0@gmail.com>, 
 Alex Bee <knaerzche@gmail.com>, 
 =?utf-8?q?Moln=C3=A1r_M=C3=A1t=C3=A9?= <r4nd3l8888@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796647162; l=4608;
 i=r4nd3l8888@gmail.com; s=20261206; h=from:subject:message-id;
 bh=bN3C3ra5TkL5H+s+GZbieisoWd73H9ohqcrEXkjjY/M=;
 b=4GluxIhl36Q44BoCvt8cAYdEERKR5YpWiX+jzXALJ/3QKtsvBH3PNCx6S0G2PxK/jlhBIX7pZ
 00P48NInJpOCLf4LPcYmHNhPYPqfW2D34YPxghAANC6DOsqcUYQL29o
X-Developer-Key: i=r4nd3l8888@gmail.com; a=ed25519;
 pk=o0eaP3d+Tu4uOuWOIB+3z9PU2PVp44IJx39jgd4q4F4=
X-Endpoint-Received: by B4 Relay for r4nd3l8888@gmail.com/20261206 with auth_id=1775
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Aidan MacDonald <aidanmacdonald.0x0@gmail.com>

Add a "has_fg" flag to indicate that the chip has a fuel gauge.
Report battery full status on chips with no fuel gauge using the
battery voltage, unless charging is disabled or there is no battery.

Signed-off-by: Aidan MacDonald <aidanmacdonald.0x0@gmail.com>
[Molnár Máté: rebased onto the current driver, which now has per-variant
 descriptors and callbacks; dropped the review tags because of the rework;
 move the check into a helper, check the charger enable and battery
 presence bits, use MICROVOLT_PER_MILLIVOLT, set has_fg on the AXP717]
Signed-off-by: Molnár Máté <r4nd3l8888@gmail.com>
---
 drivers/power/supply/axp20x_battery.c | 58 +++++++++++++++++++++++++++++++++++
 1 file changed, 58 insertions(+)

diff --git a/drivers/power/supply/axp20x_battery.c b/drivers/power/supply/axp20x_battery.c
index a954fe906..c412d3a7c 100644
--- a/drivers/power/supply/axp20x_battery.c
+++ b/drivers/power/supply/axp20x_battery.c
@@ -28,6 +28,7 @@
 #include <linux/regmap.h>
 #include <linux/slab.h>
 #include <linux/time.h>
+#include <linux/units.h>
 #include <linux/iio/iio.h>
 #include <linux/iio/consumer.h>
 #include <linux/mfd/axp20x.h>
@@ -106,6 +107,7 @@ struct axp_data {
 	 * must have AXP20X_CHRG_CTRL1_TGT_CURR+1 elements.
 	 */
 	const int	*ccc_table;
+	bool		has_fg;
 	bool		has_fg_valid;
 	const struct	power_supply_desc *bat_ps_desc;
 	int	(*get_max_voltage)(struct axp20x_batt_ps *batt, int *val);
@@ -250,6 +252,55 @@ static int axp813_battery_get_max_voltage(struct axp20x_batt_ps *axp20x_batt,
 	return 0;
 }
 
+/*
+ * Without a fuel gauge, report a battery as full when its voltage is at least
+ * the recharge threshold. According to the AXP192 datasheet, charging restarts
+ * when the battery voltage drops below V_rch = V_tgt - 0.1 V.
+ */
+static int axp20x_battery_status_no_fg(struct axp20x_batt_ps *axp20x_batt,
+				       int *status)
+{
+	unsigned int reg;
+	int max_uv, bat_uv;
+	int ret;
+
+	ret = regmap_read(axp20x_batt->regmap, AXP20X_PWR_OP_MODE, &reg);
+	if (ret)
+		return ret;
+
+	if (!(reg & AXP20X_PWR_OP_BATT_PRESENT)) {
+		*status = POWER_SUPPLY_STATUS_UNKNOWN;
+		return 0;
+	}
+
+	ret = regmap_read(axp20x_batt->regmap, AXP20X_CHRG_CTRL1, &reg);
+	if (ret)
+		return ret;
+
+	if (!(reg & AXP20X_CHRG_CTRL1_ENABLE)) {
+		*status = POWER_SUPPLY_STATUS_NOT_CHARGING;
+		return 0;
+	}
+
+	ret = axp20x_batt->data->get_max_voltage(axp20x_batt, &max_uv);
+	if (ret)
+		return ret;
+
+	/* IIO reports the battery voltage in mV */
+	ret = iio_read_channel_processed(axp20x_batt->batt_v, &bat_uv);
+	if (ret)
+		return ret;
+
+	bat_uv *= MICROVOLT_PER_MILLIVOLT;
+
+	if (bat_uv >= max_uv - 100000)
+		*status = POWER_SUPPLY_STATUS_FULL;
+	else
+		*status = POWER_SUPPLY_STATUS_NOT_CHARGING;
+
+	return 0;
+}
+
 static int axp20x_get_constant_charge_current(struct axp20x_batt_ps *axp,
 					      int *val)
 {
@@ -323,6 +374,9 @@ static int axp20x_battery_get_prop(struct power_supply *psy,
 			return 0;
 		}
 
+		if (!axp20x_batt->data->has_fg)
+			return axp20x_battery_status_no_fg(axp20x_batt, &val->intval);
+
 		ret = regmap_read(axp20x_batt->regmap, AXP20X_FG_RES, &val1);
 		if (ret)
 			return ret;
@@ -1065,6 +1119,7 @@ static const struct axp_data axp209_data = {
 	.ccc_offset = 300000,
 	.ccc_reg = AXP20X_CHRG_CTRL1,
 	.ccc_mask = AXP20X_CHRG_CTRL1_TGT_CURR,
+	.has_fg = true,
 	.bat_ps_desc = &axp209_batt_ps_desc,
 	.get_max_voltage = axp20x_battery_get_max_voltage,
 	.set_max_voltage = axp20x_battery_set_max_voltage,
@@ -1078,6 +1133,7 @@ static const struct axp_data axp221_data = {
 	.ccc_reg = AXP20X_CHRG_CTRL1,
 	.ccc_mask = AXP20X_CHRG_CTRL1_TGT_CURR,
 	.has_fg_valid = true,
+	.has_fg = true,
 	.bat_ps_desc = &axp209_batt_ps_desc,
 	.get_max_voltage = axp22x_battery_get_max_voltage,
 	.set_max_voltage = axp22x_battery_set_max_voltage,
@@ -1093,6 +1149,7 @@ static const struct axp_data axp717_data = {
 	.bat_ps_desc = &axp717_batt_ps_desc,
 	.get_max_voltage = axp717_battery_get_max_voltage,
 	.set_max_voltage = axp717_battery_set_max_voltage,
+	.has_fg = true,
 	.cfg_iio_chan = axp717_bat_cfg_iio_channels,
 	.set_bat_info = axp717_set_battery_info,
 };
@@ -1103,6 +1160,7 @@ static const struct axp_data axp813_data = {
 	.ccc_reg = AXP20X_CHRG_CTRL1,
 	.ccc_mask = AXP20X_CHRG_CTRL1_TGT_CURR,
 	.has_fg_valid = true,
+	.has_fg = true,
 	.bat_ps_desc = &axp209_batt_ps_desc,
 	.get_max_voltage = axp813_battery_get_max_voltage,
 	.set_max_voltage = axp20x_battery_set_max_voltage,

-- 
2.43.0

