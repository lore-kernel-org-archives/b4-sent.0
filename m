From: Ben Zweber <codemunkie@gmail.com>
Date: Tue, 08 Dec 2026 11:06:01 -0600
Subject: [PATCH] HID: steelseries: Fix Arctis 7 (2018) receiver lockup on
 status poll
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261208-arctis7-2018-status-fix-v1-1-a77dfd857387@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/yXMQQ6CMBAF0Ks0f80kbTHQ9CrGRS1THBdoOsWQE
 O5ulOXbvB3KVVgRzY7KH1F5LYjGdQb5kZaZSSZEA2/94LwNlGpuoiN56wJpS21VKrJRn6fguB/
 CWC7oDN6Vi2z/+Xo7rev9ybn9OhzHF9aIJuR7AAAA
X-Change-ID: 20261208-arctis7-2018-status-fix-3cd81e3687f4
To: Jiri Kosina <jikos@kernel.org>, Benjamin Tissoires <bentiss@kernel.org>
Cc: linux-input@vger.kernel.org, 
 =?utf-8?q?Erik_H=C3=A5kansson?= <erikhakan@gmail.com>, 
 stable@vger.kernel.org, Ben Zweber <codemunkie@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796749561; l=4311;
 i=codemunkie@gmail.com; s=20261208; h=from:subject:message-id;
 bh=X0az0+/GgO3z63OAfD5BOi9IQnGrwCN4VDSHxKrUN5Q=;
 b=KYqsrER/ysAQrRpnGctGWOA4Ruwvl+H8YtTIHw0W4t492ZYNzLg9V0Q+p6M5A8GPPHV7y1zp6
 slfr4jAn5yqB5SKEBEnilhBLib6dmMdeDvJz/aB6UD84Lwqei7j8471
X-Developer-Key: i=codemunkie@gmail.com; a=ed25519;
 pk=E/Y/0OzMx7oo+NKbQJqBiDzHIp0BbcL2SHGDumIET4U=
X-Endpoint-Received: by B4 Relay for codemunkie@gmail.com/20261208 with auth_id=1802
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Requesting the battery level while the headset is not linked to the
receiver breaks the receiver until it is replugged. Right after
plug-in, the hub disables the port:

  usb usb1-port9: disabled by hub (EMI?), re-enabling...

With the headset switched off, the interrupt endpoint starts failing
at the polling rate:

  usb 1-9: input irq status -75 received

The connection and battery requests are also sent back to back, so the
receiver often relabels the connection reply as a battery reply and
the driver reports 3% battery.

Send the connection request, wait for its reply, and request the
battery level only when the headset is linked.

Commit e0d28119a909 ("HID: steelseries: Add support for Arctis Pro
Wireless") handles a similar problem by waiting a fixed 100 ms between
the two requests. A fixed delay is not enough here: whether the battery
request may be sent at all depends on the content of the connection
reply, so the driver has to wait for that reply.

The bug was found and this fix written with an AI coding assistant
(Claude Code, Claude Opus 5.5).

Fixes: 7e749a797282 ("HID: steelseries: Add support for Arctis 7 (2018)")
Cc: stable@vger.kernel.org
Signed-off-by: Ben Zweber <codemunkie@gmail.com>
---
Tested on v7.3.6 with an Arctis 7 receiver (1038:12ad, bcdDevice 1.19):
plug-in and headset power cycles no longer break the receiver, and the
3% readings are gone. Applies to hid/for-next.
---
 drivers/hid/hid-steelseries-arctis.c | 26 ++++++++++++++++++++++++++
 1 file changed, 26 insertions(+)

diff --git a/drivers/hid/hid-steelseries-arctis.c b/drivers/hid/hid-steelseries-arctis.c
index aa51234278..dfd00339e9 100644
--- a/drivers/hid/hid-steelseries-arctis.c
+++ b/drivers/hid/hid-steelseries-arctis.c
@@ -6,6 +6,7 @@
  *  Copyright (c) 2026 Sriman Achanta
  */
 
+#include <linux/completion.h>
 #include <linux/delay.h>
 #include <linux/device.h>
 #include <linux/hid.h>
@@ -40,6 +41,7 @@ struct steelseries_device {
 	const struct steelseries_device_info *info;
 
 	struct delayed_work status_work;
+	struct completion status_reply;
 
 	struct power_supply_desc battery_desc;
 	struct power_supply *battery;
@@ -102,16 +104,38 @@ static int steelseries_arctis_1_request_status(struct hid_device *hdev)
 	return steelseries_send_output_report(hdev, data, sizeof(data));
 }
 
+#define STEELSERIES_ARCTIS_7_2018_REPLY_TIMEOUT_MS	500
+
+/*
+ * A battery request while the headset is unlinked breaks the receiver until
+ * it is replugged, and overlapping requests get mixed-up replies.
+ */
 static int steelseries_arctis_7_2018_request_status(struct hid_device *hdev)
 {
+	struct steelseries_device *sd = hid_get_drvdata(hdev);
 	const u8 connection[] = { 0x06, 0x14 };
 	const u8 battery[] = { 0x06, 0x18 };
+	unsigned long flags;
+	bool connected;
 	int ret;
 
+	reinit_completion(&sd->status_reply);
 	ret = steelseries_send_output_report(hdev, connection, sizeof(connection));
 	if (ret)
 		return ret;
 
+	if (!wait_for_completion_timeout(&sd->status_reply,
+			msecs_to_jiffies(STEELSERIES_ARCTIS_7_2018_REPLY_TIMEOUT_MS))) {
+		hid_dbg(hdev, "No reply to connection status request\n");
+		return -ETIMEDOUT;
+	}
+
+	spin_lock_irqsave(&sd->lock, flags);
+	connected = sd->headset_connected;
+	spin_unlock_irqrestore(&sd->lock, flags);
+	if (!connected)
+		return 0;
+
 	return steelseries_send_output_report(hdev, battery, sizeof(battery));
 }
 
@@ -195,6 +219,7 @@ static void steelseries_arctis_7_2018_parse_status(struct steelseries_device *sd
 	case 0x14:
 		/* 0x03 means that the headset is connected to the transmitter. */
 		sd->headset_connected = data[2] == 0x03;
+		complete(&sd->status_reply);
 		break;
 	case 0x18:
 		if (!sd->headset_connected)
@@ -570,6 +595,7 @@ static int steelseries_arctis_probe(struct hid_device *hdev,
 		sd->hdev = hdev;
 		sd->info = info;
 		spin_lock_init(&sd->lock);
+		init_completion(&sd->status_reply);
 		INIT_DELAYED_WORK(&sd->status_work, steelseries_status_timer_work_handler);
 
 		ret = hid_hw_start(hdev, HID_CONNECT_DEFAULT);

---
base-commit: 47d0d5ce3cfca63a04eabcbeef7086d06240ff97
change-id: 20261208-arctis7-2018-status-fix-3cd81e3687f4

Best regards,
--  
Ben Zweber <codemunkie@gmail.com>

