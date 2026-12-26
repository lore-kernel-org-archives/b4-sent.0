From: Bin Kong <0x200kb@gmail.com>
Date: Sun, 27 Dec 2026 02:08:03 +0800
Subject: [PATCH] Bluetooth: btqcomsmd: Allocate hci_dev before opening
 RPMsg channels
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261227-lumia-08-btqcomsmd-probe-v1-1-4ed92b9cefad@gmail.com>
X-B4-Tracking: v=1; b=H4sIAIICMGsC/yXMUQ6CMBCE4auQfXYTWAWMVzE+0DLqGkuhC8aEc
 HerPn6ZzL+SISmMTsVKCS81jUNGtSvI37vhBtY+m6SUphJp+bkE7bg8spsnH4OFnscUHTiPNXB
 o6n0rlO9jwlXfv/T58rct7gE/f3u0bR8DzwlhfAAAAA==
X-Change-ID: 20261227-lumia-08-btqcomsmd-probe-2275ee465372
To: Luiz Augusto von Dentz <luiz.dentz@gmail.com>, 
 Marcel Holtmann <marcel@holtmann.org>, 
 Bartosz Golaszewski <brgl@kernel.org>
Cc: linux-kernel@vger.kernel.org, linux-bluetooth@vger.kernel.org, 
 linux-arm-msm@vger.kernel.org, stable@vger.kernel.org, 
 Bin Kong <0x200kb@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798308483; l=3564;
 i=0x200kb@gmail.com; s=lumia-b4; h=from:subject:message-id;
 bh=Ce6BMVpL01+yGOmba1dryRlbVHHmAoFKOBUAe+7HcBU=;
 b=pB0dWPZiHxjzTEIasu9F666c6RtgyZuXm0lMGe8HyboDVIrswgLasEdhEK3NiTb5NaakcFIlx
 nCaEqiIY9QzCU2dHqm9WR34VrsKBsOu+qaPjIdfYl/u8qLHa2UatYIB
X-Developer-Key: i=0x200kb@gmail.com; a=ed25519;
 pk=JxrXstI7t0Ch0PtgQy9T7B6frkqCxfLPD8H4RK9kxxU=
X-Endpoint-Received: by B4 Relay for 0x200kb@gmail.com/lumia-b4 with auth_id=1779
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

btqcomsmd_probe() opens the APPS_RIVA_BT_ACL and APPS_RIVA_BT_CMD RPMsg
channels with btq as callback private data before calling hci_alloc_dev()
and assigning btq->hdev. Because qcom_wcnss_open_channel() immediately
exposes the endpoints to incoming traffic from WCNSS/RIVA, an early
packet delivered during boot or remoteproc recovery invokes
btqcomsmd_recv() while btq->hdev is still NULL.

Allocate and initialize hci_dev and assign btq->hdev before opening the
ACL and CMD channels. This also simplifies the probe error path while
preserving the endpoint-before-hci_free_dev teardown order established
by commit f5a427b16e45 ("Bluetooth: btqcomsmd: destroy RPMsg endpoints
before freeing hci_dev").

Tested on Nokia Lumia 1020 (MSM8960 / WCN3660 RIVA).

Fixes: 1511cc750c3d ("Bluetooth: Introduce Qualcomm WCNSS SMD based HCI driver")
Cc: stable@vger.kernel.org
Signed-off-by: Bin Kong <0x200kb@gmail.com>
---
Base: linux-next (next-20261221)

Tool disclosure: an AI coding assistant assisted with investigating
early RIVA RPMsg RX races during recovery and drafting this patch; the
fix was verified on real MSM8960 / WCN3660 hardware (Nokia Lumia 1020
RM-875) running Linux 6.12 and rebased onto linux-next (next-20261221).
---
 drivers/bluetooth/btqcomsmd.c | 41 +++++++++++++++++++----------------------
 1 file changed, 19 insertions(+), 22 deletions(-)

diff --git a/drivers/bluetooth/btqcomsmd.c b/drivers/bluetooth/btqcomsmd.c
index 5a0cd7f88..613de9740 100644
--- a/drivers/bluetooth/btqcomsmd.c
+++ b/drivers/bluetooth/btqcomsmd.c
@@ -150,23 +150,9 @@ static int btqcomsmd_probe(struct platform_device *pdev)
 
 	wcnss = dev_get_drvdata(pdev->dev.parent);
 
-	btq->acl_channel = qcom_wcnss_open_channel(wcnss, "APPS_RIVA_BT_ACL",
-						   btqcomsmd_acl_callback, btq);
-	if (IS_ERR(btq->acl_channel))
-		return PTR_ERR(btq->acl_channel);
-
-	btq->cmd_channel = qcom_wcnss_open_channel(wcnss, "APPS_RIVA_BT_CMD",
-						   btqcomsmd_cmd_callback, btq);
-	if (IS_ERR(btq->cmd_channel)) {
-		ret = PTR_ERR(btq->cmd_channel);
-		goto destroy_acl_channel;
-	}
-
 	hdev = hci_alloc_dev();
-	if (!hdev) {
-		ret = -ENOMEM;
-		goto destroy_cmd_channel;
-	}
+	if (!hdev)
+		return -ENOMEM;
 
 	hci_set_drvdata(hdev, btq);
 	btq->hdev = hdev;
@@ -179,23 +165,34 @@ static int btqcomsmd_probe(struct platform_device *pdev)
 	hdev->setup = btqcomsmd_setup;
 	hdev->set_bdaddr = btqcomsmd_set_bdaddr;
 
+	btq->acl_channel = qcom_wcnss_open_channel(wcnss, "APPS_RIVA_BT_ACL",
+						   btqcomsmd_acl_callback, btq);
+	if (IS_ERR(btq->acl_channel)) {
+		ret = PTR_ERR(btq->acl_channel);
+		goto hci_free_dev;
+	}
+
+	btq->cmd_channel = qcom_wcnss_open_channel(wcnss, "APPS_RIVA_BT_CMD",
+						   btqcomsmd_cmd_callback, btq);
+	if (IS_ERR(btq->cmd_channel)) {
+		ret = PTR_ERR(btq->cmd_channel);
+		goto destroy_acl_channel;
+	}
+
 	ret = hci_register_dev(hdev);
 	if (ret < 0)
-		goto hci_free_dev;
+		goto destroy_cmd_channel;
 
 	platform_set_drvdata(pdev, btq);
 
 	return 0;
 
-hci_free_dev:
-	rpmsg_destroy_ept(btq->cmd_channel);
-	rpmsg_destroy_ept(btq->acl_channel);
-	hci_free_dev(hdev);
-	return ret;
 destroy_cmd_channel:
 	rpmsg_destroy_ept(btq->cmd_channel);
 destroy_acl_channel:
 	rpmsg_destroy_ept(btq->acl_channel);
+hci_free_dev:
+	hci_free_dev(hdev);
 
 	return ret;
 }

---
base-commit: 742bc5bf1c12d4ca86de3d45fc3347781332dd54
change-id: 20261227-lumia-08-btqcomsmd-probe-2275ee465372

Best regards,
--  
Bin Kong <0x200kb@gmail.com>

