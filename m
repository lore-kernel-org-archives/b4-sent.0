From: David Heidelberg <david@ixit.cz>
Date: Fri, 25 Dec 2026 06:07:09 +0100
Subject: [PATCH 2/3] power: supply: qcom_smbx: Configure the DCIN input
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261225-smbx-dcin-v1-2-c20bc0c253cd@ixit.cz>
References: <20261225-smbx-dcin-v1-0-c20bc0c253cd@ixit.cz>
In-Reply-To: <20261225-smbx-dcin-v1-0-c20bc0c253cd@ixit.cz>
To: Casey Connolly <casey.connolly@linaro.org>, 
 Sebastian Reichel <sre@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>
Cc: linux-arm-msm@vger.kernel.org, linux-pm@vger.kernel.org, 
 devicetree@vger.kernel.org, phone-devel@vger.kernel.org, 
 David Heidelberg <david@ixit.cz>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=9720; i=david@ixit.cz;
 h=from:subject:message-id; bh=3I4tKM6+SwO6ljospin3RXafU1fnW8jIi5acMSUya+k=;
 b=owEBbQKS/ZANAwAIAWACP8TTSSByAcsmYgBrLfn+0lgEaMxufOxP1OWHc0dP1/JjyjLcbmkif
 NfssAzUFMeJAjMEAAEIAB0WIQTXegnP7twrvVOnBHRgAj/E00kgcgUCay35/gAKCRBgAj/E00kg
 crLgEAC++O0HVvpCDbiJqwOLeUpJGZW6SIcB17JAEIFSTr6u+jZJgjlgN8V0ph4kyFnJs/YT5h/
 P6B8Mgo0+c9zRIBiNTB5vRwPN85HjwxbvPCKbKgJkd/urZlFTrh7hMIa28jrTlgxWN0ACfRTuWb
 IhrISuFXuY142TKRuDTN2SNSmc6rGu1FPltiDkFIG3Bt5hjVLsrpih60Fp+V/1JDwx8NQkWniWK
 1xUx+iI22NBkkuw5YCb0cbMp/dbzFbkvuRrc2w20Hv/HqzjnbxtrXDd14MCTY3Q5718xgQduPKI
 vwKgFsN3HK+ZF0cPx/aFnEYRAQMVZbCfgdhdU4fVulFQGtjsV1CINlzCQn0Uv0rEuqmZ4v4p2Dx
 Zi5bF4h1jfncBfWCUyc/ulhLqnZ0gkw1UX5fyzGNrtFyhpUyOZxj0m9Cx0Q3A30finxCLIIfpP+
 7UCRcuFi6xgopz/WQfWsSZvFdIX9qE6oylLJcVc7MTRZdG3FBqXS2iqgJWSxc0aR5B7zN3B0mOk
 +v0zQy+v656uBWtoLdD1VKppov5vxCdZ5+jEHNb7Nntn/yS8y1npHJAFJVvRg1uu6HSp/jkO4+F
 BHKyfUJaPmeWFJnkev0zbkPIA/pFOa1ytuo+Ws8PMCM18JL6uGBzUxl+oHiRPcnjO/MZXWNhzqX
 nM0hgA7wyqgg0RQ==
X-Developer-Key: i=david@ixit.cz; a=openpgp;
 fpr=D77A09CFEEDC2BBD53A7047460023FC4D3492072
X-Endpoint-Received: by B4 Relay for david@ixit.cz/default with auth_id=355
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The Google Pixel 3 feeds the output of its wireless power receiver
into the DCIN input of the PMI8998, which the driver so far ignored.

Follow the vendor driver and configure DCIN for a plain DC supply
rather than the WiPower protocol, and limit the input current to
700mA, which is what a 5V baseline power profile transmitter can
deliver. Also handle the optional dcin-plugin interrupt to notify
userspace of input changes.

The charging status was derived from USB being the active input, so
charging from DCIN was reported as discharging. Base it on any valid
input instead.

Signed-off-by: David Heidelberg <david@ixit.cz>
---
 drivers/power/supply/qcom_smbx.c | 99 ++++++++++++++++++++++++++++++++++++----
 1 file changed, 91 insertions(+), 8 deletions(-)

