From: Slava Birin <slavabirin1@yandex.ru>
Date: Sun, 13 Dec 2026 00:39:58 +0100
Subject: [PATCH] Bluetooth: btusb: Clear BTUSB_ISOC_RUNNING before killing
 ISOC URBs
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-btusb-isoc-running-order-v1-1-e81ac0da25df@yandex.ru>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMMQ7CMAxA0atUnrGEjQqUqyAGkppiBgfZDUKqe
 ncCjG/4f4EQVwk4dQu4vDS0WANtOsj3q02COjYDb3lPTDtMc42EGiWjVzO1CYuP4sh0OCbq+4E
 GhpY/XW76/q3Pl7+jpofk+fuDdf0A1WlCV3wAAAA=
X-Change-ID: 20261213-btusb-isoc-running-order-2178b1559192
To: Marcel Holtmann <marcel@holtmann.org>, 
 Luiz Augusto von Dentz <luiz.dentz@gmail.com>
Cc: linux-bluetooth@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Slava Birin <slavabirin1@yandex.ru>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797118827; l=2023;
 i=slavabirin1@yandex.ru; s=20261208; h=from:subject:message-id;
 bh=Kzy2zRd0TlFvZvFgelE+rtfviFtZ+W+IaTcA2WkAlwM=;
 b=Qb/X2Jrk17Dxop8V7jJwag3H4c2FwDugI5vSCWx1KifxKl4fZo8RZufTa10GaxLmQ0xJOvp/l
 70Sn72GMAFgC+cycF1cusfV5AtwglhZ0wgd6LrqrXsGScc+Gd1uYqcj
X-Developer-Key: i=slavabirin1@yandex.ru; a=ed25519;
 pk=lCMJTKIqpFN0JekBqI0LyzjdOZEYZxVJ4VIx403ESMA=
X-Endpoint-Received: by B4 Relay for slavabirin1@yandex.ru/20261208 with auth_id=1794
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

In btusb_work(), when the last SCO connection closes (data->sco_num == 0),
usb_kill_anchored_urbs(&data->isoc_anchor) is currently called before
clearing BTUSB_ISOC_RUNNING.

If an ISOC URB completes normally (urb->status == 0) on another CPU around
the same time, it is unanchored during giveback, so
usb_kill_anchored_urbs() can return while btusb_isoc_complete() still sees
BTUSB_ISOC_RUNNING set and re-anchors and resubmits the URB right before
__set_isoc_interface(hdev, 0) and usb_autopm_put_interface().

Match btusb_switch_alt_setting() and btusb_close() by clearing
BTUSB_ISOC_RUNNING before calling usb_kill_anchored_urbs(), and also free
any partially reassembled SCO fragment left in data->sco_skb once the ISOC
URBs are stopped.

Signed-off-by: Slava Birin <slavabirin1@yandex.ru>
---
 drivers/bluetooth/btusb_main.c | 12 +++++++++++-
 1 file changed, 11 insertions(+), 1 deletion(-)

diff --git a/drivers/bluetooth/btusb_main.c b/drivers/bluetooth/btusb_main.c
index c18844e3c..88e1f45bc 100644
--- a/drivers/bluetooth/btusb_main.c
+++ b/drivers/bluetooth/btusb_main.c
@@ -2657,9 +2657,19 @@ static void btusb_work(struct work_struct *work)
 		if (btusb_switch_alt_setting(hdev, new_alts) < 0)
 			bt_dev_err(hdev, "set USB alt:(%d) failed!", new_alts);
 	} else {
+		unsigned long flags;
+		bool isoc_running;
+
+		isoc_running = test_and_clear_bit(BTUSB_ISOC_RUNNING,
+						  &data->flags);
 		usb_kill_anchored_urbs(&data->isoc_anchor);
 
-		if (test_and_clear_bit(BTUSB_ISOC_RUNNING, &data->flags))
+		spin_lock_irqsave(&data->rxlock, flags);
+		dev_kfree_skb_irq(data->sco_skb);
+		data->sco_skb = NULL;
+		spin_unlock_irqrestore(&data->rxlock, flags);
+
+		if (isoc_running)
 			__set_isoc_interface(hdev, 0);
 
 		if (test_and_clear_bit(BTUSB_DID_ISO_RESUME, &data->flags))

---
base-commit: 683a8aa7362c3f582dae07ffc7ffe2cfe8c6c845
change-id: 20261213-btusb-isoc-running-order-2178b1559192

Best regards,
--  
Slava Birin <slavabirin1@yandex.ru>

