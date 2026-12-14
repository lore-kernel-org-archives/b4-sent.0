From: Jaroslav Hejtmanek <hejtmanek.jaroslav@gmail.com>
Date: Mon, 14 Dec 2026 11:20:36 +0000
Subject: [PATCH v2] ACPI: battery: Report discharging when state is 0 with
 nonzero rate on battery
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261214-acpi-battery-discharging-v2-1-92388f82a7cd@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/42NWw6CMBREt0LutzX0oiT65T4IH33clmvkkbYSC
 WHvFtyAma+TnJlZIVJginAvVgg0c+RxyICnAkynBk+CbWbAEmuJshTKTCy0SonCIizHbAXPgxf
 V1VntnEWnLeT6FMjx55hu2h/Ht36SSfvebnQc0xiW43uWu/fHzSxFjiFZ4u2Crqofvlf8Opuxh
 3bbti8BOan40gAAAA==
X-Change-ID: 20261210-acpi-battery-discharging-35fdbffd2fbd
To: "Rafael J. Wysocki" <rafael@kernel.org>, Len Brown <lenb@kernel.org>
Cc: linux-acpi@vger.kernel.org, 
 Jaroslav Hejtmanek <hejtmanek.jaroslav@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797247239; l=4998;
 i=hejtmanek.jaroslav@gmail.com; s=20261210; h=from:subject:message-id;
 bh=Nb+Q6hr2rGZ7+76q9Dtr8VRxSn/Um9+qeGspRGxgBRg=;
 b=nr6t1MtI8Nqzcf9qBZ7XLYICW4KhBjdZI/99YFdmRlkCbvmaKLLsNZJuL3bzza63GNW6tjMUB
 xz9L+7VT+NxDsSQyXEtTKl+k5lPNWxuRH2TeGF0smcm6sIBI3lGSZ1j
X-Developer-Key: i=hejtmanek.jaroslav@gmail.com; a=ed25519;
 pk=p5rgPvgeYNAAuw2frvX16o5zGFzK0FTdr5b0dpzabxs=
X-Endpoint-Received: by B4 Relay for hejtmanek.jaroslav@gmail.com/20261210 with auth_id=1819
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Some ASUS Vivobook systems (such as Vivobook 18 M1807HA and Vivobook 16
M1607KA) have EC firmware that intermittently clears the discharging flag
in _BST (returning battery->state == 0) every 1-2 seconds while running on
battery and actively discharging (rate_now > 0, AC adapter offline).

Because acpi_battery_get_property() falls through to FULL (at 100% charge)
or NOT_CHARGING (below 100%) when battery->state == 0, sysfs and UPower
flap between discharging and fully-charged/not-charging while unplugged.

Mirror the existing power_supply_is_system_supplied() cross-check used for
the inverse case (DISCHARGING with rate_now == 0 on AC): when _BST reports
no discharging/charging/charge-limiting state, !battery_ac_is_broken, and
rate_now is valid and nonzero, check power_supply_is_system_supplied()
after releasing battery->property_lock. If the system is on battery,
report POWER_SUPPLY_STATUS_DISCHARGING (and
POWER_SUPPLY_CAPACITY_LEVEL_NORMAL instead of FULL).

Closes: https://bugzilla.kernel.org/show_bug.cgi?id=222304
Signed-off-by: Jaroslav Hejtmanek <hejtmanek.jaroslav@gmail.com>
---
Changes in v2:
- Use acpi_battery_has_nonzero_rate() in the ACPI_BATTERY_STATE_CHARGING
  branch as well (suggested by Sashiko / Rafael).
- Link to v1: https://patch.msgid.link/20261210-acpi-battery-discharging-v1-1-1ce102942f36@gmail.com

To: "Rafael J. Wysocki" <rafael@kernel.org>
To: Len Brown <lenb@kernel.org>
Cc: linux-acpi@vger.kernel.org
---
 drivers/acpi/battery.c | 38 +++++++++++++++++++++++++++++---------
 1 file changed, 29 insertions(+), 9 deletions(-)

diff --git a/drivers/acpi/battery.c b/drivers/acpi/battery.c
index 1db23627a..8e569b386 100644
--- a/drivers/acpi/battery.c
+++ b/drivers/acpi/battery.c
@@ -192,12 +192,19 @@ static bool acpi_battery_is_degraded(struct acpi_battery *battery)
 		battery->full_charge_capacity < battery->design_capacity;
 }
 
