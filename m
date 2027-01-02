From: cross-blip <logoxtaow@proton.me>
Date: Sat, 02 Jan 2027 21:10:48 +0300
Subject: [PATCH RFC 2/4] platform/x86: hp-wmi: Prepare OMEN v1 profiles for
 cTGP control
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270102-omen-rfc-v1-2-d615a97180f3@proton.me>
References: <20270102-omen-rfc-v1-0-d615a97180f3@proton.me>
In-Reply-To: <20270102-omen-rfc-v1-0-d615a97180f3@proton.me>
To: Hans de Goede <hansg@kernel.org>, 
 =?utf-8?q?Ilpo_J=C3=A4rvinen?= <ilpo.jarvinen@linux.intel.com>
Cc: platform-driver-x86@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798913477; l=6261;
 i=logoxtaow@proton.me; s=omen8a1a; h=from:subject:message-id;
 bh=ANQPPXRqDSCjO9cXRBbmTMeSB7FyHxU8wEmndCmziwk=;
 b=WRiUPk6i1wRZ+e6sEUq9pShy3gY1t6Bwgt4yL70FFiSt9gpol4ZeY8LmL/ahS+m0TagMI146t
 NUp1mVkOf+mDZj1TQnSDbGcaIZQDYSY5qO5rHrqiMSE7aRdfoGwjMCW
X-Developer-Key: i=logoxtaow@proton.me; a=ed25519;
 pk=IEZjTGVBJht+d7k1vbwGfrxEhdKeQjr8MPCEZSJtNZw=
X-Endpoint-Received: by B4 Relay for logoxtaow@proton.me/omen8a1a with auth_id=2100
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Some OMEN firmware needs a separate GPU operation together with the
v1 thermal mode. Store the corresponding mains adapter name in the
board parameters and select it once at init. Keep the Victus S fan
and thermal parameters independent.

For boards with this feature, check the full 128-byte method 3 reply
to GM28 and require policy v1. Check the GM1A acknowledgment and
reject legacy EC encodings before interpreting the selected profile.
Use the existing OMEN timer and flags path. Limit choices to balanced
and, when AC adapter support is enabled, performance. On 8A1A, the EC
reported balanced when sampled about a second after a successful
sysfs write requesting cool.

Retry the GM28 read once on -EIO. A single failed read at probe
would otherwise leave hp-wmi bound without a profile provider.
Keep malformed replies and unsupported versions fatal to setup.

Leave the feature unselected until the transition handling is ready.

OpenAI Codex drafted the C changes, commit message and tests.

Signed-off-by: cross-blip <logoxtaow@proton.me>
---
 drivers/platform/x86/hp/hp-wmi.c | 56 +++++++++++++++++++++++++++++++++++-----
 1 file changed, 50 insertions(+), 6 deletions(-)

diff --git a/drivers/platform/x86/hp/hp-wmi.c b/drivers/platform/x86/hp/hp-wmi.c
index f226186d8cce..853285ef01ca 100644
--- a/drivers/platform/x86/hp/hp-wmi.c
+++ b/drivers/platform/x86/hp/hp-wmi.c
@@ -175,6 +175,8 @@ struct hp_wmi_board_params {
 	 * must not be refreshed on power source changes.
 	 */
 	bool no_power_limit_reset;
+	/* ACPI mains supply for OMEN boards that require a separate cTGP switch. */
+	const char *omen_ctgp_supply;
 };
 
 static int hp_wmi_get_fan_speed_victus_s(int fan);
@@ -221,6 +223,7 @@ static const struct hp_wmi_board_params omen_v1_no_ec_board_params = {
 	.fan_profile		= &victus_s_fan_profile_params,
 };
 
+static const char *omen_ctgp_supply __ro_after_init;
 static const struct hp_wmi_board_params *active_board_params;
 
 static const struct thermal_profile_params *hp_wmi_thermal_profile(void)
@@ -1207,8 +1210,8 @@ static int omen_thermal_profile_set(int mode)
 	char buffer[2] = {-1, mode};
 	int ret;
 
-	ret = hp_wmi_perform_query(HPWMI_SET_PERFORMANCE_MODE, HPWMI_GM,
-				   &buffer, sizeof(buffer), 0);
+	ret = hp_wmi_query_internal(HPWMI_SET_PERFORMANCE_MODE, HPWMI_GM,
+				    buffer, sizeof(buffer), 0, !!omen_ctgp_supply);
 
 	if (ret)
 		return ret < 0 ? ret : -EINVAL;
@@ -1223,11 +1226,30 @@ static bool is_omen_thermal_profile(void)
 	if (!board_name)
 		return false;
 
-	return match_string(omen_thermal_profile_boards,
+	return omen_ctgp_supply ||
+	       match_string(omen_thermal_profile_boards,
 			    ARRAY_SIZE(omen_thermal_profile_boards),
 			    board_name) >= 0;
 }
 
