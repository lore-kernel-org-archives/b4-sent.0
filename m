From: Qianyou Wu <qianywu@gmail.com>
To: Marcel Holtmann <marcel@holtmann.org>, 
 Luiz Augusto von Dentz <luiz.dentz@gmail.com>, 
 linux-bluetooth@vger.kernel.org
Cc: Kiran K <kiran.k@intel.com>, 
 Chandrashekar Devegowda <chandrashekar.devegowda@intel.com>, 
 Qianyou Wu <qianywu@gmail.com>
Subject: [PATCH 2/2] Bluetooth: btintel_pcie: Enable PCIe runtime PM in
 open/close
Date: Thu, 17 Dec 2026 15:45:19 +0800
Message-Id: <20261217-btintel-pcie-ptl-2-1797493497@gmail.com>
In-Reply-To: <20261217-btintel-pcie-ptl-0-1797493497@gmail.com>
References: <20261217-btintel-pcie-ptl-0-1797493497@gmail.com>
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
MIME-Version: 1.0
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797493518; l=4684;
 i=qianywu@gmail.com; s=20261217; h=from:subject:message-id;
 bh=auWv7U/pYHcLgiNxvV54dtrDzflAnb5t36KHwbyiB0s=;
 b=Ll/gXS9Q/zEzu3m//PJtUEhWzbF1jGcTnRzjwsEhDrUsbPtIAu370yxsFFXGhjgnHNKAr6JmV
 WRd1Qfyx1TBDDVeaJTLjkiQCrOP9TB1046HXimOaMbctVE8w12lFxdn
X-Developer-Key: i=qianywu@gmail.com; a=ed25519;
 pk=Nthg+JDZMJ66YGVlWLzIr5xCrxmmrALxLFo1e+2MFcg=
X-Endpoint-Received: by B4 Relay for qianywu@gmail.com/20261217 with auth_id=1905
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Currently btintel_pcie_open() and btintel_pcie_close() are empty stubs
and btintel_pcie_pm_ops lacks runtime PM callbacks, leaving the PCIe
Bluetooth controller permanently in D0 even when Bluetooth is powered
down.

Wire runtime PM into btintel_pcie_open()/close() using a 1000 ms
autosuspend delay, transition operational firmware cleanly to D3hot via
btintel_pcie_set_dxstate(BTINTEL_PCIE_STATE_D3_HOT) during runtime
suspend, and return to D0 on runtime resume. Tested on Intel Panther
Lake 8086:e476: the PCIe function reliably enters D3 on radio power-off
and resumes to D0 on power-on without affecting Wi-Fi.

Signed-off-by: Qianyou Wu <qianywu@gmail.com>
---
 drivers/bluetooth/btintel_pcie.c | 56 +++++++++++++++++++++++++++++---
 1 file changed, 52 insertions(+), 4 deletions(-)

diff --git a/drivers/bluetooth/btintel_pcie.c b/drivers/bluetooth/btintel_pcie.c
index 95a3e3e..63ee6e3 100644
--- a/drivers/bluetooth/btintel_pcie.c
+++ b/drivers/bluetooth/btintel_pcie.c
@@ -12,6 +12,7 @@
 #include <linux/firmware.h>
 #include <linux/overflow.h>
 #include <linux/pci.h>
+#include <linux/pm_runtime.h>
 #include <linux/string.h>
 #include <linux/wait.h>
 #include <linux/delay.h>
