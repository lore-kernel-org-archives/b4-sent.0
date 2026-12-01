From: Sean Seymour <sean@seanjseymour.com>
Date: Mon, 30 Nov 2026 16:06:51 -0800
Subject: [PATCH] HID: playstation: notify power supply core of battery
 changes
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261130-playstation-battery-uevent-v1-1-717657f5ea2b@seanjseymour.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQrCMBBG4auUWRvopLWoVxEXSfurIxJLZlosp
 Xc36vKDx1tJkQVKp2qljFlUXqmAdxX195BucDIUk699x9zUbnyGRS1Y6VwMZsiLmzAjmfP79oA
 jc4xNR2UwZlzl/ZufL3/rFB/o7XukbfsAYRuCBH4AAAA=
X-Change-ID: 20261130-playstation-battery-uevent-2548e911bb36
To: Roderick Colenbrander <roderick.colenbrander@sony.com>, 
 Jiri Kosina <jikos@kernel.org>, Benjamin Tissoires <bentiss@kernel.org>
Cc: linux-input@vger.kernel.org, Sean Seymour <sean@seanjseymour.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796083610; l=3344;
 i=sean@seanjseymour.com; s=20261130; h=from:subject:message-id;
 bh=pquaZTUSQVCr1r9M0IaiUipzDVIsre97wUxmd7MgbcU=;
 b=SjxDdS2krDAqIaiNVGC32OsY/M/QFiSLXvj2PKqUnW5uTobSvKEaBHgTS2G3Mo4xaGW0T0GZk
 a3YB6e6UhWGBkMgca/HTO2fAIpk5Gxz6xAJtI7JKo3nz1SffxmZ9708
X-Developer-Key: i=sean@seanjseymour.com; a=ed25519;
 pk=Zww8IpaE2XE0kOUb1f4zVy15BtbQXBafenxl6n8l7iE=
X-Endpoint-Received: by B4 Relay for sean@seanjseymour.com/20261130 with auth_id=1707
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The driver updates battery_status and battery_capacity from the input
report handler but never calls power_supply_changed(), so no uevent is
emitted when they change. Userspace such as UPower only notices on its
next poll, so plugging in or unplugging the charging cable of a
DualSense or DualShock 4 shows up in desktop environments late; up to
30 seconds in my testing with UPower's defaults.

Compare the new values with the cached ones under the lock and call
power_supply_changed() after dropping it when they differ.
power_supply_changed() does not sleep, so it can be called from the
raw_event path, as hid-logitech-hidpp already does. The capacity is
reported in 10% steps, so this does not generate frequent events.

The battery is always registered by the time reports are parsed: the
HID core does not deliver input reports to the driver until probe has
returned, and probe fails if the battery cannot be registered.

Tested with two DualSense controllers over Bluetooth, swapping a USB
charging cable between them: the uevent now arrives within a few
milliseconds of the status change. The DualShock 4 path is
compile-tested only.

The patch and this message were drafted with an AI coding assistant
(Claude) and reviewed, built and tested by me.

Signed-off-by: Sean Seymour <sean@seanjseymour.com>
---
 drivers/hid/hid-playstation.c | 28 ++++++++++++++++++++--------
 1 file changed, 20 insertions(+), 8 deletions(-)

diff --git a/drivers/hid/hid-playstation.c b/drivers/hid/hid-playstation.c
index 24e448076..09c9728ce 100644
--- a/drivers/hid/hid-playstation.c
+++ b/drivers/hid/hid-playstation.c
@@ -707,6 +707,24 @@ static int ps_battery_get_property(struct power_supply *psy,
 	return ret;
 }
 
+/* Cache the new battery state and notify the power supply core on change. */
+static void ps_device_set_battery(struct ps_device *dev, u8 capacity, int status)
+{
+	bool changed = false;
+
+	scoped_guard(spinlock_irqsave, &dev->lock) {
+		if (dev->battery_capacity != capacity ||
+		    dev->battery_status != status) {
+			dev->battery_capacity = capacity;
+			dev->battery_status = status;
+			changed = true;
+		}
+	}
+
+	if (changed)
+		power_supply_changed(dev->battery);
+}
+
 static int ps_device_register_battery(struct ps_device *dev)
 {
 	struct power_supply *battery;
@@ -1639,10 +1657,7 @@ static int dualsense_parse_report(struct ps_device *ps_dev, struct hid_report *r
 		battery_status = POWER_SUPPLY_STATUS_UNKNOWN;
 	}
 
-	scoped_guard(spinlock_irqsave, &ps_dev->lock) {
-		ps_dev->battery_capacity = battery_capacity;
-		ps_dev->battery_status = battery_status;
-	}
+	ps_device_set_battery(ps_dev, battery_capacity, battery_status);
 
 	return 0;
 }
@@ -2589,10 +2604,7 @@ static int dualshock4_parse_report(struct ps_device *ps_dev, struct hid_report *
 		battery_status = POWER_SUPPLY_STATUS_DISCHARGING;
 	}
 
-	scoped_guard(spinlock_irqsave, &ps_dev->lock) {
-		ps_dev->battery_capacity = battery_capacity;
-		ps_dev->battery_status = battery_status;
-	}
+	ps_device_set_battery(ps_dev, battery_capacity, battery_status);
 
 	return 0;
 }

---
base-commit: bb9d297a5b045256691b68ddd3aedd25595f527f
change-id: 20261130-playstation-battery-uevent-2548e911bb36

Best regards,
--  
Sean Seymour <sean@seanjseymour.com>

