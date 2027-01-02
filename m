From: Pavee Zheng <pavee.zheng@gmail.com>
Date: Sat, 02 Jan 2027 22:07:49 +0800
Subject: [PATCH 1/2] Bluetooth: hci_sync: Cache legacy scan response data
 after success
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270102-patch-fix-bt-hci-sync-cache-after-success-v1-1-98c36d86af92@gmail.com>
References: <20270102-patch-fix-bt-hci-sync-cache-after-success-v1-0-98c36d86af92@gmail.com>
In-Reply-To: <20270102-patch-fix-bt-hci-sync-cache-after-success-v1-0-98c36d86af92@gmail.com>
To: Marcel Holtmann <marcel@holtmann.org>, 
 Luiz Augusto von Dentz <luiz.dentz@gmail.com>
Cc: Luiz Augusto von Dentz <luiz.von.dentz@intel.com>, 
 linux-bluetooth@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Pavee Zheng <pavee.zheng@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798898875; l=1745;
 i=pavee.zheng@gmail.com; s=20261203; h=from:subject:message-id;
 bh=+i+213HdGn2zrhilbNrE8MR99qlpyI35lfrbPsZPoAs=;
 b=blwFRcCGWRjr5P/nnbqATecoUJVRHy/buf2pOUSvqIoEg9fyOQT7GYwOmogBfP7qG89odPI8k
 a6dqqfjkXk1BZ0Wvq3AtDlLzDDJbXX38KoismI3iiv7eq6ZiqVQYlYd
X-Developer-Key: i=pavee.zheng@gmail.com; a=ed25519;
 pk=tKWX/JHvHgKJscWsVefc3+t39eSysVDI8/ZkQl1Rlyo=
X-Endpoint-Received: by B4 Relay for pavee.zheng@gmail.com/20261203 with auth_id=1729
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

If suspend cancels LE Set Scan Response Data or the controller returns
an error, caching the payload before sending the command makes a
subsequent retry hit the memcmp() fast path and skip the write, leaving
the controller with stale scan response data.

Update hdev->scan_rsp_data and hdev->scan_rsp_data_len only after
__hci_cmd_sync_status() succeeds, matching hci_set_adv_data_sync() and
hci_set_ext_scan_rsp_data_sync().

Fixes: cba6b758711c ("Bluetooth: hci_sync: Make use of hci_cmd_sync_queue set 2")
Cc: stable@vger.kernel.org
Signed-off-by: Pavee Zheng <pavee.zheng@gmail.com>
---
 net/bluetooth/hci_sync.c | 12 ++++++++----
 1 file changed, 8 insertions(+), 4 deletions(-)

diff --git a/net/bluetooth/hci_sync.c b/net/bluetooth/hci_sync.c
index 1213df28abd8..284775e0ddf8 100644
--- a/net/bluetooth/hci_sync.c
+++ b/net/bluetooth/hci_sync.c
@@ -1711,6 +1711,7 @@ static int __hci_set_scan_rsp_data_sync(struct hci_dev *hdev, u8 instance)
 {
 	struct hci_cp_le_set_scan_rsp_data cp;
 	u8 len;
+	int err;
 
 	memset(&cp, 0, sizeof(cp));
 
@@ -1726,13 +1727,16 @@ static int __hci_set_scan_rsp_data_sync(struct hci_dev *hdev, u8 instance)
 	    !memcmp(cp.data, hdev->scan_rsp_data, len))
 		return 0;
 
+	cp.length = len;
+	err = __hci_cmd_sync_status(hdev, HCI_OP_LE_SET_SCAN_RSP_DATA,
+				    sizeof(cp), &cp, HCI_CMD_TIMEOUT);
+	if (err)
+		return err;
+
 	memcpy(hdev->scan_rsp_data, cp.data, sizeof(cp.data));
 	hdev->scan_rsp_data_len = len;
 
-	cp.length = len;
-
-	return __hci_cmd_sync_status(hdev, HCI_OP_LE_SET_SCAN_RSP_DATA,
-				     sizeof(cp), &cp, HCI_CMD_TIMEOUT);
+	return 0;
 }
 
 int hci_update_scan_rsp_data_sync(struct hci_dev *hdev, u8 instance)

-- 
Git-157)

