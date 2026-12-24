From: Erik Peterson <emcp@enser.io>
Date: Thu, 24 Dec 2026 03:22:14 +0000
Subject: [PATCH v2] power: supply: qcom_smbx: Make the float voltage
 adjustable
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261224-b4-smbx-ccv-v2-1-a0b0dff50bd2@enser.io>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/22PwQ6CMAyGX4XsbNU16MCT72E4sFKkJg6z4YIhv
 LsbXj1+zf9/bRcV2AsHdSkW5TlKkNElwF2haGjdnUG6xAqPeNYaEWwJ4WlnIIrQG2O6vqw6W9c
 qNV6ee5k32635cXjbB9OUFTlh28BgfetoyKOMB8fzBJsfUefQIGEa/We7Keos+78+atBwZKISt
 bGniq7s0jt7GVWzrusXwuY8XNwAAAA=
X-Change-ID: 20261122-b4-smbx-ccv-f777df48db99
To: Sebastian Reichel <sre@kernel.org>
Cc: Casey Connolly <casey.connolly@linaro.org>, 
 Konrad Dybcio <konrad.dybcio@oss.qualcomm.com>, 
 Robin Snyders <robin@snyders.xyz>, Raj Aryan <raj.aryan@oss.qualcomm.com>, 
 linux-pm@vger.kernel.org, linux-arm-msm@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Erik Peterson <emcp@enser.io>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798082533; l=7347;
 i=emcp@enser.io; s=ultron; h=from:subject:message-id;
 bh=prk2CFYsF54sCdLHhwlhDZ+097oeSWv1lG8tbJJi0cU=;
 b=x6ogMPZpxkpvP/ba7f7HrgvR/cgqrDHRbFHkxIE7UDIQ2SoxH9o8GiO47T0xMzD/8mEww6ZLz
 5Bml2hr3mV2BD15eHZIm+RnyYHTQW8cGvCIQlhzw2aLqS5suicdD1BX
X-Developer-Key: i=emcp@enser.io; a=ed25519;
 pk=5sG48Lul+Vn7OzXu3VZrCWk5uvEFPYMXYnAV0TZR/tY=
X-Endpoint-Received: by B4 Relay for emcp@enser.io/ultron with auth_id=1598
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The driver programs the float voltage once at probe, from the battery's
constant-charge-voltage-max-microvolt or voltage-max-design-microvolt,
and userspace cannot change it afterwards. Charging to a lower voltage
is the usual way to slow the ageing of a battery that stays plugged in,
and other chargers allow it through a writable constant_charge_voltage,
for example bq25890 and bq256xx.

