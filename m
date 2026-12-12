From: Slava Birin <slavabirin1@yandex.ru>
Date: Sun, 13 Dec 2026 00:40:31 +0100
Subject: [PATCH] Bluetooth: btusb: Rate-limit corrupted SCO packet error
 messages
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-btusb-ratelimit-corrupted-sco-v1-1-1673c6a0217b@yandex.ru>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMwQrCMAwA0F8ZORtYu6HDXxEPaxo1outI2iGM/
 budHt/lrWCswgbnZgXlRUzSVOEODdBjnO6MEqvBt/7ovOsw5GIBdcz8krdkpKRa5swRjRLyKbg
 4EHXt0EM9ZuWbfH7/5fq3lfBkynsK2/YF5uuVnIEAAAA=
X-Change-ID: 20261213-btusb-ratelimit-corrupted-sco-e7b1d8cc3084
To: Marcel Holtmann <marcel@holtmann.org>, 
 Luiz Augusto von Dentz <luiz.dentz@gmail.com>
Cc: linux-bluetooth@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Slava Birin <slavabirin1@yandex.ru>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797118847; l=1375;
 i=slavabirin1@yandex.ru; s=20261208; h=from:subject:message-id;
 bh=TnB8kEeMPsDrQGapDT5GFPHDVkkyA9NolPmOhl6hp2M=;
 b=PEpsPDcd4OkITWLL74ZyZkrS65xGQDnAEn5yiqBFFUnQCs6+4HUhMtebpQRKsHAFeQ21LTDeD
 FmaUlP1deZPCZ517li9TWOoD5YOhcARn2VRbFsynzAkjadmZRUjH7E3
X-Developer-Key: i=slavabirin1@yandex.ru; a=ed25519;
 pk=lCMJTKIqpFN0JekBqI0LyzjdOZEYZxVJ4VIx403ESMA=
X-Endpoint-Received: by B4 Relay for slavabirin1@yandex.ru/20261208 with auth_id=1794
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

USB isochronous transfers are unreliable by design, and each ISOC URB
carries up to BTUSB_MAX_ISOC_FRAMES (10) frames. When starting or
switching SCO codecs (for example mSBC to CVSD on Intel 8087:0032), the
first one or two ISOC URBs can contain unsynchronized frames, causing
btusb_isoc_complete() to flood dmesg with 10+ identical "corrupted SCO
packet" lines within 10 ms.

Use bt_dev_err_ratelimited() instead of bt_dev_err(), matching the
rate-limited SCO error logging already used in hci_scodata_packet().

Signed-off-by: Slava Birin <slavabirin1@yandex.ru>
---
 drivers/bluetooth/btusb_main.c | 3 ++-
 1 file changed, 2 insertions(+), 1 deletion(-)

diff --git a/drivers/bluetooth/btusb_main.c b/drivers/bluetooth/btusb_main.c
index c18844e3c..0a96ce8c4 100644
--- a/drivers/bluetooth/btusb_main.c
+++ b/drivers/bluetooth/btusb_main.c
@@ -1843,7 +1843,8 @@ static void btusb_isoc_complete(struct urb *urb)
 
 			if (btusb_recv_isoc(data, urb->transfer_buffer + offset,
 					    length) < 0) {
-				bt_dev_err(hdev, "corrupted SCO packet");
+				bt_dev_err_ratelimited(hdev,
+						       "corrupted SCO packet");
 				hdev->stat.err_rx++;
 			}
 		}

---
base-commit: 683a8aa7362c3f582dae07ffc7ffe2cfe8c6c845
change-id: 20261213-btusb-ratelimit-corrupted-sco-e7b1d8cc3084

Best regards,
--  
Slava Birin <slavabirin1@yandex.ru>

