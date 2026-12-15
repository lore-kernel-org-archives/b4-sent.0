From: Manivannan Sadhasivam <manivannan.sadhasivam@oss.qualcomm.com>
Date: Tue, 15 Dec 2026 14:02:06 +0530
Subject: [PATCH v3 4/5] Bluetooth: hci_qca: Drop serdev based M.2 power
 sequencing code
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261215-pci-m2-bt-rework-v3-4-f4b4640f886c@oss.qualcomm.com>
References: <20261215-pci-m2-bt-rework-v3-0-f4b4640f886c@oss.qualcomm.com>
In-Reply-To: <20261215-pci-m2-bt-rework-v3-0-f4b4640f886c@oss.qualcomm.com>
To: Marcel Holtmann <marcel@holtmann.org>, 
 Luiz Augusto von Dentz <luiz.dentz@gmail.com>, 
 Bartosz Golaszewski <brgl@kernel.org>, 
 Manivannan Sadhasivam <mani@kernel.org>, Song Xue <song.xue_1@nxp.com>, 
 Alex Zhou <alex.zhou@nxp.com>, Amitkumar Karwar <amitkumar.karwar@nxp.com>, 
 Neeraj Kale <neeraj.sanjaykale@nxp.com>, 
 Philipp Zabel <p.zabel@pengutronix.de>
Cc: linux-kernel@vger.kernel.org, linux-bluetooth@vger.kernel.org, 
 linux-arm-msm@vger.kernel.org, linux-pci@vger.kernel.org, 
 linux-pm@vger.kernel.org, Wei Deng <wei.deng@oss.qualcomm.com>, 
 Andy Shevchenko <andriy.shevchenko@linux.intel.com>, 
 Rahul Samana <rahul.samana@oss.qualcomm.com>, 
 Loic Poulain <loic.poulain@oss.qualcomm.com>, 
 Manivannan Sadhasivam <manivannan.sadhasivam@oss.qualcomm.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=3803;
 i=manivannan.sadhasivam@oss.qualcomm.com; h=from:subject:message-id;
 bh=VFzx1F/g1FN8AfLS1TxrxTE0TPW11/mr9gVs75p5zKI=;
 b=owEBbQGS/pANAwAKAVWfEeb+kc71AcsmYgBrIPsG7T6Xt8AKWAaRJ+eFvcTfneQTW8tO6GbKx
 5xgbk7dH7eJATMEAAEKAB0WIQRnpUMqgUjL2KRYJ5dVnxHm/pHO9QUCayD7BgAKCRBVnxHm/pHO
 9RwwB/9JyJgYRlD1IG2DBCrm/zPTJjYZiPcXGo5ie+2YEca8UYvgll4WH8+yigMwzr91il1fshs
 RkwuGeq/JUeBP0g/eUUG1CSH/Dr+BPofTnyEZk5zzhSYibDegkHF5EQITUMQmehu9E/K5NfFD+n
 do9Iqrdu1HS3E1EjOBgVDqCl9CsMbwxDDbCBsySla3kyyBqXvk14745368/kEl9bgiXEYsg3qc5
 FdmppS6G7SDl2C8CVtQ5mSxs9gL7hH1INt09yM2UYBOnJdWKWB3pCWNBunUiDJ7mavxcMmEMsHN
 K+Urxr5DDdhAow2Vbt/1tRPah+O0WUgFqSurcgwefkmO4vpG
X-Developer-Key: i=manivannan.sadhasivam@oss.qualcomm.com; a=openpgp;
 fpr=C668AEC3C3188E4C611465E7488550E901166008
X-Endpoint-Received: by B4 Relay for manivannan.sadhasivam@oss.qualcomm.com/default with auth_id=461
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Bluetooth interface in M.2 modules is now enumerated using an auxiliary
device instead of serdev. The power sequencing driver now allocates an
auxiliary device for the Bluetooth interface whenever a compatible
M.2 module shows up over PCIe. And the auxiliary device gets bind to this
hci_qca driver using the existing auxiliary driver matching logic.

