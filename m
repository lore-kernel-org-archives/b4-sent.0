From: cross-blip <logoxtaow@proton.me>
Date: Sat, 02 Jan 2027 21:10:49 +0300
Subject: [PATCH RFC 3/4] platform/x86: hp-wmi: Verify OMEN profile and cTGP
 transitions
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270102-omen-rfc-v1-3-d615a97180f3@proton.me>
References: <20270102-omen-rfc-v1-0-d615a97180f3@proton.me>
In-Reply-To: <20270102-omen-rfc-v1-0-d615a97180f3@proton.me>
To: Hans de Goede <hansg@kernel.org>, 
 =?utf-8?q?Ilpo_J=C3=A4rvinen?= <ilpo.jarvinen@linux.intel.com>
Cc: platform-driver-x86@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798913477; l=11089;
 i=logoxtaow@proton.me; s=omen8a1a; h=from:subject:message-id;
 bh=/L73hMBgk/hEHTIp0WoR1RjpGiOIDZi6oqMRi6M4Ts4=;
 b=Zpnx5B5PyoP/GuDEkKqIkPKp5serSLsOowxyTnfsbxA7pF+OR7rEE5OqLw8f/QtVKRznuJ/VX
 ZIMrk7/a1rhAxw3Ima7tt+hdq1w8KiMJDw8WGbaZLj19GizU3rWYnEX
X-Developer-Key: i=logoxtaow@proton.me; a=ed25519;
 pk=IEZjTGVBJht+d7k1vbwGfrxEhdKeQjr8MPCEZSJtNZw=
X-Endpoint-Received: by B4 Relay for logoxtaow@proton.me/omen8a1a with auth_id=2100
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

On 8A1A, setting the OMEN thermal mode alone does not reliably set
the configurable GPU power permission. Manage both together through
platform_profile.

Read the GPU state with GM21 and write GM22 only on a change. Preserve
PPAB and the D-state nibble. A zero temperature byte skips the GPSV
write on F.23. Check all four bytes after the write.

Require the board's named mains adapter. A matching name alone
does not guarantee the supply is a mains adapter. Check AC power
before selecting performance, before enabling cTGP and again at
completion. On battery apply balanced and retain the AC preference.
Reject new performance requests if the adapter cannot be read.
Retry GM21 once on -EIO to avoid losing the provider at probe.
Never use a malformed GPU response to form a write.

Attempt a verified return to balanced on failure. Try the EC
transition even if disabling cTGP fails. When both steps succeed,
check cTGP again after GM1A. Report an error from the getter if
recovery fails. Defer notifications for failed stores to avoid taking
the profile core lock recursively. Drain the work before removing
the device and use the same recovery path on teardown.

OpenAI Codex drafted the C changes, commit message and tests.

Signed-off-by: cross-blip <logoxtaow@proton.me>
---
 drivers/platform/x86/hp/hp-wmi.c | 270 ++++++++++++++++++++++++++++++++++++++-
 1 file changed, 268 insertions(+), 2 deletions(-)

diff --git a/drivers/platform/x86/hp/hp-wmi.c b/drivers/platform/x86/hp/hp-wmi.c
index 853285ef01ca..d9a8227034fa 100644
--- a/drivers/platform/x86/hp/hp-wmi.c
+++ b/drivers/platform/x86/hp/hp-wmi.c
@@ -2140,6 +2140,8 @@ static int platform_profile_omen_get_ec(enum platform_profile_option *profile)
 	return 0;
 }
 