diff --git a/drivers/power/supply/qcom_smbx.c b/drivers/power/supply/qcom_smbx.c
index a4f5ffd3cd6e5..d43648209bc82 100644
--- a/drivers/power/supply/qcom_smbx.c
+++ b/drivers/power/supply/qcom_smbx.c
@@ -273,16 +273,28 @@
 
 #define USBIN_CONT_AICL_THRESHOLD_CFG			0x384
 #define USBIN_CONT_AICL_THRESHOLD_CFG_MASK		GENMASK(5, 0)
 
 #define DC_ENG_SSUPPLY_CFG2				0x4C1
 #define ENG_SSUPPLY_IVREF_OTG_SS_MASK			GENMASK(2, 0)
 #define OTG_SS_SLOW					0x3
 
+#define DCIN_INT_RT_STS					0x410
+#define DCIN_PLUGIN_RT_STS_BIT				BIT(4)
+
+#define DCIN_CMD_IL					0x440
+#define DCIN_SUSPEND_BIT				BIT(0)
+
+#define DCIN_CURRENT_LIMIT_CFG				0x470
+#define DCIN_CURRENT_LIMIT_MASK				GENMASK(7, 0)
+
+#define DCIN_AICL_OPTIONS_CFG				0x480
+#define DCIN_AICL_ADC_EN_BIT				BIT(3)
+
 #define DCIN_AICL_REF_SEL_CFG				0x481
 #define DCIN_CONT_AICL_THRESHOLD_CFG_MASK		GENMASK(5, 0)
 
 #define WI_PWR_OPTIONS					0x495
 #define CHG_OK_BIT					BIT(7)
 #define WIPWR_UVLO_IRQ_OPT_BIT				BIT(6)
 #define BUCK_HOLDOFF_ENABLE_BIT				BIT(5)
 #define CHG_OK_HW_SW_SELECT_BIT				BIT(4)
