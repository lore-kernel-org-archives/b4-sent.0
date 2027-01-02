From: Pavee Zheng <pavee.zheng@gmail.com>
Subject: [PATCH 0/2] Bluetooth: hci_sync: Cache scan response and EIR data
 after success
Date: Sat, 02 Jan 2027 22:07:48 +0800
Message-Id: <20270102-patch-fix-bt-hci-sync-cache-after-success-v1-0-98c36d86af92@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXNwQrCMBCE4Vcpe3YhCUrEVxEP6To16yGWbCpK6
 bsb9fgdZv6VDFVhdBpWqniq6aN0+N1AklO5gfXaTcGF6LwLPKcmmSd98dg4i7K9i7AkyeA0NVS
 2RQRmHOFjcAeMe3+k/jdX9Nmvdb78bct4h7RvgLbtA8ft1SWNAAAA
X-Change-ID: 20270102-patch-fix-bt-hci-sync-cache-after-success-7e17205eb418
To: Marcel Holtmann <marcel@holtmann.org>, 
 Luiz Augusto von Dentz <luiz.dentz@gmail.com>
Cc: Luiz Augusto von Dentz <luiz.von.dentz@intel.com>, 
 linux-bluetooth@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Pavee Zheng <pavee.zheng@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798898875; l=1387;
 i=pavee.zheng@gmail.com; s=20261203; h=from:subject:message-id;
 bh=zStNJqqL9s8iEpuIp8Y/737ALZnE2tGWc2NMB3yUMdk=;
 b=eaop6w4U7b/hHlJxI9M6rNsWSg6xgSfeFb52hqH++GMlfl1PwG4xysnY94KYrHmpmwvOKMShm
 hvQ4hQdW2VkDajxTK+h5c9w10WSq3Wz+JrB3hyjGR/YN6Nx08aR92s6
X-Developer-Key: i=pavee.zheng@gmail.com; a=ed25519;
 pk=tKWX/JHvHgKJscWsVefc3+t39eSysVDI8/ZkQl1Rlyo=
X-Endpoint-Received: by B4 Relay for pavee.zheng@gmail.com/20261203 with auth_id=1729
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Commit e3671e6b14ec ("Bluetooth: hci_sync: Cache legacy advertising data
after success") fixed hci_set_adv_data_sync() so that hdev->adv_data is
only updated after the controller accepts HCI_OP_LE_SET_ADV_DATA.

Two sibling functions in net/bluetooth/hci_sync.c still populate their
memcmp() caches before sending the HCI command:

  1. __hci_set_scan_rsp_data_sync() caches hdev->scan_rsp_data before
     HCI_OP_LE_SET_SCAN_RSP_DATA.
  2. hci_update_eir_sync() caches hdev->eir before HCI_OP_WRITE_EIR.

Fix both so retries after suspend cancellation or controller errors do
not hit the memcmp() fast path and leave stale data in the controller.

Notes:
- Prepared with assistance from an AI coding assistant; all code and
  analysis were reviewed manually.
- Verified with scripts/checkpatch.pl --strict; not compiled on a Linux
  build host or tested on physical Bluetooth hardware or mgmt-tester.

---
Pavee Zheng (2):
      Bluetooth: hci_sync: Cache legacy scan response data after success
      Bluetooth: hci_sync: Cache EIR data after success

 net/bluetooth/hci_sync.c | 27 +++++++++++++++++----------
 1 file changed, 17 insertions(+), 10 deletions(-)
---
base-commit: 0c7c851510a20a7151e0df64861ed380f17e07dc
change-id: 20270102-patch-fix-bt-hci-sync-cache-after-success-7e17205eb418

Best regards,
--  
Pavee Zheng <pavee.zheng@gmail.com>

