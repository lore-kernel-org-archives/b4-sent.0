From: cross-blip <logoxtaow@proton.me>
Date: Sat, 02 Jan 2027 21:10:50 +0300
Subject: [PATCH RFC 4/4] platform/x86: hp-wmi: Enable OMEN profiles on 8A1A
 with BIOS F.23
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270102-omen-rfc-v1-4-d615a97180f3@proton.me>
References: <20270102-omen-rfc-v1-0-d615a97180f3@proton.me>
In-Reply-To: <20270102-omen-rfc-v1-0-d615a97180f3@proton.me>
To: Hans de Goede <hansg@kernel.org>, 
 =?utf-8?q?Ilpo_J=C3=A4rvinen?= <ilpo.jarvinen@linux.intel.com>
Cc: platform-driver-x86@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798913477; l=5903;
 i=logoxtaow@proton.me; s=omen8a1a; h=from:subject:message-id;
 bh=jwUIgoiN14+8Xd/yUNJwixvGOMiM4rS5nCjUm7+eGL0=;
 b=C0rVK844XdW0jXO73sjsoSas/B0Ve1lX3M5UFJlLbC50jH3ICeQsw3Gt3XJNvCxWrU8xktIMe
 gHLG4DD0J6LDJMIMnqGIj6woLNMKFw85yvaWAG4Eg9Sy/haJL4B0ZZs
X-Developer-Key: i=logoxtaow@proton.me; a=ed25519;
 pk=IEZjTGVBJht+d7k1vbwGfrxEhdKeQjr8MPCEZSJtNZw=
X-Endpoint-Received: by B4 Relay for logoxtaow@proton.me/omen8a1a with auth_id=2100
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

On the HP OMEN 17-ck1xxx the generic performance selection leaves
EC offset 0x95 at 0x30. The tested firmware needs the OMEN v1 mode,
timer handling and a separate cTGP operation. Match the exact board,
vendor, product and BIOS revision for which these are known.

Use the power supply notifier for ADP1. This covers late registration
of the ACPI adapter and filters out USB events. Reapply the profile
after hwmon setup and notifier registration to cover changes to EC
state or AC power during probe. Reapply it on resume as well.

On repeated power events skip programming only when the EC mode,
flags, timer and cTGP already match. Keep a previous preference
across a missing AC provider after verifying balanced hardware.

Stop the notifier before dropping the profile, and unwind the driver
if notifier registration fails.

OpenAI Codex drafted the C changes, commit message and tests.

Signed-off-by: cross-blip <logoxtaow@proton.me>
---
 drivers/platform/x86/hp/hp-wmi.c | 78 +++++++++++++++++++++++++++++++++++++---
 1 file changed, 74 insertions(+), 4 deletions(-)

diff --git a/drivers/platform/x86/hp/hp-wmi.c b/drivers/platform/x86/hp/hp-wmi.c
index d9a8227034fa..10a95bfcd8fb 100644
--- a/drivers/platform/x86/hp/hp-wmi.c
+++ b/drivers/platform/x86/hp/hp-wmi.c
@@ -223,6 +223,10 @@ static const struct hp_wmi_board_params omen_v1_no_ec_board_params = {
 	.fan_profile		= &victus_s_fan_profile_params,
 };
 
+static const struct hp_wmi_board_params omen_8a1a_board_params = {
+	.omen_ctgp_supply	= "ADP1",
+};
+
 static const char *omen_ctgp_supply __ro_after_init;
 static const struct hp_wmi_board_params *active_board_params;
 
@@ -301,6 +305,16 @@ static const struct dmi_system_id hp_wmi_feature_boards[] __initconst = {
 		.matches = { DMI_MATCH(DMI_BOARD_NAME, "8902") },
 		.driver_data = (void *)&omen_v1_legacy_board_params,
 	},
+	{
+		/* Only this firmware has been checked for the EC layout and GM22. */
+		.matches = {
+			DMI_EXACT_MATCH(DMI_BOARD_NAME, "8A1A"),
+			DMI_EXACT_MATCH(DMI_SYS_VENDOR, "HP"),
+			DMI_EXACT_MATCH(DMI_PRODUCT_NAME, "OMEN by HP Laptop 17-ck1xxx"),
+			DMI_EXACT_MATCH(DMI_BIOS_VERSION, "F.23"),
+		},
+		.driver_data = (void *)&omen_8a1a_board_params,
+	},
 	{
 		.matches = { DMI_MATCH(DMI_BOARD_NAME, "8A3D") },
 		.driver_data = (void *)&victus_s_ec_board_params,
@@ -2425,6 +2439,32 @@ static int omen_8a1a_apply(enum platform_profile_option requested, enum omen_pro
 	}
 }
 
