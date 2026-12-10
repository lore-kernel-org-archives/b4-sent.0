From: Jaroslav Hejtmanek <hejtmanek.jaroslav@gmail.com>
Date: Thu, 10 Dec 2026 03:08:37 +0000
Subject: [PATCH] ACPI: battery: Report discharging when state is 0 with
 nonzero rate on battery
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261210-acpi-battery-discharging-v1-1-1ce102942f36@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQoCMQyF4asMWRuYVnThVcRF2yQ1LuqQVFGGu
 btVlx+896/gbMoOp2kF46e63ttA2E1QrqlVRqVhiHM8hhhmTGVRzKl3tjeS+lhZ1VZxfxDKIhQ
 lE4z7Yiz6+qXPl7/9kW9c+rcH2/YBLs6aYHwAAAA=
X-Change-ID: 20261210-acpi-battery-discharging-35fdbffd2fbd
To: "Rafael J. Wysocki" <rafael@kernel.org>, Len Brown <lenb@kernel.org>
Cc: linux-acpi@vger.kernel.org, 
 Jaroslav Hejtmanek <hejtmanek.jaroslav@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796872122; l=4258;
 i=hejtmanek.jaroslav@gmail.com; s=20261210; h=from:subject:message-id;
 bh=2Obtj2tFAg40MWKMzC1DGEqrVQZpm4Dhn1r98zcEYds=;
 b=d7uIZzWWkQUCzJ4RM00VFDl1/LiEOCrfgJJdvOShGjB9FKyqZjgAWtMnjy92RgltDuxpZMXGH
 q9uEhrlD+YoCcHdMgFRooMuCyYjeoNa/d2dBf/0vk6d/SA5CAw9tfSt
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
 drivers/acpi/battery.c | 35 ++++++++++++++++++++++++++++-------
 1 file changed, 28 insertions(+), 7 deletions(-)

diff --git a/drivers/acpi/battery.c b/drivers/acpi/battery.c
index 1db23627a..801c2ff2e 100644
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
@@ -244,12 +251,15 @@ static int acpi_battery_get_property(struct power_supply *psy,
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
@@ -319,10 +329,13 @@ static int acpi_battery_get_property(struct power_supply *psy,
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
@@ -338,6 +351,14 @@ static int acpi_battery_get_property(struct power_supply *psy,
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

