From: =?utf-8?q?Moln=C3=A1r_M=C3=A1t=C3=A9?= <matemolnar88@gmail.com>
Date: Sun, 06 Dec 2026 04:08:56 +0100
Subject: [PATCH v7 4/9] power: axp20x_battery: Add constant charge current
 table
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
Message-Id: <20261206-axp192-v7-4-0200fc77da53@gmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796526534; l=4376;
 i=matemolnar88@gmail.com; s=20261206; h=from:subject:message-id;
 bh=D5ti3GIYhSUEohzAorgIlBk6Ij2FsVmivq5onb5mcM0=;
 b=LHxLWjD+K245EQo4bd4MZHXgzxBgfCz79hFaAjDgtyCpUw2GACuI/JHhS0jyciqI84ZVosy+5
 ZIzHX4esMPjBkRvfh9bvYRuc84B8vJdz6gaopymRRP6IL8KkETEm3DH
X-Developer-Key: i=matemolnar88@gmail.com; a=ed25519;
 pk=o0eaP3d+Tu4uOuWOIB+3z9PU2PVp44IJx39jgd4q4F4=
X-Endpoint-Received: by B4 Relay for matemolnar88@gmail.com/20261206 with auth_id=1759
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Aidan MacDonald <aidanmacdonald.0x0@gmail.com>

Add a table-based lookup method for constant charge current,
which is necessary when the setting cannot be represented as
a linear range.

This also replaces the hard-coded 300 mA default ccc setting
if the DT-specified value is unsupported; the minimum value
for the device is now set exactly instead of relying on the
value being rounded down to a supported value.

Signed-off-by: Aidan MacDonald <aidanmacdonald.0x0@gmail.com>
[Molnár Máté: rebased onto the current driver, which now has per-variant
 descriptors and callbacks; dropped the review tags because of the rework]
Signed-off-by: Molnár Máté <matemolnar88@gmail.com>
---
 drivers/power/supply/axp20x_battery.c | 59 ++++++++++++++++++++++++++++-------
 1 file changed, 47 insertions(+), 12 deletions(-)

diff --git a/drivers/power/supply/axp20x_battery.c b/drivers/power/supply/axp20x_battery.c
index 4af1a209c..f31b735ed 100644
--- a/drivers/power/supply/axp20x_battery.c
+++ b/drivers/power/supply/axp20x_battery.c
@@ -98,6 +98,14 @@ struct axp_data {
 	int		ccc_offset;
 	unsigned int	ccc_reg;
 	unsigned int	ccc_mask;
+	/*
+	 * Lookup table for constant charge current, if provided this is used
+	 * instead of ccc_scale/ccc_offset.
+	 *
+	 * The table is indexed by the field AXP20X_CHRG_CTRL1_TGT_CURR so it
+	 * must have AXP20X_CHRG_CTRL1_TGT_CURR+1 elements.
+	 */
+	const int	*ccc_table;
 	bool		has_fg_valid;
 	const struct	power_supply_desc *bat_ps_desc;
 	int	(*get_max_voltage)(struct axp20x_batt_ps *batt, int *val);
@@ -253,7 +261,10 @@ static int axp20x_get_constant_charge_current(struct axp20x_batt_ps *axp,
 
 	*val &= AXP20X_CHRG_CTRL1_TGT_CURR;
 
-	*val = *val * axp->data->ccc_scale + axp->data->ccc_offset;
+	if (axp->data->ccc_table)
+		*val = axp->data->ccc_table[*val];
+	else
+		*val = *val * axp->data->ccc_scale + axp->data->ccc_offset;
 
 	return 0;
 }
@@ -675,16 +686,35 @@ static int axp717_battery_set_max_voltage(struct axp20x_batt_ps *axp20x_batt,
 				  AXP717_CHRG_CV_VOLT_MASK, val);
 }
 
+static int axp20x_get_constant_charge_current_sel(struct axp20x_batt_ps *axp_batt,
+						  int charge_current)
+{
+	int i;
+
+	if (axp_batt->data->ccc_table) {
+		for (i = AXP20X_CHRG_CTRL1_TGT_CURR; i >= 0; i--) {
+			if (axp_batt->data->ccc_table[i] <= charge_current)
+				return i;
+		}
+
+		return -EINVAL;
+	}
+
+	i = (charge_current - axp_batt->data->ccc_offset) / axp_batt->data->ccc_scale;
+	if (i > AXP20X_CHRG_CTRL1_TGT_CURR || i < 0)
+		return -EINVAL;
+
+	return i;
+}
+
 static int axp20x_set_constant_charge_current(struct axp20x_batt_ps *axp_batt,
 					      int charge_current)
 {
 	if (charge_current > axp_batt->max_ccc)
 		return -EINVAL;
 
-	charge_current = (charge_current - axp_batt->data->ccc_offset) /
-		axp_batt->data->ccc_scale;
-
-	if (charge_current > AXP20X_CHRG_CTRL1_TGT_CURR || charge_current < 0)
+	charge_current = axp20x_get_constant_charge_current_sel(axp_batt, charge_current);
+	if (charge_current < 0)
 		return -EINVAL;
 
 	return regmap_update_bits(axp_batt->regmap, AXP20X_CHRG_CTRL1,
@@ -714,14 +744,14 @@ static int axp20x_set_max_constant_charge_current(struct axp20x_batt_ps *axp,
 {
 	bool lower_max = false;
 
-	charge_current = (charge_current - axp->data->ccc_offset) /
-		axp->data->ccc_scale;
-
-	if (charge_current > AXP20X_CHRG_CTRL1_TGT_CURR || charge_current < 0)
+	charge_current = axp20x_get_constant_charge_current_sel(axp, charge_current);
+	if (charge_current < 0)
 		return -EINVAL;
 
-	charge_current = charge_current * axp->data->ccc_scale +
-		axp->data->ccc_offset;
+	if (axp->data->ccc_table)
+		charge_current = axp->data->ccc_table[charge_current];
+	else
+		charge_current = charge_current * axp->data->ccc_scale + axp->data->ccc_offset;
 
 	if (charge_current > axp->max_ccc)
 		dev_warn(axp->dev,
@@ -972,7 +1002,12 @@ static void axp209_set_battery_info(struct platform_device *pdev,
 	if (ccc <= 0 || axp20x_set_constant_charge_current(axp_batt, ccc)) {
 		dev_err(&pdev->dev,
 			"couldn't set ccc from DT: fallback to min value\n");
-		ccc = 300000;
+
+		if (axp_batt->data->ccc_table)
+			ccc = axp_batt->data->ccc_table[0];
+		else
+			ccc = axp_batt->data->ccc_offset;
+
 		axp_batt->max_ccc = ccc;
 		axp20x_set_constant_charge_current(axp_batt, ccc);
 	}

-- 
2.43.0

