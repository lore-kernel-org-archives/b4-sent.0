From: Jaroslav Hejtmanek <hejtmanek.jaroslav@gmail.com>
Date: Thu, 10 Dec 2026 12:30:32 +0000
Subject: [PATCH] platform/x86: asus-wmi: support Vivobook full-speed fan
 via pwm1_enable
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261210-asus-wmi-vivo-fullspeed-v1-1-e637b66da9ee@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMyw6CMBBG4Vchs3YS2kQivopx0cuPjkEgHVpNC
 O9u1eW3OGcjRRIonZuNEoqozFOFOTQU7m66gSVWk21tZ6xp2WlWfj2Fi5SZhzyOugCR48kH1wf
 foztSrZeEQd6/8+X6t2b/QFi/O9r3D/I422N7AAAA
X-Change-ID: 20261210-asus-wmi-vivo-fullspeed-d8bca9cb9e65
To: Corentin Chary <corentin.chary@gmail.com>, 
 "Luke D. Jones" <luke@ljones.dev>, Denis Benato <denis.benato@linux.dev>, 
 Ahmed Yaseen <yaseen@ghoul.dev>, Hans de Goede <hansg@kernel.org>, 
 =?utf-8?q?Ilpo_J=C3=A4rvinen?= <ilpo.jarvinen@linux.intel.com>
Cc: platform-driver-x86@vger.kernel.org, 
 Jaroslav Hejtmanek <hejtmanek.jaroslav@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796905834; l=4201;
 i=hejtmanek.jaroslav@gmail.com; s=20261210; h=from:subject:message-id;
 bh=+7TMQPAncLs7LO4Bag8WHMhSbjr+ItaLeNvAP18M4kc=;
 b=VnS/hEyBdTBpCEJkhiIFVmaRIARnK3mZY3A8DL/5frm3NYYjjYhzHGSDDPpyfNZ9b9r/qFQqg
 TgBGXCV8YyND2bOw2p92rY+ca4Y7B+Mcy2FL+9lnwTE4/tmYkfwCF9r
X-Developer-Key: i=hejtmanek.jaroslav@gmail.com; a=ed25519;
 pk=p5rgPvgeYNAAuw2frvX16o5zGFzK0FTdr5b0dpzabxs=
X-Endpoint-Received: by B4 Relay for hejtmanek.jaroslav@gmail.com/20261210 with auth_id=1819
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

On ASUS Vivobook 18 M1807HA, DSTS(0x00110013) reports CPU_FAN_CTRL as
present so fan_type is FAN_TYPE_SPEC83 and hwmon exposes pwm1_enable,
but DEVS(0x00110013) returns ASUS_WMI_UNSUPPORTED_METHOD (-ENODEV) for
both FULLSPEED (0) and AUTO (2) writes.

Meanwhile, the Vivobook throttle thermal policy device (0x00110019)
accepts a fourth mode 3 ("Full-Speed") in addition to 0/1/2:
DEVS(0x00110019, 3) succeeds, DSTS(0x00110019) latches 0x03
(0x2a070003), and fan1_input ramps past both the balanced (3600 RPM)
and performance (4200 RPM) ceilings to 4900+ RPM.

In pwm1_enable_store(), when DEVS(CPU_FAN_CTRL) returns -ENODEV on a
machine using THROTTLE_THERMAL_POLICY_VIVO, fall back to:
- writing mode 3 and verifying the low byte via DSTS read-back for
  ASUS_FAN_CTRL_FULLSPEED (0), protecting older Vivobooks that ignore
  or coerce mode 3;
- re-applying throttle_thermal_policy_write() to restore the active
  platform_profile mode for ASUS_FAN_CTRL_AUTO (2).

Reset the cached fan_pwm_mode from FULLSPEED back to AUTO whenever
throttle_thermal_policy_write() runs so platform_profile switches stay
in sync. Existing ROG and Vivobook machines with working CPU_FAN_CTRL
writes keep the exact previous path unchanged.

