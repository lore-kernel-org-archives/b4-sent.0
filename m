From: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
Date: Sun, 13 Dec 2026 14:03:13 +0530
Subject: [PATCH] Bluetooth: hci_sync: Check the command support of Read
 Sync Train Params
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-aries-hci-sync-v1-1-1f5db1ab4b48@yahoo.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/6tWKk4tykwtVrJSqFYqSi3LLM7MzwNyDHUUlJIzE
 vPSU3UzU4B8JSMDIzNDI0Nj3USQct2M5Ezd4sq8ZF2TFPPENItEUyMjA2MloKaCotS0zAqwgdG
 xEH5xaVJWanIJyBSl2loAQ9KiW3IAAAA=
X-Change-ID: 20261213-aries-hci-sync-4d7af8a52203
To: Marcel Holtmann <marcel@holtmann.org>, 
 Luiz Augusto von Dentz <luiz.dentz@gmail.com>
Cc: linux-bluetooth@vger.kernel.org, phone-devel@vger.kernel.org, 
 Venkat Yadlapati <venkat.yadlapati@yahoo.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797150792; l=1660;
 i=venkat.yadlapati@yahoo.com; s=20261023; h=from:subject:message-id;
 bh=K1UMCOJIdDsmIIKc66l73DiK2nEw8zsffPqysX4q4IY=;
 b=UhYzR0l4JDDIgC6Tm4zKs0S+0EomZkhuy6tKSdR6qjgmwqW7HSA6fmt6OXFZeHCcq86jbCwzX
 OP6FDe4kOLVAkVkJtDOdxRfDBuc1TzlmRpi49pmLcjZB8Yblfsj0xtK
X-Developer-Key: i=venkat.yadlapati@yahoo.com; a=ed25519;
 pk=e8KStCtEMvUP1Se/riB/KVnDAQFEVR2Dw2PcuA8/eME=
X-Endpoint-Received: by B4 Relay for venkat.yadlapati@yahoo.com/20261023 with auth_id=1303
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

HCI_OP_READ_SYNC_TRAIN_PARAMS is sent whenever the controller reports
the Synchronization Train LMP feature. Some controllers, such as the
one of the MediaTek MT6983 connectivity subsystem, report the feature
but not the command, and fail it: the initialization then fails and the
controller can't be used.

Also check the Supported Commands bit of the command (octet 31, bit 7),
as done for the other optional commands.

Signed-off-by: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
---
The Bluetooth controller of the MediaTek MT6983 connectivity subsystem
reports the Synchronization Train feature but not the command, and fails
it, which fails the initialization.

I used an LLM-based coding assistant to help write and split this patch.
I reviewed every change and tested it on the OnePlus Pad.
---
 net/bluetooth/hci_sync.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/net/bluetooth/hci_sync.c b/net/bluetooth/hci_sync.c
index ece4d8e44713..56eb51032f3f 100644
--- a/net/bluetooth/hci_sync.c
+++ b/net/bluetooth/hci_sync.c
@@ -5554,7 +5554,7 @@ static int hci_get_mws_transport_config_sync(struct hci_dev *hdev)
 /* Check for Synchronization Train support */
 static int hci_read_sync_train_params_sync(struct hci_dev *hdev)
 {
-	if (!lmp_sync_train_capable(hdev))
+	if (!lmp_sync_train_capable(hdev) || !(hdev->commands[31] & 0x80))
 		return 0;
 
 	return __hci_cmd_sync_status(hdev, HCI_OP_READ_SYNC_TRAIN_PARAMS,

---
base-commit: b9e6e52465c9671bf006314041a9f8fd5277f9b1
change-id: 20261213-aries-hci-sync-4d7af8a52203

Best regards,
--  
Venkat Yadlapati <venkat.yadlapati@yahoo.com>

