From: Bin Luo <luob87709@gmail.com>
To: Jiri Kosina <jikos@kernel.org>, Benjamin Tissoires <bentiss@kernel.org>
Cc: linux-input@vger.kernel.org, linux-kernel@vger.kernel.org, 
 stable@vger.kernel.org
Subject: [PATCH v2] HID: microsoft: disable ff_worker on device removal
Date: Mon, 07 Dec 2026 20:35:14 +0800
Message-ID: <20261207123514.498-1-luob87709@gmail.com>
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
MIME-Version: 1.0
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796646914; l=3611;
 i=luob87709@gmail.com; h=from:subject:message-id;
 bh=FQbJe5/omDLryiO4XNIUOJFzrBxOIJvwycjdJsVceeg=;
 b=hPlrC9Vytm8kiz+dGYuFUdicf9gk/OeuJ45kQmGuh6Q6Iqv+/xBrxqs9ttbOznm9aLYNyGBzH
 GZJ+M9SwD1ND/VhVc3wltiQdGA2jLqguaFbhBpD30ELXq3Kw39RPTbb
X-Developer-Key: i=luob87709@gmail.com; a=ed25519;
 pk=qac/JyfPpjPD91IsbcZY5AvHG2LdM5meIPeVzh4kuN0=
X-Endpoint-Received: by B4 Relay for luob87709@gmail.com/default with auth_id=1739
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Bin Luo <luob87709@gmail.com>

For Xbox One S and other MS_QUIRK_FF controllers, ms_play_effect()
schedules ms->ff_worker on system_wq to send XB1S force-feedback output
reports via hid_hw_output_report(), referencing ms->hdev and
ms->output_report_dmabuf (both managed by devres on hdev->dev).

However, ms_remove() only calls hid_hw_stop(hdev) and never cancels or
disables ms->ff_worker.  Worse, hid_hw_stop() unregisters the input
device, causing ff-memless (input_ff_flush() -> erase_effect() ->
ml_ff_playback() -> ml_play_effects() -> ms_play_effect()) to
re-schedule ms->ff_worker during teardown.  Once ms_remove() returns,
devres frees ms->output_report_dmabuf and struct ms_data while
ms->ff_worker may still be pending or running, causing a use-after-free
in ms_ff_worker().

Initialize ms->hdev and ms->ff_worker unconditionally in ms_probe(),
split hid_hw_start(hdev, 0) and hid_connect() so the hid_connect()
error path disables ms->ff_worker before hid_hw_stop() tears down the
transport, and call disable_work_sync(&ms->ff_worker) before
hid_hw_stop() in ms_remove().

Tested in QEMU KVM (v7.4-rc4, KASAN + LOCKDEP + DEBUG_OBJECTS_WORK)
with a virtual Bluetooth Xbox One S controller (0005:045E:02FD) via
/dev/uhid: 30 cycles covering UHID_OUTPUT FF report ID 3 delivery and
device destruction with active FF_RUMBLE effects, all passing with 0
KASAN, 0 ODEBUG, and 0 Lockdep warnings.

Fixes: 1cfc77a64b71 ("HID: microsoft: move FF initialization to .input_configured()")
Cc: stable@vger.kernel.org
Signed-off-by: Bin Luo <luob87709@gmail.com>
---
Changes in v2:
- Split hid_hw_start(hdev, 0) and hid_connect() in ms_probe() so
  disable_work_sync(&ms->ff_worker) runs before hid_hw_stop() on error.
- Update Fixes tag to 1cfc77a64b71 ("HID: microsoft: move FF
  initialization to .input_configured()").
- Fix ff-memless flush call chain in the commit message.

 drivers/hid/hid-microsoft.c | 21 ++++++++++++++++-----
 1 file changed, 16 insertions(+), 5 deletions(-)

diff --git a/drivers/hid/hid-microsoft.c b/drivers/hid/hid-microsoft.c
index 226733718c48..69298911c94a 100644
--- a/drivers/hid/hid-microsoft.c
+++ b/drivers/hid/hid-microsoft.c
@@ -334,9 +334,6 @@ static int ms_input_configured(struct hid_device *hdev, struct hid_input *hidinp
 	if (!list_is_first(&hidinput->list, &hdev->inputs))
 		return 0;
 
-	ms->hdev = hdev;
-	INIT_WORK(&ms->ff_worker, ms_ff_worker);
-
 	ms->output_report_dmabuf = devm_kzalloc_obj(&hdev->dev,
 						    struct xb1s_ff_report);
 	if (ms->output_report_dmabuf == NULL)
@@ -357,6 +354,8 @@ static int ms_probe(struct hid_device *hdev, const struct hid_device_id *id)
 		return -ENOMEM;
 
 	ms->quirks = quirks;
+	ms->hdev = hdev;
+	INIT_WORK(&ms->ff_worker, ms_ff_worker);
 
 	hid_set_drvdata(hdev, ms);
 
@@ -372,17 +371,29 @@ static int ms_probe(struct hid_device *hdev, const struct hid_device_id *id)
 		return ret;
 	}
 
-	ret = hid_hw_start(hdev, HID_CONNECT_DEFAULT | ((quirks & MS_HIDINPUT) ?
-				HID_CONNECT_HIDINPUT_FORCE : 0));
+	ret = hid_hw_start(hdev, 0);
 	if (ret) {
 		hid_err(hdev, "hw start failed\n");
 		return ret;
 	}
 
+	ret = hid_connect(hdev, HID_CONNECT_DEFAULT | ((quirks & MS_HIDINPUT) ?
+			  HID_CONNECT_HIDINPUT_FORCE : 0));
+	if (ret) {
+		disable_work_sync(&ms->ff_worker);
+		hid_hw_stop(hdev);
+		hid_err(hdev, "hw connect failed\n");
+		return ret;
+	}
+
 	return 0;
 }
+
 static void ms_remove(struct hid_device *hdev)
 {
+	struct ms_data *ms = hid_get_drvdata(hdev);
+
+	disable_work_sync(&ms->ff_worker);
 	hid_hw_stop(hdev);
 }
 
-- 
2.43.0