Expose the float voltage as a writable CONSTANT_CHARGE_VOLTAGE, and the
value programmed at probe as CONSTANT_CHARGE_VOLTAGE_MAX. Writes are
clamped between the lowest setting (3487500 uV) and that maximum and
rounded down to a 7.5 mV step, so userspace can charge to less than the
battery data allows but never to more, as bq25890 does. The encoding is
the one commit 2a26d260e72a ("power: supply: qcom_smbx: fix float voltage
selector") corrected. Without battery data the maximum is the setting
the boot firmware left, which probe keeps since commit a2d7dc538da2
("power: supply: qcom_smbx: validate battery float voltage"). It is read
before the power supply is registered, so a write that arrives as soon
as the supply appears is clamped too.

A float voltage below the battery's present voltage stops charging, as
intended, but the charger also raises BAT_OV, and that bit can stay set
after the float voltage is raised again. The driver derives status and
health from it, so they keep reading "Not charging" and "Over voltage".
This patch does not change that.

Signed-off-by: Erik Peterson <emcp@enser.io>
---
Tested on a OnePlus 6T (PMI8998) on v7.4-rc3. constant_charge_voltage_max
reads 4395000, and writes read back as follows, with the register checked
through regmap debugfs:

  4100000 -> 4095000 (selector 0x51)
  4500000 -> 4395000 (selector 0x79, the maximum)
  3000000 -> 3487500 (selector 0x00, the lowest setting)

After the float voltage was raised again the battery charged within
seconds, but BAT_OV was still set ten minutes later and cleared at the
next boot. Commit 2548e4fa576a ("power: supply: qcom_smbx: notify battery
overvoltage recovery") reports the fall of that bit; here it did not fall.

PM660 was not tested.

Robin Snyders' SMB5 series and Raj Aryan's PM4125 series, both pending,
touch the same driver. Neither makes the float voltage writable; whichever
goes second needs a small rebase.
---
Changes in v2:
- Read the maximum before registering the power supply; a write that arrived in between
  was clamped to 0 and programmed 3.84 V
- Set the maximum from the programmed selector instead of reading it back
- Test results below the --- line, not in the commit message
- Changelog names the merged commits this builds on (Robin Snyders' selector fix,
  float-voltage validation and BAT_OV recovery notify)
- Sent under my real name; v1 went out as EMCP333
- Link to v1: https://lore.kernel.org/r/20261122-b4-smbx-ccv-v1-1-0ecc4217b58c@enser.io
---
 drivers/power/supply/qcom_smbx.c | 45 ++++++++++++++++++++++++++++++++++++++++
 1 file changed, 45 insertions(+)

diff --git a/drivers/power/supply/qcom_smbx.c b/drivers/power/supply/qcom_smbx.c
index a4f5ffd3cd6e..cf661d3be909 100644
--- a/drivers/power/supply/qcom_smbx.c
+++ b/drivers/power/supply/qcom_smbx.c
@@ -369,6 +369,7 @@ struct smb_init_register {
  * @base:		Base address for smb registers
  * @regmap:		Register map
  * @batt_info:		Battery data from DT
+ * @float_voltage_max_uv: Highest float voltage userspace may set, in uV
  * @initial_charge_enable: Charging enable state before hardware setup
  * @status_change_work: Worker to handle plug/unplug events
  * @cable_irq:		USB plugin IRQ
@@ -383,6 +384,7 @@ struct smb_chip {
 	unsigned int base;
 	struct regmap *regmap;
 	struct power_supply_battery_info *batt_info;
+	int float_voltage_max_uv;
 	u8 initial_charge_enable;
 
 	struct delayed_work status_change_work;
@@ -405,6 +407,8 @@ static enum power_supply_property smb_properties[] = {
 	POWER_SUPPLY_PROP_HEALTH,
 	POWER_SUPPLY_PROP_ONLINE,
 	POWER_SUPPLY_PROP_USB_TYPE,
+	POWER_SUPPLY_PROP_CONSTANT_CHARGE_VOLTAGE,
+	POWER_SUPPLY_PROP_CONSTANT_CHARGE_VOLTAGE_MAX,
 };
 
 static int smb_get_prop_usb_online(struct smb_chip *chip, int *val)
@@ -639,6 +643,32 @@ static int smb_get_prop_health(struct smb_chip *chip, int *val)
 	return 0;
 }
 
+static int smb_get_float_voltage(struct smb_chip *chip, int *val)
+{
+	unsigned int sel;
+	int rc;
+
+	rc = regmap_read(chip->regmap, chip->base + FLOAT_VOLTAGE_CFG, &sel);
+	if (rc < 0)
+		return rc;
+
+	*val = SMB2_FLOAT_VOLTAGE_MIN_UV +
+	       (sel & FLOAT_VOLTAGE_SETTING_MASK) * SMB2_FLOAT_VOLTAGE_STEP_UV;
+
+	return 0;
+}
+
+static int smb_set_float_voltage(struct smb_chip *chip, int val)
+{
+	unsigned int sel;
+
+	val = clamp(val, SMB2_FLOAT_VOLTAGE_MIN_UV, chip->float_voltage_max_uv);
+	sel = (val - SMB2_FLOAT_VOLTAGE_MIN_UV) / SMB2_FLOAT_VOLTAGE_STEP_UV;
+
+	return regmap_update_bits(chip->regmap, chip->base + FLOAT_VOLTAGE_CFG,
+				  FLOAT_VOLTAGE_SETTING_MASK, sel);
+}
+
 static int smb_get_property(struct power_supply *psy,
 			     enum power_supply_property psp,
 			     union power_supply_propval *val)
@@ -668,6 +698,11 @@ static int smb_get_property(struct power_supply *psy,
 		return smb_get_prop_health(chip, &val->intval);
 	case POWER_SUPPLY_PROP_USB_TYPE:
 		return smb_apsd_get_charger_type(chip, &val->intval);
+	case POWER_SUPPLY_PROP_CONSTANT_CHARGE_VOLTAGE:
+		return smb_get_float_voltage(chip, &val->intval);
+	case POWER_SUPPLY_PROP_CONSTANT_CHARGE_VOLTAGE_MAX:
+		val->intval = chip->float_voltage_max_uv;
+		return 0;
 	default:
 		dev_err(chip->dev, "invalid property: %d\n", psp);
 		return -EINVAL;
@@ -686,6 +721,8 @@ static int smb_set_property(struct power_supply *psy,
 					  USBIN_SUSPEND_BIT, !val->intval);
 	case POWER_SUPPLY_PROP_CURRENT_MAX:
 		return smb_set_current_limit(chip, val->intval);
+	case POWER_SUPPLY_PROP_CONSTANT_CHARGE_VOLTAGE:
+		return smb_set_float_voltage(chip, val->intval);
 	default:
 		dev_err(chip->dev, "No setter for property: %d\n", psp);
 		return -EINVAL;
@@ -698,6 +735,7 @@ static int smb_property_is_writable(struct power_supply *psy,
 	switch (psp) {
 	case POWER_SUPPLY_PROP_STATUS:
 	case POWER_SUPPLY_PROP_CURRENT_MAX:
+	case POWER_SUPPLY_PROP_CONSTANT_CHARGE_VOLTAGE:
 		return 1;
 	default:
 		return 0;
@@ -1011,6 +1049,10 @@ static int smb_probe(struct platform_device *pdev)
 	if (!desc->name)
 		return -ENOMEM;
 
+	rc = smb_get_float_voltage(chip, &chip->float_voltage_max_uv);
+	if (rc < 0)
+		return dev_err_probe(chip->dev, rc, "Couldn't read vbat max\n");
+
 	chip->chg_psy =
 		devm_power_supply_register(chip->dev, desc, &supply_config);
 	if (IS_ERR(chip->chg_psy))
@@ -1056,6 +1098,9 @@ static int smb_probe(struct platform_device *pdev)
 	if (rc < 0)
 		return dev_err_probe(chip->dev, rc, "Couldn't set vbat max\n");
 
+	chip->float_voltage_max_uv = SMB2_FLOAT_VOLTAGE_MIN_UV +
+				     float_voltage_sel * SMB2_FLOAT_VOLTAGE_STEP_UV;
+
 skip_float_voltage:
 	rc = smb_init_irq(chip, &irq, "bat-ov", smb_handle_batt_overvoltage);
 	if (rc < 0)

---
base-commit: 742bc5bf1c12d4ca86de3d45fc3347781332dd54
change-id: 20261122-b4-smbx-ccv-f777df48db99

Best regards,
--  
Erik Peterson <emcp@enser.io>

