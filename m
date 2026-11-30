From: Manivannan Sadhasivam <manivannan.sadhasivam@oss.qualcomm.com>
Date: Mon, 30 Nov 2026 17:49:43 +0530
Subject: [PATCH v2 4/5] Bluetooth: hci_qca: Drop serdev based M.2 power
 sequencing code
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261130-pci-m2-bt-rework-v2-4-922fcad88987@oss.qualcomm.com>
References: <20261130-pci-m2-bt-rework-v2-0-922fcad88987@oss.qualcomm.com>
In-Reply-To: <20261130-pci-m2-bt-rework-v2-0-922fcad88987@oss.qualcomm.com>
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
 bh=RZnU/JuDugSA8WpMa/BKiD9x2d+BJwtM5xDQC/d/FBU=;
 b=owEBbQGS/pANAwAKAVWfEeb+kc71AcsmYgBrDWngjglSZ3ODrojoZvMcfp1FrMrLsXd3IVIcB
 u0ZzD0qGcuJATMEAAEKAB0WIQRnpUMqgUjL2KRYJ5dVnxHm/pHO9QUCaw1p4AAKCRBVnxHm/pHO
 9RlQB/9SQDR1sWDJAI/UjsXmkzIQDTMY8MrJugtAWLgrQryArdYc/0WEhFgcrxVRUmHlQh7UB6V
 sD29kwy3ifwqSE3W4DdyYZd9nc7vYq88R7aVpAEL2+WpXTE/2kWDZtc9d9dsGvgVTTPMZKQsiI0
 HWd4xvU6qcHvLD9P7lYIvf53jaxlH4bh60+7d3m4OyvkgPSePFhx7yjrOl3IQ1N1/g7JUN3dAxl
 CN3yTtsoRv+mTqoUz2op/p7DsNL7Ei92nn0OZig+CsMjpx9oCWvPMJ4ZPVls+a6bmszISVEirEa
 uGi+/HJGZ3D1pOj8xfz7Ru9lKV5C9SoiPoD0AC13Ga1cJ+4/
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
index 1212520ab6f0..7599ead74287 100644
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
@@ -2429,49 +2428,6 @@ static int qca_init_regulators(struct qca_serdev *qcadev,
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
@@ -2502,17 +2458,6 @@ static int qca_serdev_probe(struct serdev_device *serdev)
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
@@ -2613,7 +2558,6 @@ static int qca_serdev_probe(struct serdev_device *serdev)
 		}
 	}
 
-power_ctrl_done:
 	if (qcadev->pwrseq) {
 		bt_en_available = pwrseq_is_controllable(qcadev->pwrseq);
 		if (!bt_en_available) {

-- 
2.53.0

