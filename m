From: Qianyou Wu <qianywu@gmail.com>
To: Alexander Usyskin <alexander.usyskin@intel.com>
Cc: Greg Kroah-Hartman <gregkh@linuxfoundation.org>, 
 Arnd Bergmann <arnd@arndb.de>, linux-kernel@vger.kernel.org, 
 Qianyou Wu <qianywu@gmail.com>
Subject: [PATCH] misc: issei: Enable PCI runtime PM autosuspend
Date: Thu, 17 Dec 2026 15:45:27 +0800
Message-Id: <20261217-misc-issei-rpm-1-1797493497@gmail.com>
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
MIME-Version: 1.0
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797493522; l=4986;
 i=qianywu@gmail.com; s=20261217; h=from:subject:message-id;
 bh=uoS03SjI5NldamOCp9t4lZqvuCi/3yBNX/1Jj3ooQ3Y=;
 b=DbyUWj3Qc2ynBH3xLLDR72GE536VXyTUzFk+XmF0+Ii10n41U6Jk3qNQBkvJH6HC5C5s5Z3r9
 kjYZTOcDdUwCZeFPazSTY/2tfA8diR3988EhPlE7t3k5I98IQyG1CFh
X-Developer-Key: i=qianywu@gmail.com; a=ed25519;
 pk=Nthg+JDZMJ66YGVlWLzIr5xCrxmmrALxLFo1e+2MFcg=
X-Endpoint-Received: by B4 Relay for qianywu@gmail.com/20261217 with auth_id=1905
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The Intel Silicon Security Engine Interface (ISSEI) HECI PCI driver
already implements system sleep callbacks (issei_heci_pm_suspend() and
issei_heci_pm_resume()) to tear down and restart the hardware cleanly,
but does not wire up RUNTIME_PM_OPS or allow runtime PM.  As a result, the
PCI function stays permanently in D0 even when no character device
client is open.

Wire RUNTIME_PM_OPS via pm_ptr() and enable 5-second runtime PM
autosuspend in issei_heci_probe() once issei_start() completes.  Balance
runtime PM references during driver unbind and system shutdown in
issei_heci_remove() and issei_heci_shutdown(), and take a parent runtime
PM reference across issei_open() / issei_release() so the hardware
resumes before creating a host client and autosuspends again once the
last file descriptor is closed.  Note that issei_dmam_setup() reuses the
existing dmam_alloc_coherent() buffer when dma->vaddr is non-NULL across
suspend/resume cycles.

Tested on an Intel Panther Lake platform (PCI ID 8086:e45d, Xiaomi
Book Pro 14 2026): 0000:00:18.0 enters D3hot after 5 s idle, wakes to
D0 when /dev/issei0 is opened, returns to D3hot after close, and
survives repeated unbind/rebind cycles without warnings or refcount
imbalance.

Signed-off-by: Qianyou Wu <qianywu@gmail.com>
---
 drivers/misc/issei/cdev.c     | 12 ++++++++++++
 drivers/misc/issei/pci_heci.c | 17 ++++++++++++++++-
 2 files changed, 28 insertions(+), 1 deletion(-)

diff --git a/drivers/misc/issei/cdev.c b/drivers/misc/issei/cdev.c
index b7d65e2..f97e1a9 100644
--- a/drivers/misc/issei/cdev.c
+++ b/drivers/misc/issei/cdev.c
@@ -12,6 +12,7 @@
 #include <linux/list.h>
 #include <linux/module.h>
 #include <linux/mutex.h>
+#include <linux/pm_runtime.h>
 #include <linux/poll.h>
 #include <linux/sched/signal.h>
 #include <linux/slab.h>