Earlier the same modules were brought up by fabricating a bluetooth
node under the UART controller, so that the serdev bus matched this
driver, and qca_serdev_probe grabbed the "uart" sequencer when the M.2
connector was reachable over the OF graph. That node is no longer
created, so the serdev driver never binds for an M.2 module.

Hence, remove the serdev based M.2 power sequencing code.

Tested-by: Wei Deng <wei.deng@oss.qualcomm.com> # QCC2072 over UART
Signed-off-by: Manivannan Sadhasivam <manivannan.sadhasivam@oss.qualcomm.com>
---
 drivers/bluetooth/hci_qca.c | 56 ---------------------------------------------
 1 file changed, 56 deletions(-)

diff --git a/drivers/bluetooth/hci_qca.c b/drivers/bluetooth/hci_qca.c
index 8bcc484b8af9..7dcc9b088d37 100644
--- a/drivers/bluetooth/hci_qca.c
+++ b/drivers/bluetooth/hci_qca.c
@@ -26,7 +26,6 @@
 #include <linux/gpio/consumer.h>
 #include <linux/module.h>
 #include <linux/of.h>
-#include <linux/of_graph.h>
 #include <linux/acpi.h>
 #include <linux/platform_device.h>
 #include <linux/pwrseq/consumer.h>
@@ -2453,49 +2452,6 @@ static int qca_init_regulators(struct qca_serdev *qcadev,
 	return 0;
 }
 
-/*
- * A BT device attached through an M.2 Key E connector is described by an OF
- * graph link from the serdev controller to the connector node. Resolve the
- * remote endpoint instead of merely testing for the presence of a local
- * 'port', as some device trees carry an unconnected port anchor which must
- * not be mistaken for an M.2 connector.
- */
-static bool qca_serdev_is_m2(struct serdev_device *serdev)
-{
-	struct device_node *connector __free(device_node) =
-		of_graph_get_remote_node(dev_of_node(&serdev->ctrl->dev), 0, 0);
-
-	return !!connector;
-}
-
-static void qca_serdev_put_pwrseq(void *data)
-{
-	pwrseq_put(data);
-}
-
-static int qca_serdev_get_m2_pwrseq(struct qca_serdev *qcadev)
-{
-	struct serdev_device *serdev = qcadev->serdev_hu.serdev;
-	struct pwrseq_desc *pwrseq;
-
-	if (!qca_serdev_is_m2(serdev))
-		return 0;
-
-	/* The pwrseq is looked up on the serdev controller (which holds the
-	 * OF graph to the M.2 connector), but its lifetime must follow this
-	 * serdev consumer device, not the controller. So acquire it with the
-	 * non-devres pwrseq_get() and release it via a devres action bound to
-	 * &serdev->dev instead of using devm_pwrseq_get(&serdev->ctrl->dev).
-	 */
-	pwrseq = pwrseq_get(&serdev->ctrl->dev, "uart");
-	if (IS_ERR(pwrseq))
-		return PTR_ERR(pwrseq);
-
-	qcadev->pwrseq = pwrseq;
-
-	return devm_add_action_or_reset(&serdev->dev, qca_serdev_put_pwrseq, pwrseq);
-}
-
 static int qca_serdev_probe(struct serdev_device *serdev)
 {
 	struct qca_serdev *qcadev;
@@ -2526,17 +2482,6 @@ static int qca_serdev_probe(struct serdev_device *serdev)
 	else
 		qcadev->btsoc_type = QCA_ROME;
 
-	err = qca_serdev_get_m2_pwrseq(qcadev);
-	if (err)
-		return err;
-
-	/*
-	 * A module behind a connector is powered entirely by the
-	 * connector's power sequencer.
-	 */
-	if (qcadev->pwrseq)
-		goto power_ctrl_done;
-
 	switch (qcadev->btsoc_type) {
 	case QCA_WCN3950:
 	case QCA_WCN3988:
@@ -2637,7 +2582,6 @@ static int qca_serdev_probe(struct serdev_device *serdev)
 		}
 	}
 
-power_ctrl_done:
 	if (qcadev->pwrseq) {
 		bt_en_available = pwrseq_is_controllable(qcadev->pwrseq);
 		if (!bt_en_available) {

-- 
2.53.0