+/*
+ * GM28 and GM21 use zero-filled requests. A single failed read can
+ * otherwise leave the system without a profile provider after probe.
+ */
+static int omen_8a1a_read(int query, void *buf, int insize, int outsize)
+{
+	int attempt, ret;
+
+	for (attempt = 0; attempt < 2; attempt++) {
+		memset(buf, 0, outsize);
+		ret = hp_wmi_query_internal(query, HPWMI_GM, buf, insize, outsize, true);
+		if (ret != -EIO)
+			break;
+	}
+
+	return ret;
+}
+
 static int omen_get_thermal_policy_version(void)
 {
 	unsigned char buffer[8] = { 0 };
@@ -1243,6 +1265,15 @@ static int omen_get_thermal_policy_version(void)
 			return 0;
 	}
 
+	if (omen_ctgp_supply) {
+		/* Method 3 wraps the design data in a 128-byte payload. */
+		u8 data[128];
+
+		ret = omen_8a1a_read(HPWMI_GET_SYSTEM_DESIGN_DATA, data,
+				     sizeof(buffer), sizeof(data));
+		return ret ? ret : data[3];
+	}
+
 	ret = hp_wmi_perform_query(HPWMI_GET_SYSTEM_DESIGN_DATA, HPWMI_GM,
 				   &buffer, sizeof(buffer), sizeof(buffer));
 
@@ -2083,6 +2114,12 @@ static int platform_profile_omen_get_ec(enum platform_profile_option *profile)
 	if (tp < 0)
 		return tp;
 
+	/* Never interpret a legacy EC value as a v1 performance request. */
+	if (omen_ctgp_supply && tp != HP_OMEN_V1_THERMAL_PROFILE_DEFAULT &&
+	    tp != HP_OMEN_V1_THERMAL_PROFILE_PERFORMANCE &&
+	    tp != HP_OMEN_V1_THERMAL_PROFILE_COOL)
+		return -EPROTO;
+
 	switch (tp) {
 	case HP_OMEN_V0_THERMAL_PROFILE_PERFORMANCE:
 	case HP_OMEN_V1_THERMAL_PROFILE_PERFORMANCE:
@@ -2131,7 +2168,8 @@ static bool has_omen_thermal_profile_ec_timer(void)
 	if (!board_name)
 		return false;
 
-	return match_string(omen_timed_thermal_profile_boards,
+	return omen_ctgp_supply ||
+	       match_string(omen_timed_thermal_profile_boards,
 			    ARRAY_SIZE(omen_timed_thermal_profile_boards),
 			    board_name) >= 0;
 }
@@ -2152,6 +2190,8 @@ static int platform_profile_omen_set_ec(enum platform_profile_option profile)
 	enum hp_thermal_profile_omen_flags flags = 0;
 
 	tp_version = omen_get_thermal_policy_version();
+	if (omen_ctgp_supply && tp_version != 1)
+		return tp_version < 0 ? tp_version : -EOPNOTSUPP;
 
 	if (tp_version < 0 || tp_version > 1)
 		return -EOPNOTSUPP;
@@ -2647,7 +2687,9 @@ static int platform_profile_victus_set(struct device *dev,
 static int hp_wmi_platform_profile_probe(void *drvdata, unsigned long *choices)
 {
 	if (is_omen_thermal_profile()) {
-		set_bit(PLATFORM_PROFILE_COOL, choices);
+		/* On 8A1A the EC reported balanced after a cool request. */
+		if (!omen_ctgp_supply)
+			set_bit(PLATFORM_PROFILE_COOL, choices);
 	} else if (is_victus_thermal_profile()) {
 		set_bit(PLATFORM_PROFILE_QUIET, choices);
 	} else if (is_victus_s_thermal_profile()) {
@@ -2659,7 +2701,8 @@ static int hp_wmi_platform_profile_probe(void *drvdata, unsigned long *choices)
 	}
 
 	set_bit(PLATFORM_PROFILE_BALANCED, choices);
-	set_bit(PLATFORM_PROFILE_PERFORMANCE, choices);
+	if (!omen_ctgp_supply || IS_ENABLED(CONFIG_ACPI_AC))
+		set_bit(PLATFORM_PROFILE_PERFORMANCE, choices);
 
 	return 0;
 }
@@ -3392,6 +3435,7 @@ static void __init setup_active_board_params(void)
 	id = dmi_first_match(hp_wmi_feature_boards);
 	if (id) {
 		active_board_params = id->driver_data;
+		omen_ctgp_supply = active_board_params->omen_ctgp_supply;
 		params = hp_wmi_thermal_profile();
 		if (!params)
 			return;

-- 
2.98.0

