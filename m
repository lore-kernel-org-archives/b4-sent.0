From: Bin Luo <luob87709@gmail.com>
To: jikos@kernel.org, bentiss@kernel.org
Cc: linux-input@vger.kernel.org, linux-kernel@vger.kernel.org, 
 stable@vger.kernel.org
Subject: [PATCH] HID: microsoft: disable ff_worker on device removal
Date: Mon, 07 Dec 2026 16:23:47 +0800
Message-ID: <20261207082347.529-1-luob87709@gmail.com>
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
MIME-Version: 1.0
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796631827; l=3113;
 i=luob87709@gmail.com; h=from:subject:message-id;
 bh=YKaRalq30QO0h01WCs+aeMiZsBhlleHcepUHJQkkJ9w=;
 b=Oz/xwLvUJiuUvHQboTZzkgaSQdeH+uYZFsiieEA0fOZ8IdAKK/PqeLFXbHT71pMtXNpiPa3QX
 WLRvLRX7UVkDQsuw4p1BYXHxWuDLwrK+rSZm62u2awGKdHLrAdpZVKI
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
disables ms->ff_worker. Even worse, hid_hw_stop() unregisters the input
device, causing ff-memless (ml_ff_flush()) to invoke ms_play_effect()
to stop active rumble effects and re-schedule ms->ff_worker right during
teardown. Once ms_remove() returns, devres frees ms->output_report_dmabuf
and struct ms_data while ms->ff_worker may still be pending or running,
leading to a use-after-free in ms_ff_worker().

Initialize ms->hdev and ms->ff_worker unconditionally in ms_probe(),
and call disable_work_sync(&ms->ff_worker) in ms_remove() before
hid_hw_stop() (as well as on the hid_hw_start() failure path in
ms_probe()) so any in-flight worker finishes while the transport is
still live and subsequent ms_play_effect() calls during hid_hw_stop()
cannot re-queue it.

Tested in QEMU KVM with KASAN, LOCKDEP, and DEBUG_OBJECTS_WORK enabled
using a virtual Bluetooth Xbox One S controller (0005:045E:02FD) via
/dev/uhid: 15 cycles verifying UHID_OUTPUT FF report ID 3 delivery and
magnitudes, plus 15 cycles destroying the UHID device while FF_RUMBLE
effects and evdev handles are active, all passing with zero KASAN,
ODEBUG, or Lockdep warnings.

Fixes: 73c5b254c365 ("HID: microsoft: Add rumble support for Xbox One S controller")
Cc: stable@vger.kernel.org
Signed-off-by: Bin Luo <luob87709@gmail.com>
---
 drivers/hid/hid-microsoft.c | 12 ++++++++----
 1 file changed, 8 insertions(+), 4 deletions(-)

diff --git a/drivers/hid/hid-microsoft.c b/drivers/hid/hid-microsoft.c
index 111111111111..222222222222 100644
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
 
@@ -375,14 +374,19 @@ static int ms_probe(struct hid_device *hdev, const struct hid_device_id *id)
 	ret = hid_hw_start(hdev, HID_CONNECT_DEFAULT | ((quirks & MS_HIDINPUT) ?
 				HID_CONNECT_HIDINPUT_FORCE : 0));
 	if (ret) {
+		disable_work_sync(&ms->ff_worker);
 		hid_err(hdev, "hw start failed\n");
 		return ret;
 	}
 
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