@@ -367,31 +379,33 @@ struct smb_init_register {
  * @dev:		Device reference for power_supply
  * @name:		The platform device name
  * @base:		Base address for smb registers
  * @regmap:		Register map
  * @batt_info:		Battery data from DT
  * @initial_charge_enable: Charging enable state before hardware setup
  * @status_change_work: Worker to handle plug/unplug events
  * @cable_irq:		USB plugin IRQ
+ * @has_dcin:		Whether the board describes a DCIN input
  * @wakeup_enabled:	If the cable IRQ will cause a wakeup
  * @usb_in_i_chan:	USB_IN current measurement channel
  * @usb_in_v_chan:	USB_IN voltage measurement channel
  * @chg_psy:		Charger power supply instance
  */
 struct smb_chip {
 	struct device *dev;
 	const char *name;
 	unsigned int base;
 	struct regmap *regmap;
 	struct power_supply_battery_info *batt_info;
 	u8 initial_charge_enable;
 
 	struct delayed_work status_change_work;
 	int cable_irq;
+	bool has_dcin;
 	bool wakeup_enabled;
 
 	struct iio_channel *usb_in_i_chan;
 	struct iio_channel *usb_in_v_chan;
 
 	struct power_supply *chg_psy;
 };
 
@@ -402,32 +416,55 @@ static enum power_supply_property smb_properties[] = {
 	POWER_SUPPLY_PROP_CURRENT_NOW,
 	POWER_SUPPLY_PROP_VOLTAGE_NOW,
 	POWER_SUPPLY_PROP_STATUS,
 	POWER_SUPPLY_PROP_HEALTH,
 	POWER_SUPPLY_PROP_ONLINE,
 	POWER_SUPPLY_PROP_USB_TYPE,
 };
 
+static int smb_get_power_path_status(struct smb_chip *chip, unsigned int *stat)
+{
+	int rc;
+
+	rc = regmap_read(chip->regmap, chip->base + POWER_PATH_STATUS, stat);
+	if (rc < 0)
+		dev_err(chip->dev, "Couldn't read power path status: %d\n", rc);
+
+	return rc;
+}
+
 static int smb_get_prop_usb_online(struct smb_chip *chip, int *val)
 {
 	unsigned int stat;
 	int rc;
 
-	rc = regmap_read(chip->regmap, chip->base + POWER_PATH_STATUS, &stat);
-	if (rc < 0) {
-		dev_err(chip->dev, "Couldn't read power path status: %d\n", rc);
+	rc = smb_get_power_path_status(chip, &stat);
+	if (rc < 0)
 		return rc;
-	}
 
 	*val = (stat & P_PATH_USE_USBIN_BIT) &&
 	       (stat & P_PATH_VALID_INPUT_POWER_SOURCE_STS_BIT);
 	return 0;
 }
 
+/* Any valid input, USBIN or DCIN */
+static int smb_get_prop_input_present(struct smb_chip *chip, int *val)
+{
+	unsigned int stat;
+	int rc;
+
+	rc = smb_get_power_path_status(chip, &stat);
+	if (rc < 0)
+		return rc;
+
+	*val = !!(stat & P_PATH_VALID_INPUT_POWER_SOURCE_STS_BIT);
+	return 0;
+}
+
 /*
  * Qualcomm "automatic power source detection" aka APSD
  * tells us what type of charger we're connected to.
  */
 static int smb_apsd_get_charger_type(struct smb_chip *chip, int *val)
 {
 	unsigned int apsd_stat, stat;
 	int usb_online = 0;
@@ -465,21 +502,21 @@ static int smb_apsd_get_charger_type(struct smb_chip *chip, int *val)
 		*val = POWER_SUPPLY_USB_TYPE_SDP;
 
 	return 0;
 }
 
 static int smb_get_prop_status(struct smb_chip *chip, int *val)
 {
 	unsigned char stat[2];
-	int usb_online = 0;
+	int input_present = 0;
 	int rc;
 
-	rc = smb_get_prop_usb_online(chip, &usb_online);
-	if (!usb_online) {
+	rc = smb_get_prop_input_present(chip, &input_present);
+	if (!input_present) {
 		*val = POWER_SUPPLY_STATUS_DISCHARGING;
 		return rc;
 	}
 
 	rc = regmap_bulk_read(chip->regmap,
 			      chip->base + BATTERY_CHARGER_STATUS_1, &stat, 2);
 	if (rc < 0) {
 		dev_err(chip->dev, "Failed to read charging status ret=%d\n",
@@ -734,16 +771,34 @@ static irqreturn_t smb_handle_usb_plugin(int irq, void *data)
 	power_supply_changed(chip->chg_psy);
 
 	schedule_delayed_work(&chip->status_change_work,
 			      msecs_to_jiffies(1500));
 
 	return IRQ_HANDLED;
 }
 
+static irqreturn_t smb_handle_dcin_plugin(int irq, void *data)
+{
+	struct smb_chip *chip = data;
+	unsigned int stat;
+	int rc;
+
+	rc = regmap_read(chip->regmap, chip->base + DCIN_INT_RT_STS, &stat);
+	if (rc < 0)
+		dev_err(chip->dev, "Couldn't read DCIN status: %d\n", rc);
+	else
+		dev_dbg(chip->dev, "DCIN %s\n",
+			stat & DCIN_PLUGIN_RT_STS_BIT ? "plugged" : "unplugged");
+
+	power_supply_changed(chip->chg_psy);
+
+	return IRQ_HANDLED;
+}
+
 static irqreturn_t smb_handle_usb_icl_change(int irq, void *data)
 {
 	struct smb_chip *chip = data;
 
 	power_supply_changed(chip->chg_psy);
 
 	return IRQ_HANDLED;
 }
@@ -883,16 +938,27 @@ static const struct smb_init_register smb_init_seq[] = {
 	/*
 	 * This overrides all of the current limit options exposed to userspace
 	 * and prevents the device from pulling more than ~1A. This is done
 	 * to minimise potential fire hazard risks.
 	 */
 	{ .addr = FAST_CHARGE_CURRENT_CFG,
 	  .mask = FAST_CHARGE_CURRENT_SETTING_MASK,
 	  .val = 1000000 / CURRENT_SCALE_FACTOR },
+	/*
+	 * DCIN is fed by a wireless power receiver on some boards. Don't use
+	 * the WiPower protocol and limit the input current to what a 5V
+	 * baseline power profile transmitter can deliver.
+	 */
+	{ .addr = WI_PWR_OPTIONS, .mask = 0xff, .val = 0 },
+	{ .addr = DCIN_AICL_REF_SEL_CFG, .mask = 0xff, .val = 0x02 },
+	{ .addr = DCIN_AICL_OPTIONS_CFG, .mask = DCIN_AICL_ADC_EN_BIT, .val = 0 },
+	{ .addr = DCIN_CURRENT_LIMIT_CFG,
+	  .mask = DCIN_CURRENT_LIMIT_MASK,
+	  .val = 700000 / CURRENT_SCALE_FACTOR },
 };
 
 static int smb_init_hw(struct smb_chip *chip)
 {
 	int rc, i;
 
 	for (i = 0; i < ARRAY_SIZE(smb_init_seq); i++) {
 		dev_dbg(chip->dev, "%d: Writing 0x%02x to 0x%02x\n", i,
@@ -947,17 +1013,17 @@ static int smb_init_irq(struct smb_chip *chip, int *irq, const char *name,
 static int smb_probe(struct platform_device *pdev)
 {
 	struct power_supply_config supply_config = {};
 	struct power_supply_desc *desc;
 	struct smb_chip *chip;
 	unsigned int charge_enable;
 	unsigned int float_voltage_sel;
 	int float_voltage_uv;
-	int rc, irq;
+	int rc, irq, dcin_irq;
 
 	chip = devm_kzalloc_obj(&pdev->dev, *chip);
 	if (!chip)
 		return -ENOMEM;
 
 	chip->dev = &pdev->dev;
 	chip->name = pdev->name;
 
@@ -1006,16 +1072,22 @@ static int smb_probe(struct platform_device *pdev)
 		return -ENOMEM;
 	memcpy(desc, &smb_psy_desc, sizeof(smb_psy_desc));
 	desc->name =
 		devm_kasprintf(chip->dev, GFP_KERNEL, "%s-charger",
 			       (const char *)device_get_match_data(chip->dev));
 	if (!desc->name)
 		return -ENOMEM;
 
+	dcin_irq = platform_get_irq_byname_optional(pdev, "dcin-plugin");
+	if (dcin_irq < 0 && dcin_irq != -ENXIO)
+		return dev_err_probe(chip->dev, dcin_irq,
+				     "Couldn't get irq dcin-plugin\n");
+	chip->has_dcin = dcin_irq > 0;
+
 	chip->chg_psy =
 		devm_power_supply_register(chip->dev, desc, &supply_config);
 	if (IS_ERR(chip->chg_psy))
 		return dev_err_probe(chip->dev, PTR_ERR(chip->chg_psy),
 				     "failed to register power supply\n");
 
 	rc = power_supply_get_battery_info(chip->chg_psy, &chip->batt_info);
 	if (rc)
@@ -1084,16 +1156,27 @@ static int smb_probe(struct platform_device *pdev)
 		if (rc < 0)
 			return dev_err_probe(chip->dev, rc,
 					     "Couldn't request irq chg-state-change\n");
 	} else if (irq != -ENXIO) {
 		return dev_err_probe(chip->dev, irq,
 				     "Couldn't get irq chg-state-change\n");
 	}
 
+	/* Optional: not every device tree lists it */
+	if (chip->has_dcin) {
+		rc = devm_request_threaded_irq(chip->dev, dcin_irq, NULL,
+					       smb_handle_dcin_plugin,
+					       IRQF_ONESHOT, "dcin-plugin",
+					       chip);
+		if (rc < 0)
+			return dev_err_probe(chip->dev, rc,
+					     "Couldn't request irq dcin-plugin\n");
+	}
+
 	devm_device_init_wakeup(chip->dev);
 
 	rc = devm_pm_set_wake_irq(chip->dev, chip->cable_irq);
 	if (rc < 0)
 		return dev_err_probe(chip->dev, rc, "Couldn't set wake irq\n");
 
 	devm_remove_action(chip->dev, smb_restore_charge_enable, chip);
 

-- 
2.55.0

