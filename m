From: Manivannan Sadhasivam <manivannan.sadhasivam@oss.qualcomm.com>
Date: Wed, 02 Dec 2026 09:43:57 +0100
Subject: [PATCH 2/2] bus: mhi: host: pci_generic: Use
 mhi_pm_suspend_force() for system suspend
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261202-mhi-suspend-fix-v1-2-451bdce5733c@oss.qualcomm.com>
References: <20261202-mhi-suspend-fix-v1-0-451bdce5733c@oss.qualcomm.com>
In-Reply-To: <20261202-mhi-suspend-fix-v1-0-451bdce5733c@oss.qualcomm.com>
To: Manivannan Sadhasivam <mani@kernel.org>, 
 Jeff Hugo <jeff.hugo@oss.qualcomm.com>, 
 Loic Poulain <loic.poulain@oss.qualcomm.com>
Cc: mhi@lists.linux.dev, linux-arm-msm@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Abel Vesa <abel.vesa@oss.qualcomm.com>, 
 Len Brown <len.brown@intel.com>, 
 Manivannan Sadhasivam <manivannan.sadhasivam@oss.qualcomm.com>, 
 stable@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=3598;
 i=manivannan.sadhasivam@oss.qualcomm.com; h=from:subject:message-id;
 bh=q3ifJVit24Sm/Z3Obz85uNlKVkY0bGZ/h7BjLLRgm4I=;
 b=owEBbQGS/pANAwAKAVWfEeb+kc71AcsmYgBrD9pSjdTJ6Tw5hEShrlkPV95nPZ796FJrvb303
 267nhiVzeeJATMEAAEKAB0WIQRnpUMqgUjL2KRYJ5dVnxHm/pHO9QUCaw/aUgAKCRBVnxHm/pHO
 9eowB/9xPMLIvte/3Jdi0DbNVsgBTFHYcB3wGlx0s2YdGYYCMrDuWfukzB7cEw9VlFM9np2HHC4
 W1Yu4tsyt4A9B3wyncCf5nyZj+UK932h6YxMbMrM8Tych9uzQu454VlDUeXHY9hfC2OnGZN0pVu
 EdWNV0dhsubvEPM5JBeffN+fdYypWKKX0VhRe6ckr8oRGjhQ5EqEgrM3n1eF969mg3oo17GhRxJ
 7l26/qgSbYZ+T1pPPlHZzKoghdHRHzlOoBAlMpPVCqyFMcxABoZPNLWzx090xqdSIuUA6n10Moq
 UgVdmF79WOWnX8TLGTE+y1YwQv27oQaTOBQpIEfaQ6pMUjMc
X-Developer-Key: i=manivannan.sadhasivam@oss.qualcomm.com; a=openpgp;
 fpr=C668AEC3C3188E4C611465E7488550E901166008
X-Endpoint-Received: by B4 Relay for manivannan.sadhasivam@oss.qualcomm.com/default with auth_id=461
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

System suspend reuses the runtime suspend callback, so it inherits the
-EBUSY abort of mhi_pm_suspend() when the device has asserted WAKE or has
packets pending to be transferred. While aborting works fine for runtime
suspend, it is a disaster for system suspend, because a single driver
aborting suspend aborts the entire suspend process. This is what happens on
Qcom Glymur based laptops and Lenovo Thinkpad T16 laptops, where a failed
MHI modem suspend aborts the whole system suspend:

  mhi-pci-generic 0006:01:00.0: failed to suspend device: -16
  mhi-pci-generic 0006:01:00.0: PM: failed to suspend async: error -16

To fix this issue, make use of the new API mhi_pm_suspend_force() during
system suspend and continue using mhi_pm_suspend() during runtime suspend.
To achieve this, split the common part of the suspend code into
__mhi_pci_suspend() helper with the 'force' argument. And set this argument
to true during system suspend and false during runtime suspend.

If the mhi_pm_suspend_force() API returns an error for any reason, continue
the system suspend as there is nothing more the driver can do. Later during
resume, the device will be recovered if needed.

Reported-by: Len Brown <len.brown@intel.com>
Closes: https://bugzilla.kernel.org/show_bug.cgi?id=220020
Reported-by: Abel Vesa <abel.vesa@oss.qualcomm.com>
Fixes: d3800c1dce24 ("bus: mhi: pci_generic: Add support for runtime PM")
Signed-off-by: Manivannan Sadhasivam <manivannan.sadhasivam@oss.qualcomm.com>
Cc: stable@vger.kernel.org
---
 drivers/bus/mhi/host/pci_generic.c | 18 +++++++++++++-----
 1 file changed, 13 insertions(+), 5 deletions(-)

diff --git a/drivers/bus/mhi/host/pci_generic.c b/drivers/bus/mhi/host/pci_generic.c
index b1938c55ffda..9eb7dbb68d2e 100644
--- a/drivers/bus/mhi/host/pci_generic.c
+++ b/drivers/bus/mhi/host/pci_generic.c
@@ -1694,7 +1694,7 @@ static const struct pci_error_handlers mhi_pci_err_handler = {
 	.reset_done = mhi_pci_reset_done,
 };
 
-static int  __maybe_unused mhi_pci_runtime_suspend(struct device *dev)
+static int __mhi_pci_suspend(struct device *dev, bool force)
 {
 	struct pci_dev *pdev = to_pci_dev(dev);
 	struct mhi_pci_device *mhi_pdev = dev_get_drvdata(dev);
@@ -1714,11 +1714,14 @@ static int  __maybe_unused mhi_pci_runtime_suspend(struct device *dev)
 		goto pci_suspend; /* Nothing to do at MHI level */
 
 	/* Transition to M3 state */
-	err = mhi_pm_suspend(mhi_cntrl);
+	err = force ? mhi_pm_suspend_force(mhi_cntrl) : mhi_pm_suspend(mhi_cntrl);
 	if (err) {
 		dev_err(&pdev->dev, "failed to suspend device: %d\n", err);
-		clear_bit(MHI_PCI_DEV_SUSPENDED, &mhi_pdev->status);
-		return -EBUSY;
+		/* For system suspend, sleep anyway and recover on resume */
+		if (!force) {
+			clear_bit(MHI_PCI_DEV_SUSPENDED, &mhi_pdev->status);
+			return -EBUSY;
+		}
 	}
 
 pci_suspend:
@@ -1728,6 +1731,11 @@ static int  __maybe_unused mhi_pci_runtime_suspend(struct device *dev)
 	return 0;
 }
 
+static int __maybe_unused mhi_pci_runtime_suspend(struct device *dev)
+{
+	return __mhi_pci_suspend(dev, false);
+}
+
 static int __maybe_unused mhi_pci_runtime_resume(struct device *dev)
 {
 	struct pci_dev *pdev = to_pci_dev(dev);
@@ -1780,7 +1788,7 @@ static int __maybe_unused mhi_pci_runtime_resume(struct device *dev)
 static int  __maybe_unused mhi_pci_suspend(struct device *dev)
 {
 	pm_runtime_disable(dev);
-	return mhi_pci_runtime_suspend(dev);
+	return __mhi_pci_suspend(dev, true);
 }
 
 static int __maybe_unused mhi_pci_resume(struct device *dev)

-- 
2.43.0

