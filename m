From: Chanwoo Park <pcw1658@gmail.com>
Date: Fri, 01 Jan 2027 00:22:19 +0900
Subject: [PATCH] HID: pulsar: return static power_supply properties before
 USB EP0 transfer
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270101-hid-pulsar-static-props-v1-1-bf5ab806bbc8@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMwQqDMAyA4VeRnA20HSrsVYaH2GYzMrQkdQzEd
 1+3Hb/D/x9grMIG1+YA5ZeYbGuFbxuIM60PRknVEFwYnHceZ0mY96eRohUqEjHrlg0vHYXQD6l
 jmqDWWfku79/5Nv5t+7RwLN8dnOcHHNArhnsAAAA=
X-Change-ID: 20270101-hid-pulsar-static-props-35a2267d5eab
To: Nikolas Koesling <nikolas@koesling.info>, 
 Jiri Kosina <jikos@kernel.org>, Benjamin Tissoires <bentiss@kernel.org>
Cc: linux-input@vger.kernel.org, Chanwoo Park <pcw1658@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798730538; l=2016;
 i=pcw1658@gmail.com; s=20261231; h=from:subject:message-id;
 bh=F4oMauw29H7SkZc6vv+FlOmI9dOQkqZ0gGHzM0BrkS0=;
 b=8b04Epe7MArkD33PTfIQKJKFrjFh0DMgxpS78rB8EprJxl0hPSw2C5pXXlylE/3QHEOvrfXPs
 WvY3B6aKlPqAlnbx/Up0FAfe/4V0Lz5DprH02/EeRX86Pzk4nH9Yeyg
X-Developer-Key: i=pcw1658@gmail.com; a=ed25519;
 pk=nhPk1g8Olo1Anc9sKGQp99ThZKX06Z4+sUzzZslmvmU=
X-Endpoint-Received: by B4 Relay for pcw1658@gmail.com/20261231 with auth_id=2066
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

battery_get_property() currently invokes read_power() (which performs a
synchronous USB control transfer) and acquires lock_bat before inspecting
which property was requested.

POWER_SUPPLY_PROP_ONLINE, POWER_SUPPLY_PROP_SCOPE, and
POWER_SUPPLY_PROP_MODEL_NAME are immutable once the device is probed and do
not depend on live battery telemetry. Returning them before read_power()
eliminates unnecessary USB EP0 traffic whenever userspace (e.g. UPower or
sysfs polling) enumerates battery attributes.

Tested on Linux 7.4 with a Pulsar wireless mouse.

Signed-off-by: Chanwoo Park <pcw1658@gmail.com>
---
 drivers/hid/hid-pulsar.c | 23 ++++++++++++++---------
 1 file changed, 14 insertions(+), 9 deletions(-)

diff --git a/drivers/hid/hid-pulsar.c b/drivers/hid/hid-pulsar.c
index aaacc0550..06559a1d7 100644
--- a/drivers/hid/hid-pulsar.c
+++ b/drivers/hid/hid-pulsar.c
@@ -366,6 +366,20 @@ static int battery_get_property(struct power_supply *psy,
 
 	drvdata = power_supply_get_drvdata(psy);
 
+	switch (psp) {
+	case POWER_SUPPLY_PROP_ONLINE:
+		val->intval = 1;
+		return 0;
+	case POWER_SUPPLY_PROP_SCOPE:
+		val->intval = POWER_SUPPLY_SCOPE_DEVICE;
+		return 0;
+	case POWER_SUPPLY_PROP_MODEL_NAME:
+		val->strval = drvdata->battery.model;
+		return 0;
+	default:
+		break;
+	}
+
 	ret = read_power(drvdata);
 	if (ret)
 		return ret;
@@ -392,15 +406,6 @@ static int battery_get_property(struct power_supply *psy,
 	case POWER_SUPPLY_PROP_PRESENT:
 		val->intval = drvdata->battery.available;
 		break;
-	case POWER_SUPPLY_PROP_ONLINE:
-		val->intval = 1;
-		break;
-	case POWER_SUPPLY_PROP_SCOPE:
-		val->intval = POWER_SUPPLY_SCOPE_DEVICE;
-		break;
-	case POWER_SUPPLY_PROP_MODEL_NAME:
-		val->strval = drvdata->battery.model;
-		break;
 	default:
 		ret = -EINVAL;
 	}

---
base-commit: f69035c81d74357401522b7e4275fa6d7f482a85
change-id: 20270101-hid-pulsar-static-props-35a2267d5eab

Best regards,
--  
Chanwoo Park <pcw1658@gmail.com>