+static bool acpi_battery_has_nonzero_rate(struct acpi_battery *battery)
+{
+	return battery->rate_now != ACPI_BATTERY_VALUE_UNKNOWN &&
+	       battery->rate_now > 0;
+}
+
 static int acpi_battery_get_property(struct power_supply *psy,
 				     enum power_supply_property psp,
 				     union power_supply_propval *val)
 {
 	int full_capacity = ACPI_BATTERY_VALUE_UNKNOWN, ret = 0;
 	struct acpi_battery *battery = to_acpi_battery(psy);
+	bool check_on_battery = false;
 
 	/* run battery update only if it is present */
 	if (!acpi_battery_present(battery)) {
@@ -237,19 +244,21 @@ static int acpi_battery_get_property(struct power_supply *psy,
 		else if (battery->state & ACPI_BATTERY_STATE_CHARGING)
 			/* Check the rate and capacity to validate the status. */
 			if (!acpi_battery_is_full(battery) ||
-			    (battery->rate_now != ACPI_BATTERY_VALUE_UNKNOWN &&
-			     battery->rate_now > 0)) {
+			    acpi_battery_has_nonzero_rate(battery)) {
 				val->intval = POWER_SUPPLY_STATUS_CHARGING;
 			} else {
 				/* Full and zero rate. */
 				val->intval = POWER_SUPPLY_STATUS_NOT_CHARGING;
 			}
-		else if (battery->state & ACPI_BATTERY_STATE_CHARGE_LIMITING)
-			val->intval = POWER_SUPPLY_STATUS_NOT_CHARGING;
-		else if (acpi_battery_is_charged(battery))
-			val->intval = POWER_SUPPLY_STATUS_FULL;
-		else
+		else if (battery->state & ACPI_BATTERY_STATE_CHARGE_LIMITING) {
 			val->intval = POWER_SUPPLY_STATUS_NOT_CHARGING;
+		} else {
+			val->intval = acpi_battery_is_charged(battery)
+				? POWER_SUPPLY_STATUS_FULL
+				: POWER_SUPPLY_STATUS_NOT_CHARGING;
+			check_on_battery = !battery_ac_is_broken &&
+					   acpi_battery_has_nonzero_rate(battery);
+		}
 		break;
 	case POWER_SUPPLY_PROP_PRESENT:
 		val->intval = acpi_battery_present(battery);
@@ -319,10 +328,13 @@ static int acpi_battery_get_property(struct power_supply *psy,
 		else if (test_bit(ACPI_BATTERY_ALARM_PRESENT, &battery->flags) &&
 			(battery->capacity_now <= battery->alarm))
 			val->intval = POWER_SUPPLY_CAPACITY_LEVEL_LOW;
-		else if (acpi_battery_is_charged(battery))
+		else if (acpi_battery_is_charged(battery)) {
 			val->intval = POWER_SUPPLY_CAPACITY_LEVEL_FULL;
-		else
+			check_on_battery = !battery_ac_is_broken &&
+					   acpi_battery_has_nonzero_rate(battery);
+		} else {
 			val->intval = POWER_SUPPLY_CAPACITY_LEVEL_NORMAL;
+		}
 		break;
 	case POWER_SUPPLY_PROP_MODEL_NAME:
 		val->strval = battery->model_number;
@@ -338,6 +350,14 @@ static int acpi_battery_get_property(struct power_supply *psy,
 	}
 
 	mutex_unlock(&battery->property_lock);
+
+	if (check_on_battery && !power_supply_is_system_supplied()) {
+		if (psp == POWER_SUPPLY_PROP_STATUS)
+			val->intval = POWER_SUPPLY_STATUS_DISCHARGING;
+		else
+			val->intval = POWER_SUPPLY_CAPACITY_LEVEL_NORMAL;
+	}
+
 	return ret;
 }
 

---
base-commit: 292ac9b693fa0ccb541abb54c60a8507507ce364
change-id: 20261210-acpi-battery-discharging-35fdbffd2fbd

Best regards,
--  
Jaroslav Hejtmanek <hejtmanek.jaroslav@gmail.com>