Signed-off-by: Jaroslav Hejtmanek <hejtmanek.jaroslav@gmail.com>
---
 drivers/platform/x86/asus-wmi.c | 52 +++++++++++++++++++++++++++++++++++++----
 1 file changed, 47 insertions(+), 5 deletions(-)

diff --git a/drivers/platform/x86/asus-wmi.c b/drivers/platform/x86/asus-wmi.c
index b33ebdb21..79a4fb27d 100644
--- a/drivers/platform/x86/asus-wmi.c
+++ b/drivers/platform/x86/asus-wmi.c
@@ -102,6 +102,7 @@ module_param(fnlock_default, bool, 0444);
 #define ASUS_THROTTLE_THERMAL_POLICY_DEFAULT_VIVO	0
 #define ASUS_THROTTLE_THERMAL_POLICY_SILENT_VIVO	1
 #define ASUS_THROTTLE_THERMAL_POLICY_OVERBOOST_VIVO	2
+#define ASUS_THROTTLE_THERMAL_POLICY_FULLSPEED_VIVO	3
 
 #define PLATFORM_PROFILE_MAX 2
 
@@ -3144,6 +3145,34 @@ static ssize_t pwm1_enable_show(struct device *dev,
 	return sysfs_emit(buf, "%d\n", asus->fan_pwm_mode);
 }
 
+static int throttle_thermal_policy_write(struct asus_wmi *asus);
+
+static int vivo_fullspeed_write(struct asus_wmi *asus)
+{
+	u32 result;
+	int err;
+
+	/*
+	 * Vivobook firmware returns 0 rather than 1, so ignore retval as in
+	 * throttle_thermal_policy_write() and verify via DSTS read-back.
+	 */
+	err = asus_wmi_set_devstate(asus->throttle_thermal_policy_dev,
+				    ASUS_THROTTLE_THERMAL_POLICY_FULLSPEED_VIVO,
+				    NULL);
+	if (err)
+		return err;
+
+	err = asus_wmi_get_devstate(asus, asus->throttle_thermal_policy_dev,
+				    &result);
+	if (err)
+		return err;
+
+	if ((result & 0xff) != ASUS_THROTTLE_THERMAL_POLICY_FULLSPEED_VIVO)
+		return -EIO;
+
+	return 0;
+}
+
 static ssize_t pwm1_enable_store(struct device *dev,
 						  struct device_attribute *attr,
 						  const char *buf, size_t count)
@@ -3173,11 +3202,21 @@ static ssize_t pwm1_enable_store(struct device *dev,
 
 		ret = asus_wmi_set_devstate(ASUS_WMI_DEVID_CPU_FAN_CTRL,
 					    value, &retval);
-		if (ret)
-			return ret;
-
-		if (retval != 1)
-			return -EIO;
+		if (ret == -ENODEV &&
+		    asus->throttle_thermal_policy_dev ==
+		    ASUS_WMI_DEVID_THROTTLE_THERMAL_POLICY_VIVO) {
+			if (state == ASUS_FAN_CTRL_FULLSPEED)
+				ret = vivo_fullspeed_write(asus);
+			else
+				ret = throttle_thermal_policy_write(asus);
+			if (ret)
+				return ret;
+		} else {
+			if (ret)
+				return ret;
+			if (retval != 1)
+				return -EIO;
+		}
 	} else if (asus->fan_type == FAN_TYPE_AGFN) {
 		switch (state) {
 		case ASUS_FAN_CTRL_MANUAL:
@@ -4195,6 +4234,9 @@ static int throttle_thermal_policy_write(struct asus_wmi *asus)
 	if (asus->mid_fan_curve_available)
 		asus->custom_fan_curves[FAN_CURVE_DEV_MID].enabled = false;
 
+	if (asus->fan_pwm_mode == ASUS_FAN_CTRL_FULLSPEED)
+		asus->fan_pwm_mode = ASUS_FAN_CTRL_AUTO;
+
 	return 0;
 }
 

---
base-commit: 292ac9b693fa0ccb541abb54c60a8507507ce364
change-id: 20261210-asus-wmi-vivo-fullspeed-d8bca9cb9e65

Best regards,
--  
Jaroslav Hejtmanek <hejtmanek.jaroslav@gmail.com>

