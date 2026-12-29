From: Nomophobia <contact@nomoworx.com>
Date: Tue, 29 Dec 2026 14:59:54 +0200
Subject: [PATCH v2 2/2] HID: logitech-headset: report full status for
 battery state 0x03
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261229-logitech-g325-v2-2-789a06b9137f@nomoworx.com>
References: <20261229-logitech-g325-v2-0-789a06b9137f@nomoworx.com>
In-Reply-To: <20261229-logitech-g325-v2-0-789a06b9137f@nomoworx.com>
To: Jiri Kosina <jikos@kernel.org>, Benjamin Tissoires <bentiss@kernel.org>
Cc: =?utf-8?q?Filipe_La=C3=ADns?= <lains@riseup.net>, 
 =?utf-8?q?M=C3=A9ven_Car?= <meven@kde.org>, Michael Neys <michael@neys.be>, 
 linux-input@vger.kernel.org, Nomophobia <contact@nomoworx.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798549192; l=3657;
 i=contact@nomoworx.com; s=20261226; h=from:subject:message-id;
 bh=HmjqGJAR0H215WQj6ldLfTV9ygVwgLg8si5y8KJ5FWc=;
 b=8viL/47stpvlrvbJnnxbD1pRXvXAPDY0aNfhWcEL9b4Pb3hFkFF19KwU4+xS4MCRu7mE8KV8t
 yJg9PgJ+AxfDy/xkiRILLlkuuBX2tPPfRDm1WwmLrj5O1yLQ/RE6TE/
X-Developer-Key: i=contact@nomoworx.com; a=ed25519;
 pk=hQvTQc7WNSrJe3vY0txgvhr+orcqicepfVlWPN4L5S4=
X-Endpoint-Received: by B4 Relay for contact@nomoworx.com/20261226 with auth_id=1999
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When connected to USB power at 100% charge, the Logitech G325 LIGHTSPEED
reports battery state 0x03 instead of 0x02 (charging):

  50 23 0b 00 03 10 00 06 00 07 0a 64 64 03

Map state 0x03 to POWER_SUPPLY_STATUS_FULL instead of falling back to
POWER_SUPPLY_STATUS_DISCHARGING. This applies to all headsets handled by
the driver (including PRO X 2 and PRO X3 if their firmware emits 0x03),
while leaving 0x00 (discharging) and 0x02 (charging) unchanged.

Assisted-by: Antigravity:Gemini
Signed-off-by: Nomophobia <contact@nomoworx.com>
---
 drivers/hid/hid-logitech-headset.c | 31 +++++++++++++++++++++----------
 1 file changed, 21 insertions(+), 10 deletions(-)

diff --git a/drivers/hid/hid-logitech-headset.c b/drivers/hid/hid-logitech-headset.c
index 6a52108b2..d9b93f829 100644
--- a/drivers/hid/hid-logitech-headset.c
+++ b/drivers/hid/hid-logitech-headset.c
@@ -39,6 +39,7 @@
 #define LOGI_HEADSET_BATTERY_LEVEL	10
 #define LOGI_HEADSET_BATTERY_STATE	12
 #define LOGI_HEADSET_STATE_CHARGING	0x02
+#define LOGI_HEADSET_STATE_FULL		0x03
 
 /*
  * A power frame carries zero here when the headset was switched off, and
@@ -112,8 +113,8 @@ struct logi_headset {
 	struct delayed_work poll;
 	spinlock_t lock;	/* guards the values below */
 	int capacity;
-	bool charging;
-	bool present;		/* capacity and charging hold a reading from the headset */
+	int status;
+	bool present;		/* capacity and status hold a reading from the headset */
 	bool wake_queued;	/* a power-on event moved the next request forward */
 	bool removing;		/* power events no longer queue a request */
 };
@@ -142,12 +143,8 @@ static int logi_headset_get_property(struct power_supply *psy,
 		val->intval = headset->present;
 		break;
 	case POWER_SUPPLY_PROP_STATUS:
-		if (!headset->present)
-			val->intval = POWER_SUPPLY_STATUS_UNKNOWN;
-		else if (headset->charging)
-			val->intval = POWER_SUPPLY_STATUS_CHARGING;
-		else
-			val->intval = POWER_SUPPLY_STATUS_DISCHARGING;
+		val->intval = headset->present ? headset->status :
+			      POWER_SUPPLY_STATUS_UNKNOWN;
 		break;
 	case POWER_SUPPLY_PROP_CAPACITY:
 		if (headset->present)
@@ -226,6 +223,18 @@ static void logi_headset_poll(struct work_struct *work)
 	queue_delayed_work(system_dfl_wq, &headset->poll, LOGI_HEADSET_POLL_INTERVAL);
 }
 
+static int logi_headset_map_status(u8 state)
+{
+	switch (state) {
+	case LOGI_HEADSET_STATE_CHARGING:
+		return POWER_SUPPLY_STATUS_CHARGING;
+	case LOGI_HEADSET_STATE_FULL:
+		return POWER_SUPPLY_STATUS_FULL;
+	default:
+		return POWER_SUPPLY_STATUS_DISCHARGING;
+	}
+}
+
 static int logi_headset_raw_event(struct hid_device *hdev,
 				  struct hid_report *report, u8 *data, int size)
 {
@@ -247,9 +256,10 @@ static int logi_headset_raw_event(struct hid_device *hdev,
 	case LOGI_HEADSET_KIND_BATTERY:
 		if (data[LOGI_HEADSET_BATTERY_TAG] == model->battery_tag &&
 		    data[LOGI_HEADSET_BATTERY_LEVEL] <= 100) {
+			u8 state = data[LOGI_HEADSET_BATTERY_STATE];
+
 			headset->capacity = data[LOGI_HEADSET_BATTERY_LEVEL];
-			headset->charging = data[LOGI_HEADSET_BATTERY_STATE] ==
-					    LOGI_HEADSET_STATE_CHARGING;
+			headset->status = logi_headset_map_status(state);
 			headset->present = true;
 			changed = true;
 		}
@@ -301,6 +311,7 @@ static int logi_headset_probe(struct hid_device *hdev,
 
 	headset->hdev = hdev;
 	headset->model = &logi_headset_models[id->driver_data];
+	headset->status = POWER_SUPPLY_STATUS_UNKNOWN;
 	spin_lock_init(&headset->lock);
 	INIT_DELAYED_WORK(&headset->poll, logi_headset_poll);
 	hid_set_drvdata(hdev, headset);

-- 
2.98.0