@@ -34,6 +35,7 @@ static int issei_open(struct inode *inode, struct file *fp)
 {
 	struct issei_host_client *cl;
 	struct issei_device *idev;
+	int ret;
 
 	xa_lock(&issei_minor_xa);
 	idev = xa_load(&issei_minor_xa, iminor(inode));
@@ -43,8 +45,16 @@ static int issei_open(struct inode *inode, struct file *fp)
 	if (!idev)
 		return -ENODEV;
 
+	ret = pm_runtime_resume_and_get(idev->parent);
+	if (ret < 0) {
+		put_device(&idev->dev);
+		return ret;
+	}
+
 	cl = issei_cl_create(idev, fp);
 	if (IS_ERR(cl)) {
+		pm_runtime_mark_last_busy(idev->parent);
+		pm_runtime_put_autosuspend(idev->parent);
 		put_device(&idev->dev);
 		return PTR_ERR(cl);
 	}
@@ -59,6 +69,8 @@ static int issei_release(struct inode *inode, struct file *fp)
 	struct issei_device *idev = cl->idev;
 
 	issei_cl_remove(cl);
+	pm_runtime_mark_last_busy(idev->parent);
+	pm_runtime_put_autosuspend(idev->parent);
 	put_device(&idev->dev);
 
 	return 0;
diff --git a/drivers/misc/issei/pci_heci.c b/drivers/misc/issei/pci_heci.c
index 86c567a..5150732 100644
--- a/drivers/misc/issei/pci_heci.c
+++ b/drivers/misc/issei/pci_heci.c
@@ -8,11 +8,14 @@
 #include <linux/module.h>
 #include <linux/pci.h>
 #include <linux/pm.h>
+#include <linux/pm_runtime.h>
 
 #include "cdev.h"
 #include "hw_heci.h"
 #include "hw_heci_regs.h"
 
+#define ISSEI_HECI_RPM_TIMEOUT_MS 5000
+
 static int issei_heci_probe(struct pci_dev *pdev, const struct pci_device_id *ent)
 {
 	struct device *dev = &pdev->dev;
@@ -70,6 +73,12 @@ static int issei_heci_probe(struct pci_dev *pdev, const struct pci_device_id *en
 		goto free_irq;
 	}
 
+	pm_runtime_set_autosuspend_delay(dev, ISSEI_HECI_RPM_TIMEOUT_MS);
+	pm_runtime_use_autosuspend(dev);
+	pm_runtime_mark_last_busy(dev);
+	pm_runtime_allow(dev);
+	pm_runtime_put_autosuspend(dev);
+
 	return 0;
 
 free_irq:
@@ -87,15 +96,20 @@ static void issei_heci_shutdown(struct pci_dev *pdev)
 	struct issei_device *idev = pci_get_drvdata(pdev);
 	struct issei_heci_hw *hw = to_heci_hw(idev);
 
+	pm_runtime_get_sync(&pdev->dev);
 	issei_stop(idev);
 
 	idev->ops->irq_disable(idev);
 	free_irq(hw->irq, idev);
 	pci_free_irq_vectors(pdev);
+	pm_runtime_put_noidle(&pdev->dev);
 }
 
 static void issei_heci_remove(struct pci_dev *pdev)
 {
+	pm_runtime_get_noresume(&pdev->dev);
+	pm_runtime_forbid(&pdev->dev);
+	pm_runtime_dont_use_autosuspend(&pdev->dev);
 	issei_heci_shutdown(pdev);
 
 	issei_deregister(pci_get_drvdata(pdev));
@@ -120,6 +134,7 @@ static int issei_heci_pm_resume(struct device *device)
 
 static const struct dev_pm_ops issei_heci_pm_ops = {
 	SYSTEM_SLEEP_PM_OPS(issei_heci_pm_suspend, issei_heci_pm_resume)
+	RUNTIME_PM_OPS(issei_heci_pm_suspend, issei_heci_pm_resume, NULL)
 };
 
 static const struct pci_device_id heci_pci_tbl[] = {
@@ -140,7 +155,7 @@ static struct pci_driver issei_heci_driver = {
 	.remove = issei_heci_remove,
 	.shutdown = issei_heci_shutdown,
 	.driver = {
-		.pm = &issei_heci_pm_ops,
+		.pm = pm_ptr(&issei_heci_pm_ops),
 		.probe_type = PROBE_PREFER_ASYNCHRONOUS,
 	},
 };
-- 
2.56.1