+static bool omen_8a1a_state_unknown;
+
 static int platform_profile_omen_get(struct device *dev,
 				     enum platform_profile_option *profile)
 {
@@ -2156,6 +2158,8 @@ static int platform_profile_omen_get(struct device *dev,
 	 * See also omen_powersource_event.
 	 */
 	guard(mutex)(&active_platform_profile_lock);
+	if (omen_8a1a_state_unknown)
+		return -EIO;
 	*profile = active_platform_profile;
 
 	return 0;
@@ -2240,6 +2244,220 @@ static int platform_profile_omen_set_ec(enum platform_profile_option profile)
 	return 0;
 }
 
+/* Ignore unrelated sources such as USB power supplies. */
+static int omen_8a1a_ac_online(void)
+{
+	union power_supply_propval val;
+	struct power_supply *ac;
+	int ret;
+
+	ac = power_supply_get_by_name(omen_ctgp_supply);
+	if (!ac)
+		return -ENODEV;
+	if (ac->desc->type != POWER_SUPPLY_TYPE_MAINS) {
+		power_supply_put(ac);
+		return -ENODEV;
+	}
+
+	ret = power_supply_get_property(ac, POWER_SUPPLY_PROP_ONLINE, &val);
+	power_supply_put(ac);
+	/* ACPI can also report -ENODEV for a transient _PSR failure. */
+	if (ret)
+		return ret < 0 && ret != -ENODEV ? ret : -EIO;
+	return val.intval == 0 || val.intval == 1 ? val.intval : -EIO;
+}
+
+static int omen_8a1a_read_gpu(struct victus_gpu_power_modes *mode)
+{
+	int ret;
+
+	ret = omen_8a1a_read(HPWMI_GET_GPU_THERMAL_MODES_QUERY, mode,
+			     sizeof(*mode), sizeof(*mode));
+	if (ret)
+		return ret;
+
+	/* GM21 returns ECDO & 0x0f. GM22 combines it with the NVDO opcode. */
+	if (mode->ctgp_enable > 1 || mode->ppab_enable > 1 || mode->dstate > 0x0f)
+		return -EPROTO;
+
+	return 0;
+}
+
+/* GM1A selects the EC thermal mode. Use GM22 for cTGP. */
+static int omen_8a1a_ctgp(bool enable, int *ac)
+{
+	struct victus_gpu_power_modes expected, mode;
+	int ret;
+
+	ret = omen_8a1a_read_gpu(&mode);
+	if (ret || mode.ctgp_enable == enable)
+		return ret;
+
+	if (enable) {
+		*ac = omen_8a1a_ac_online();
+		if (*ac != 1)
+			return -EAGAIN;
+	}
+
+	mode.ctgp_enable = enable;
+	expected = mode;
+	/* GM22 skips the GPSV write and its notification for a zero byte. */
+	mode.gpu_slowdown_temp = 0;
+	ret = hp_wmi_query_internal(HPWMI_SET_GPU_THERMAL_MODES_QUERY, HPWMI_GM,
+				    &mode, sizeof(mode), 0, true);
+	if (ret)
+		return ret;
+
+	ret = omen_8a1a_read_gpu(&mode);
+	if (ret)
+		return ret;
+
+	return memcmp(&mode, &expected, sizeof(mode)) ? -EIO : 0;
+}
+
+/* Check the EC independently of the user-selected platform profile. */
+static int omen_8a1a_verify(enum platform_profile_option profile)
+{
+	enum platform_profile_option actual;
+	u8 flags, timer, expected = 0;
+	int ret;
+
+	if (profile == PLATFORM_PROFILE_PERFORMANCE)
+		expected = HP_OMEN_EC_FLAGS_NOTIMER | HP_OMEN_EC_FLAGS_TURBO;
+
+	ret = platform_profile_omen_get_ec(&actual);
+	if (ret || actual != profile)
+		return ret ?: -EIO;
+	ret = ec_read(HP_OMEN_EC_THERMAL_PROFILE_FLAGS_OFFSET, &flags);
+	if (ret || flags != expected)
+		return ret ?: -EIO;
+	ret = ec_read(HP_OMEN_EC_THERMAL_PROFILE_TIMER_OFFSET, &timer);
+	if (ret || timer)
+		return ret ?: -EIO;
+	return 0;
+}
+
+/*
+ * A source event may repeat an unchanged state. Only skip the writes
+ * after checking the mode, timer, flags and cTGP independently.
+ */
+static int omen_8a1a_program(enum platform_profile_option profile, int *ac, bool check)
+{
+	bool enable = profile == PLATFORM_PROFILE_PERFORMANCE;
+	struct victus_gpu_power_modes mode;
+	int gpu = 0, ret;
+
+	if (check && !omen_8a1a_verify(profile)) {
+		ret = omen_8a1a_read_gpu(&mode);
+		if (ret)
+			return ret;
+		if (mode.ctgp_enable == enable)
+			goto confirm;
+	}
+
+	/* Try balanced even if cTGP disable fails. Recheck cTGP on success. */
+	if (!enable)
+		gpu = omen_8a1a_ctgp(false, NULL);
+	ret = platform_profile_omen_set_ec(profile);
+	if (gpu || ret)
+		return gpu ?: ret;
+
+	if (enable) {
+		ret = omen_8a1a_verify(profile);
+		if (ret)
+			return ret;
+	}
+	ret = omen_8a1a_ctgp(enable, ac);
+	if (ret)
+		return ret;
+
+confirm:
+	if (enable) {
+		*ac = omen_8a1a_ac_online();
+		if (*ac != 1)
+			return -EAGAIN;
+	}
+	return omen_8a1a_verify(profile);
+}
+
+enum omen_profile_action {
+	OMEN_PROBE,
+	OMEN_STORE,
+	OMEN_RESTORE,
+	OMEN_SUPPLY_CHANGE,
+};
+
+/* Caller holds active_platform_profile_lock or is probing. */
+static int omen_8a1a_apply(enum platform_profile_option requested, enum omen_profile_action action)
+{
+	bool check = action == OMEN_SUPPLY_CHANGE && !omen_8a1a_state_unknown;
+	bool retry = action != OMEN_STORE;
+	int ac, ret, fallback;
+
+	if (requested != PLATFORM_PROFILE_BALANCED &&
+	    (requested != PLATFORM_PROFILE_PERFORMANCE || !IS_ENABLED(CONFIG_ACPI_AC)))
+		return -EOPNOTSUPP;
+
+	for (;;) {
+		ac = requested == PLATFORM_PROFILE_PERFORMANCE ? omen_8a1a_ac_online() : 0;
+		ret = omen_8a1a_program(ac == 1 ? requested : PLATFORM_PROFILE_BALANCED,
+					&ac, check && ac >= 0);
+		if (ret) {
+			fallback = omen_8a1a_program(PLATFORM_PROFILE_BALANCED, NULL, false);
+			omen_8a1a_state_unknown = fallback != 0;
+			if (fallback)
+				pr_warn_ratelimited("8A1A failed to balance (%d)\n", fallback);
+			/* A verified second attempt satisfies a balanced request. */
+			if (fallback || ac == 1) {
+				active_platform_profile = PLATFORM_PROFILE_BALANCED;
+				return ret;
+			}
+		}
+		omen_8a1a_state_unknown = false;
+
+		/* Only retry a previous request after a verified rollback. */
+		if (ac >= 0)
+			return 0;
+		/* Keep the AC preference until the adapter is registered. */
+		if (!retry || ac == -ENODEV)
+			return action == OMEN_PROBE ? 0 : ac;
+		retry = false;
+	}
+}
+
+/* The profile core cannot notify on a failed store while holding its lock. */
+static void omen_8a1a_notify(struct work_struct *work)
+{
+	struct device *dev;
+
+	scoped_guard(mutex, &active_platform_profile_lock) {
+		dev = platform_profile_device;
+		if (!dev || omen_8a1a_state_unknown)
+			return;
+	}
+
+	platform_profile_notify(dev);
+}
+
+static DECLARE_WORK(omen_8a1a_notify_work, omen_8a1a_notify);
+
+static void omen_8a1a_cleanup(void *unused)
+{
+	struct device *dev;
+
+	/* Stop new stores before draining notifications and dropping the device. */
+	scoped_guard(mutex, &active_platform_profile_lock) {
+		dev = platform_profile_device;
+		platform_profile_device = NULL;
+	}
+	cancel_work_sync(&omen_8a1a_notify_work);
+	if (dev)
+		platform_profile_remove(dev);
+
+	guard(mutex)(&active_platform_profile_lock);
+	omen_8a1a_apply(PLATFORM_PROFILE_BALANCED, OMEN_RESTORE);
+}
+
 static int platform_profile_omen_set(struct device *dev,
 				     enum platform_profile_option profile)
 {
@@ -2247,7 +2465,19 @@ static int platform_profile_omen_set(struct device *dev,
 
 	guard(mutex)(&active_platform_profile_lock);
 
-	err = platform_profile_omen_set_ec(profile);
+	if (omen_ctgp_supply) {
+		enum platform_profile_option old = active_platform_profile;
+		bool unknown = omen_8a1a_state_unknown;
+
+		if (!platform_profile_device)
+			return -ENODEV;
+
+		err = omen_8a1a_apply(profile, OMEN_STORE);
+		if (err && !omen_8a1a_state_unknown && (unknown || old != active_platform_profile))
+			schedule_work(&omen_8a1a_notify_work);
+	} else {
+		err = platform_profile_omen_set_ec(profile);
+	}
 	if (err < 0)
 		return err;
 
@@ -2873,6 +3103,37 @@ static const struct platform_profile_ops hp_wmi_platform_profile_ops = {
 	.profile_set = hp_wmi_platform_profile_set,
 };
 
+static int omen_8a1a_setup(struct platform_device *device)
+{
+	struct device *dev;
+	int ret;
+
+	ret = omen_get_thermal_policy_version();
+	if (ret != 1)
+		return ret < 0 ? ret : -EOPNOTSUPP;
+
+	if (active_platform_profile == PLATFORM_PROFILE_COOL || !IS_ENABLED(CONFIG_ACPI_AC))
+		active_platform_profile = PLATFORM_PROFILE_BALANCED;
+
+	ret = omen_8a1a_apply(active_platform_profile, OMEN_PROBE);
+	if (ret) {
+		if (omen_8a1a_state_unknown)
+			omen_8a1a_cleanup(NULL);
+		return ret;
+	}
+
+	dev = platform_profile_register(&device->dev, "hp-wmi", NULL, &platform_profile_omen_ops);
+	if (IS_ERR(dev)) {
+		omen_8a1a_cleanup(NULL);
+		return PTR_ERR(dev);
+	}
+
+	scoped_guard(mutex, &active_platform_profile_lock)
+		platform_profile_device = dev;
+
+	return devm_add_action_or_reset(&device->dev, omen_8a1a_cleanup, NULL);
+}
+
 static int thermal_profile_setup(struct platform_device *device)
 {
 	const struct platform_profile_ops *ops;
@@ -2888,6 +3149,9 @@ static int thermal_profile_setup(struct platform_device *device)
 		 * call thermal profile write command to ensure that the
 		 * firmware correctly sets the OEM variables
 		 */
+		if (omen_ctgp_supply)
+			return omen_8a1a_setup(device);
+
 		err = platform_profile_omen_set_ec(active_platform_profile);
 		if (err < 0)
 			return err;
@@ -2984,7 +3248,9 @@ static int __init hp_wmi_bios_setup(struct platform_device *device)
 			hp_wmi_rfkill2_setup(device);
 	}
 
-	thermal_profile_setup(device);
+	err = thermal_profile_setup(device);
+	if (err && omen_ctgp_supply)
+		dev_warn(&device->dev, "Platform profile setup failed (%d)\n", err);
 
 	err = hp_wmi_hwmon_init();
 

-- 
2.98.0

