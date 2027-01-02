From: Pavee Zheng <pavee.zheng@gmail.com>
Date: Sat, 02 Jan 2027 22:07:50 +0800
Subject: [PATCH 2/2] Bluetooth: hci_sync: Cache EIR data after success
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270102-patch-fix-bt-hci-sync-cache-after-success-v1-2-98c36d86af92@gmail.com>
References: <20270102-patch-fix-bt-hci-sync-cache-after-success-v1-0-98c36d86af92@gmail.com>
In-Reply-To: <20270102-patch-fix-bt-hci-sync-cache-after-success-v1-0-98c36d86af92@gmail.com>
To: Marcel Holtmann <marcel@holtmann.org>, 
 Luiz Augusto von Dentz <luiz.dentz@gmail.com>
Cc: Luiz Augusto von Dentz <luiz.von.dentz@intel.com>, 
 linux-bluetooth@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Pavee Zheng <pavee.zheng@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798898875; l=1791;
 i=pavee.zheng@gmail.com; s=20261203; h=from:subject:message-id;
 bh=N2sSrTpgkNGhv8tEBCKeP5HoHKepUG76BYbbpBae1ns=;
 b=8gVc7uQ6nJpXdBR4LxWQrxgHKJZqZVFiJXzmenDaQONxWWBftIaECjYvA4vSX5xiYGCncZuG1
 SAZMGBo5XP0BViLZ4BcXncmuhtDJVLY2GK3d0wH1jt7mXEmbAHZI8BR
X-Developer-Key: i=pavee.zheng@gmail.com; a=ed25519;
 pk=tKWX/JHvHgKJscWsVefc3+t39eSysVDI8/ZkQl1Rlyo=
X-Endpoint-Received: by B4 Relay for pavee.zheng@gmail.com/20261203 with auth_id=1729
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

If suspend cancels Write Extended Inquiry Response or the controller
returns an error, caching cp.data into hdev->eir before sending the
command makes a subsequent retry hit the memcmp() fast path and skip
the write, leaving the controller with stale EIR data.

Release hdev->lock right after eir_create(), since all hdev->eir
accesses are serialized by hci_req_sync_lock(), and update hdev->eir
only after __hci_cmd_sync_status() succeeds.

Fixes: 161510ccf91c ("Bluetooth: hci_sync: Make use of hci_cmd_sync_queue set 1")
Cc: stable@vger.kernel.org
Signed-off-by: Pavee Zheng <pavee.zheng@gmail.com>
---
 net/bluetooth/hci_sync.c | 15 +++++++++------
 1 file changed, 9 insertions(+), 6 deletions(-)

diff --git a/net/bluetooth/hci_sync.c b/net/bluetooth/hci_sync.c
index 284775e0ddf8..4091233a92d9 100644
--- a/net/bluetooth/hci_sync.c
+++ b/net/bluetooth/hci_sync.c
@@ -925,6 +925,7 @@ EXPORT_SYMBOL(hci_cmd_sync_dequeue);
 int hci_update_eir_sync(struct hci_dev *hdev)
 {
 	struct hci_cp_write_eir cp;
+	int err;
 
 	bt_dev_dbg(hdev, "");
 
@@ -944,17 +945,19 @@ int hci_update_eir_sync(struct hci_dev *hdev)
 
 	hci_dev_lock(hdev);
 	eir_create(hdev, cp.data);
+	hci_dev_unlock(hdev);
 
-	if (memcmp(cp.data, hdev->eir, sizeof(cp.data)) == 0) {
-		hci_dev_unlock(hdev);
+	if (memcmp(cp.data, hdev->eir, sizeof(cp.data)) == 0)
 		return 0;
-	}
+
+	err = __hci_cmd_sync_status(hdev, HCI_OP_WRITE_EIR, sizeof(cp), &cp,
+				    HCI_CMD_TIMEOUT);
+	if (err)
+		return err;
 
 	memcpy(hdev->eir, cp.data, sizeof(cp.data));
-	hci_dev_unlock(hdev);
 
-	return __hci_cmd_sync_status(hdev, HCI_OP_WRITE_EIR, sizeof(cp), &cp,
-				     HCI_CMD_TIMEOUT);
+	return 0;
 }
 
 static u8 get_service_classes(struct hci_dev *hdev)

-- 
Git-157)