+/* Never notify from the profile core's setter, which already holds its lock. */
+static int omen_8a1a_reapply(enum omen_profile_action action)
+{
+	enum platform_profile_option previous;
+	struct device *dev;
+	bool unknown;
+	int ret;
+
+	scoped_guard(mutex, &active_platform_profile_lock) {
+		dev = platform_profile_device;
+		if (IS_ERR_OR_NULL(dev))
+			return -ENODEV;
+
+		previous = active_platform_profile;
+		unknown = omen_8a1a_state_unknown;
+		ret = omen_8a1a_apply(previous, action);
+		if (ret && ret != -ENODEV)
+			pr_warn_ratelimited("8A1A profile reapply failed (%d)\n", ret);
+		if (omen_8a1a_state_unknown || (!unknown && previous == active_platform_profile))
+			return ret;
+	}
+
+	platform_profile_notify(dev);
+	return ret;
+}
+
 /* The profile core cannot notify on a failed store while holding its lock. */
 static void omen_8a1a_notify(struct work_struct *work)
 {
@@ -2937,6 +2977,18 @@ static int hp_wmi_platform_profile_probe(void *drvdata, unsigned long *choices)
 	return 0;
 }
 
+/* The power supply core also reports a newly registered adapter. */
+static int omen_8a1a_supply_event(struct notifier_block *nb, unsigned long event, void *data)
+{
+	struct power_supply *psy = data;
+
+	if (event != PSY_EVENT_PROP_CHANGED || psy->desc->type != POWER_SUPPLY_TYPE_MAINS ||
+	    strcmp(psy->desc->name, omen_ctgp_supply))
+		return NOTIFY_DONE;
+
+	return omen_8a1a_reapply(OMEN_SUPPLY_CHANGE) ? NOTIFY_DONE : NOTIFY_OK;
+}
+
 static int omen_powersource_event(struct notifier_block *nb,
 				  unsigned long value,
 				  void *data)
@@ -3321,8 +3373,10 @@ static int hp_wmi_resume_handler(struct device *device)
 				  hp_wmi_get_sw_state(HPWMI_WWAN),
 				  hp_wmi_get_hw_state(HPWMI_WWAN));
 
-	if (!IS_ERR_OR_NULL(platform_profile_device) &&
-	    hp_wmi_thermal_profile_restore_on_resume()) {
+	if (omen_ctgp_supply) {
+		omen_8a1a_reapply(OMEN_RESTORE);
+	} else if (!IS_ERR_OR_NULL(platform_profile_device) &&
+		   hp_wmi_thermal_profile_restore_on_resume()) {
 		int err;
 
 		guard(mutex)(&active_platform_profile_lock);
@@ -3756,7 +3810,19 @@ static int __init hp_wmi_init(void)
 			goto err_unregister_device;
 	}
 
-	if (is_omen_thermal_profile() || is_victus_thermal_profile()) {
+	if (omen_ctgp_supply) {
+		if (!platform_profile_device)
+			return 0;
+
+		platform_power_source_nb.notifier_call = omen_8a1a_supply_event;
+		err = power_supply_reg_notifier(&platform_power_source_nb);
+		if (err) {
+			platform_driver_unregister(&hp_wmi_driver);
+			goto err_unregister_device;
+		}
+		/* Recheck after hwmon setup and any AC changes during probe. */
+		omen_8a1a_reapply(OMEN_RESTORE);
+	} else if (is_omen_thermal_profile() || is_victus_thermal_profile()) {
 		err = omen_register_powersource_event_handler();
 		if (err)
 			goto err_unregister_device;
@@ -3780,8 +3846,12 @@ module_init(hp_wmi_init);
 
 static void __exit hp_wmi_exit(void)
 {
-	if (is_omen_thermal_profile() || is_victus_thermal_profile())
+	if (omen_ctgp_supply) {
+		if (platform_profile_device)
+			power_supply_unreg_notifier(&platform_power_source_nb);
+	} else if (is_omen_thermal_profile() || is_victus_thermal_profile()) {
 		omen_unregister_powersource_event_handler();
+	}
 
 	if (is_victus_s_thermal_profile())
 		victus_s_unregister_powersource_event_handler();

-- 
2.98.0