@@ -4294,9 +4295,14 @@ exit_error:
 static int btintel_pcie_open(struct hci_dev *hdev)
 {
 	struct btintel_pcie_data *data = hci_get_drvdata(hdev);
+	int err;
 
 	bt_dev_dbg(hdev, "");
 
+	err = pm_runtime_resume_and_get(&data->pdev->dev);
+	if (err < 0)
+		return err;
+
 	/* Fatal error test mode: send the post-setup injection that was
 	 * deferred because HCI was down.
 	 */
@@ -4308,8 +4314,13 @@ static int btintel_pcie_open(struct hci_dev *hdev)
 
 static int btintel_pcie_close(struct hci_dev *hdev)
 {
+	struct btintel_pcie_data *data = hci_get_drvdata(hdev);
+
 	bt_dev_dbg(hdev, "");
 
+	pm_runtime_mark_last_busy(&data->pdev->dev);
+	pm_runtime_put_autosuspend(&data->pdev->dev);
+
 	return 0;
 }
 
@@ -5422,9 +5433,18 @@ static int btintel_pcie_probe(struct pci_dev *pdev,
 	if (err)
 		goto exit_error;
 
+	pm_runtime_set_autosuspend_delay(&pdev->dev, 1000);
+	pm_runtime_use_autosuspend(&pdev->dev);
+
 	err = btintel_pcie_setup_hdev(data);
-	if (err)
+	if (err) {
+		pm_runtime_dont_use_autosuspend(&pdev->dev);
 		goto exit_error;
+	}
+
+	pm_runtime_mark_last_busy(&pdev->dev);
+	pm_runtime_allow(&pdev->dev);
+	pm_runtime_put_autosuspend(&pdev->dev);
 
 	data->yoyo.hdev = data->hdev;
 	bt_dev_dbg(data->hdev, "cnvi: 0x%8.8x cnvr: 0x%8.8x", data->cnvi,
@@ -5460,6 +5480,10 @@ static void btintel_pcie_remove(struct pci_dev *pdev)
 		return;
 	}
 
+	pm_runtime_forbid(&pdev->dev);
+	pm_runtime_get_sync(&pdev->dev);
+	pm_runtime_dont_use_autosuspend(&pdev->dev);
+
 	/* Permanently block all dump triggers and drain the workers before
 	 * tearing down. Must run before disable_work_sync(&reset_work) so
 	 * the disable counters stay >= 1 even after reset_work()'s
@@ -5969,13 +5993,37 @@ static int btintel_pcie_thaw(struct device *dev)
 	return btintel_pcie_resume_event(dev, PMSG_THAW);
 }
 
+static int btintel_pcie_runtime_suspend(struct device *dev)
+{
+	struct pci_dev *pdev = to_pci_dev(dev);
+	struct btintel_pcie_data *data = pci_get_drvdata(pdev);
+
+	if (test_bit(BTINTEL_PCIE_CORE_HALTED, &data->flags) ||
+	    test_bit(BTINTEL_PCIE_RECOVERY_IN_PROGRESS, &data->flags))
+		return -EBUSY;
+
+	if (data->alive_intr_ctxt != BTINTEL_PCIE_D0)
+		return -EBUSY;
+
+	return btintel_pcie_set_dxstate(data, BTINTEL_PCIE_STATE_D3_HOT);
+}
+
+static int btintel_pcie_runtime_resume(struct device *dev)
+{
+	struct pci_dev *pdev = to_pci_dev(dev);
+	struct btintel_pcie_data *data = pci_get_drvdata(pdev);
+
+	return btintel_pcie_set_dxstate(data, BTINTEL_PCIE_STATE_D0);
+}
+
 static const struct dev_pm_ops btintel_pcie_pm_ops = {
-	.suspend = btintel_pcie_suspend,
-	.resume = btintel_pcie_resume,
+	SYSTEM_SLEEP_PM_OPS(btintel_pcie_suspend, btintel_pcie_resume)
 	.freeze = btintel_pcie_freeze,
 	.thaw = btintel_pcie_thaw,
 	.poweroff = btintel_pcie_hibernate,
 	.restore = btintel_pcie_restore,
+	RUNTIME_PM_OPS(btintel_pcie_runtime_suspend,
+		       btintel_pcie_runtime_resume, NULL)
 };
 
 static struct pci_driver btintel_pcie_driver = {
@@ -5983,7 +6031,7 @@ static struct pci_driver btintel_pcie_driver = {
 	.id_table = btintel_pcie_table,
 	.probe = btintel_pcie_probe,
 	.remove = btintel_pcie_remove,
-	.driver.pm = pm_sleep_ptr(&btintel_pcie_pm_ops),
+	.driver.pm = pm_ptr(&btintel_pcie_pm_ops),
 	.dev_groups = btintel_pcie_groups,
 #ifdef CONFIG_DEV_COREDUMP
 	.driver.coredump = btintel_pcie_coredump
-- 
2.56.1


