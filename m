From: Manivannan Sadhasivam <manivannan.sadhasivam@oss.qualcomm.com>
Date: Tue, 15 Dec 2026 14:02:04 +0530
Subject: [PATCH v3 2/5] Bluetooth: btnxpuart: Add auxiliary driver for PCIe
 M.2 modules
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261215-pci-m2-bt-rework-v3-2-f4b4640f886c@oss.qualcomm.com>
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
 Manivannan Sadhasivam <manivannan.sadhasivam@oss.qualcomm.com>, 
 Sherry Sun <sherry.sun@nxp.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=11458;
 i=manivannan.sadhasivam@oss.qualcomm.com; h=from:subject:message-id;
 bh=+nD2bQpyrNdLvIdOq/WJAtEzz/RnWokk3ChWzi46Foo=;
 b=owEBbQGS/pANAwAKAVWfEeb+kc71AcsmYgBrIPsFMlLE9fhdD7PFB8mjLOvQUQ7c7iYCU92Fw
 9Of+dCsJSSJATMEAAEKAB0WIQRnpUMqgUjL2KRYJ5dVnxHm/pHO9QUCayD7BQAKCRBVnxHm/pHO
 9burB/9H05Qb5FT6k1UXJpFtLeC1NdS3X2Ly9Ao4nyBGiO1iwSxp2ul9yIIZ/jfkJHkzLAXvuc2
 noVO5v4sUXaTVWd2k/gJze+M4L4hDnfZQeB8ugblEF/jFxVZ75UEqp8nSEiJf/F7V3xtUmLVe9I
 xLu4DHwLxrR1YWMpx1sDAbNpql+cYO3+2RK2o5Pmwdxs7SEyPFGgCeY/8AlRsUjyiRSgSqne4i3
 7gvHCpeZYk+DP/U83bECHfZS2bMOyk1J2NRzkbx0fAMyYVRilr+78p2IQJGvv6mo9uFmZlt7I5k
 S5O3SGl1VjERBPvOXtwl3ml15OKf29iu8yHGm5SuBp/hBIJI
X-Developer-Key: i=manivannan.sadhasivam@oss.qualcomm.com; a=openpgp;
 fpr=C668AEC3C3188E4C611465E7488550E901166008
X-Endpoint-Received: by B4 Relay for manivannan.sadhasivam@oss.qualcomm.com/default with auth_id=461
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The 88W8987 combo module exposes Bluetooth over UART. Since this module is
attached over PCIe, it is not described in firmware like devicetree. So it
is discovered at runtime over PCIe by the power sequencing driver, which
allocates the UART serdev and creates an auxiliary device carrying that
transport and the power sequencing target to power up the Bluetooth
function.

Add an auxiliary driver that binds to this device. It reuses the serdev
provided by the producer, brings up the controller through the existing
UART transport with nxp_register_dev() and drives power through the
sequencer obtained with pwrseq_get().

Factor the HCI device setup and teardown shared with the serdev probe into
helpers so both paths register the same controller.

Give the auxiliary driver the same PM and coredump callbacks the serdev
driver carries. The auxiliary bus has no bus level PM ops and never
consults the .suspend and .resume members of struct auxiliary_driver, so
.driver.pm is the only way to get a suspend callback. Without it nothing
would put the chip into PS_STATE_SLEEP on system suspend, arm the wakeup
IRQ where a wakeup source is present, or restore PS_STATE_AWAKE on resume
for an M.2 module. nxp_serdev_suspend(), nxp_serdev_resume() and
nxp_serdev_coredump() already take their driver data with
dev_get_drvdata(), so they are reused as they are.

Tested-by: Sherry Sun <sherry.sun@nxp.com>
Signed-off-by: Manivannan Sadhasivam <manivannan.sadhasivam@oss.qualcomm.com>
---
 drivers/bluetooth/Kconfig     |   1 +
 drivers/bluetooth/btnxpuart.c | 214 ++++++++++++++++++++++++++++++++----------
 2 files changed, 166 insertions(+), 49 deletions(-)

diff --git a/drivers/bluetooth/Kconfig b/drivers/bluetooth/Kconfig
index c77f526495e5..7bf159ca4cf6 100644
--- a/drivers/bluetooth/Kconfig
+++ b/drivers/bluetooth/Kconfig
@@ -468,6 +468,7 @@ config BT_NXPUART
 	select BT_HCIUART_H4
 	select CRC32
 	select CRC8
+	select AUXILIARY_BUS
 	help
 	  NXP is serial driver required for NXP Bluetooth
 	  devices with UART interface.
diff --git a/drivers/bluetooth/btnxpuart.c b/drivers/bluetooth/btnxpuart.c
index 5c730e336114..482992e64477 100644
--- a/drivers/bluetooth/btnxpuart.c
+++ b/drivers/bluetooth/btnxpuart.c
@@ -7,10 +7,12 @@
 #include <linux/module.h>
 #include <linux/kernel.h>
 
+#include <linux/auxiliary_bus.h>
 #include <linux/serdev.h>
 #include <linux/of.h>
 #include <linux/of_graph.h>
 #include <linux/pwrseq/consumer.h>
+#include <linux/pwrseq/pcie-m2-bt.h>
 #include <linux/skbuff.h>
 #include <linux/unaligned.h>
 #include <linux/firmware.h>
@@ -212,7 +214,7 @@ struct btnxpuart_dev {
 	bool helper_downloaded;
 
 	struct ps_data psdata;
-	struct btnxpuart_data *nxp_data;
+	const struct btnxpuart_data *nxp_data;
 	struct pwrseq_desc *pwrseq;
 	struct reset_control *pdn;
 	struct hci_uart hu;
@@ -961,7 +963,7 @@ static int nxp_recv_chip_ver_v1(struct hci_dev *hdev, struct sk_buff *skb)
 static int nxp_recv_fw_req_v1(struct hci_dev *hdev, struct sk_buff *skb)
 {
 	struct btnxpuart_dev *nxpdev = hci_get_drvdata(hdev);
-	struct btnxpuart_data *nxp_data = nxpdev->nxp_data;
+	const struct btnxpuart_data *nxp_data = nxpdev->nxp_data;
 	struct v1_data_req *req;
 	__u16 len;
 
@@ -1840,20 +1842,14 @@ static bool nxp_m2_connector_is_available(struct device *dev)
 	return remote && of_device_is_available(remote);
 }
 
-static int nxp_serdev_probe(struct serdev_device *serdev)
+static int nxp_register_dev(struct btnxpuart_dev *nxpdev)
 {
+	struct serdev_device *serdev = nxpdev->serdev;
+	struct device *dev = &serdev->dev;
 	struct hci_dev *hdev;
-	struct btnxpuart_dev *nxpdev;
 	bdaddr_t ba = {0};
 	int err;
 
-	nxpdev = devm_kzalloc(&serdev->dev, sizeof(*nxpdev), GFP_KERNEL);
-	if (!nxpdev)
-		return -ENOMEM;
-
-	nxpdev->nxp_data = (struct btnxpuart_data *)device_get_match_data(&serdev->dev);
-
-	nxpdev->serdev = serdev;
 	serdev_device_set_drvdata(serdev, nxpdev);
 
 	serdev_device_set_client_ops(serdev, &btnxpuart_client_ops);
@@ -1864,18 +1860,17 @@ static int nxp_serdev_probe(struct serdev_device *serdev)
 	init_waitqueue_head(&nxpdev->fw_dnld_done_wait_q);
 	init_waitqueue_head(&nxpdev->check_boot_sign_wait_q);
 
-	device_property_read_u32(&nxpdev->serdev->dev, "fw-init-baudrate",
+	device_property_read_u32(dev, "fw-init-baudrate",
 				 &nxpdev->fw_init_baudrate);
 	if (!nxpdev->fw_init_baudrate)
 		nxpdev->fw_init_baudrate = FW_INIT_BAUDRATE;
 
-	device_property_read_u32(&nxpdev->serdev->dev, "max-speed",
-				 &nxpdev->secondary_baudrate);
+	device_property_read_u32(dev, "max-speed", &nxpdev->secondary_baudrate);
 	if (!nxpdev->secondary_baudrate ||
 	    (nxpdev->secondary_baudrate != HCI_NXP_SEC_BAUDRATE_3M &&
 	     nxpdev->secondary_baudrate != HCI_NXP_SEC_BAUDRATE_4M)) {
 		if (nxpdev->secondary_baudrate)
-			dev_err(&serdev->dev,
+			dev_err(dev,
 				"Invalid max-speed. Using default 3000000.");
 		nxpdev->secondary_baudrate = HCI_NXP_SEC_BAUDRATE_3M;
 	}
@@ -1884,36 +1879,11 @@ static int nxp_serdev_probe(struct serdev_device *serdev)
 
 	crc8_populate_msb(crc8_table, POLYNOMIAL8);
 
-	nxpdev->pdn = devm_reset_control_get_optional_shared(&serdev->dev, NULL);
-	if (IS_ERR(nxpdev->pdn))
-		return PTR_ERR(nxpdev->pdn);
-
-	err = devm_regulator_get_enable(&serdev->dev, "vcc");
-	if (err) {
-		dev_err(&serdev->dev, "Failed to enable vcc regulator\n");
-		return err;
-	}
-
-	if (nxp_m2_connector_is_available(&serdev->ctrl->dev)) {
-		struct pwrseq_desc *pwrseq;
-
-		pwrseq = pwrseq_get(&serdev->ctrl->dev, "uart");
-		if (IS_ERR(pwrseq))
-			return dev_err_probe(&serdev->dev, PTR_ERR(pwrseq),
-					     "failed to get pwrseq\n");
-
-		nxpdev->pwrseq = pwrseq;
-		err = pwrseq_enable(pwrseq);
-		if (err)
-			goto err_pwrseq_put;
-	}
-
 	/* Initialize and register HCI device */
 	hdev = hci_alloc_dev();
 	if (!hdev) {
-		dev_err(&serdev->dev, "Can't allocate HCI device\n");
-		err = -ENOMEM;
-		goto err_pwrseq_put;
+		dev_err(dev, "Can't allocate HCI device\n");
+		return -ENOMEM;
 	}
 
 	reset_control_deassert(nxpdev->pdn);
@@ -1936,17 +1906,16 @@ static int nxp_serdev_probe(struct serdev_device *serdev)
 	hdev->wakeup = nxp_wakeup;
 	hdev->reset = nxp_reset;
 	hdev->set_bdaddr = nxp_set_bdaddr;
-	SET_HCIDEV_DEV(hdev, &serdev->dev);
+	SET_HCIDEV_DEV(hdev, dev);
 
-	device_property_read_u8_array(&nxpdev->serdev->dev,
-				      "local-bd-address",
+	device_property_read_u8_array(dev, "local-bd-address",
 				      (u8 *)&ba, sizeof(ba));
 	if (bacmp(&ba, BDADDR_ANY))
 		hci_set_quirk(hdev, HCI_QUIRK_USE_BDADDR_PROPERTY);
 
 	err = hci_register_dev(hdev);
 	if (err < 0) {
-		dev_err(&serdev->dev, "Can't register HCI device\n");
+		dev_err(dev, "Can't register HCI device\n");
 		goto probe_fail;
 	}
 
@@ -1965,15 +1934,64 @@ static int nxp_serdev_probe(struct serdev_device *serdev)
 probe_fail:
 	reset_control_assert(nxpdev->pdn);
 	hci_free_dev(hdev);
+
+	return err;
+}
+
+static int nxp_serdev_probe(struct serdev_device *serdev)
+{
+	struct device *dev = &serdev->dev;
+	struct btnxpuart_dev *nxpdev;
+	int err;
+
+	nxpdev = devm_kzalloc_obj(dev, *nxpdev);
+	if (!nxpdev)
+		return -ENOMEM;
+
+	nxpdev->nxp_data = device_get_match_data(dev);
+	if (!nxpdev->nxp_data)
+		return -ENODATA;
+
+	nxpdev->serdev = serdev;
+
+	nxpdev->pdn = devm_reset_control_get_optional_shared(dev, NULL);
+	if (IS_ERR(nxpdev->pdn))
+		return PTR_ERR(nxpdev->pdn);
+
+	err = devm_regulator_get_enable(dev, "vcc");
+	if (err) {
+		dev_err(dev, "Failed to enable vcc regulator\n");
+		return err;
+	}
+
+	if (nxp_m2_connector_is_available(&serdev->ctrl->dev)) {
+		struct pwrseq_desc *pwrseq;
+
+		pwrseq = pwrseq_get(&serdev->ctrl->dev, "uart");
+		if (IS_ERR(pwrseq))
+			return dev_err_probe(&serdev->dev, PTR_ERR(pwrseq),
+					     "failed to get pwrseq\n");
+
+		nxpdev->pwrseq = pwrseq;
+		err = pwrseq_enable(pwrseq);
+		if (err)
+			goto err_pwrseq_put;
+	}
+
+	err = nxp_register_dev(nxpdev);
+	if (err)
+		goto err_pwrseq_put;
+
+	return 0;
+
 err_pwrseq_put:
 	if (nxpdev->pwrseq)
 		pwrseq_put(nxpdev->pwrseq);
 	return err;
 }
 
-static void nxp_serdev_remove(struct serdev_device *serdev)
+static void __nxp_remove(struct btnxpuart_dev *nxpdev)
 {
-	struct btnxpuart_dev *nxpdev = serdev_device_get_drvdata(serdev);
 	struct hci_dev *hdev = nxpdev->hdev;
 
 	if (is_fw_downloading(nxpdev)) {
@@ -2000,6 +2018,61 @@ static void nxp_serdev_remove(struct serdev_device *serdev)
 	hci_free_dev(hdev);
 }
 
+static void nxp_serdev_remove(struct serdev_device *serdev)
+{
+	struct btnxpuart_dev *nxpdev = serdev_device_get_drvdata(serdev);
+
+	__nxp_remove(nxpdev);
+}
+
+static int nxp_bt_aux_probe(struct auxiliary_device *adev,
+			    const struct auxiliary_device_id *id)
+{
+	struct pcie_m2_bt_auxdev *bt_auxdev = to_pcie_m2_bt_auxdev(adev);
+	struct device *dev = &adev->dev;
+	struct btnxpuart_dev *nxpdev;
+	struct pwrseq_desc *pwrseq;
+	int err;
+
+	nxpdev = devm_kzalloc_obj(dev, *nxpdev);
+	if (!nxpdev)
+		return -ENOMEM;
+
+	nxpdev->nxp_data = (const struct btnxpuart_data *)id->driver_data;
+	if (!nxpdev->nxp_data)
+		return -ENODATA;
+
+	nxpdev->serdev = bt_auxdev->serdev;
+	auxiliary_set_drvdata(adev, nxpdev);
+
+	pwrseq = pwrseq_get(dev, bt_auxdev->pwrseq_target);
+	if (IS_ERR(pwrseq))
+		return dev_err_probe(dev, PTR_ERR(pwrseq),
+				     "failed to get pwrseq\n");
+
+	nxpdev->pwrseq = pwrseq;
+	err = pwrseq_enable(pwrseq);
+	if (err)
+		goto err_pwrseq_put;
+
+	err = nxp_register_dev(nxpdev);
+	if (err)
+		goto err_pwrseq_put;
+
+	return 0;
+
+err_pwrseq_put:
+	pwrseq_put(nxpdev->pwrseq);
+	return err;
+}
+
+static void nxp_bt_aux_remove(struct auxiliary_device *adev)
+{
+	struct btnxpuart_dev *nxpdev = auxiliary_get_drvdata(adev);
+
+	__nxp_remove(nxpdev);
+}
+
 static int __maybe_unused nxp_serdev_suspend(struct device *dev)
 {
 	struct btnxpuart_dev *nxpdev = dev_get_drvdata(dev);
@@ -2075,7 +2148,50 @@ static struct serdev_device_driver nxp_serdev_driver = {
 	},
 };
 
-module_serdev_device_driver(nxp_serdev_driver);
+static const struct auxiliary_device_id nxp_bt_aux_id_table[] = {
+	{
+		.name = "pwrseq_pcie_m2.88w8987-bt",
+		.driver_data = (kernel_ulong_t)&w8987_data,
+	},
+	{ }
+};
+MODULE_DEVICE_TABLE(auxiliary, nxp_bt_aux_id_table);
+
+static struct auxiliary_driver nxp_bt_aux_driver = {
+	.name = "nxp_bt",
+	.probe = nxp_bt_aux_probe,
+	.remove = nxp_bt_aux_remove,
+	.id_table = nxp_bt_aux_id_table,
+	.driver = {
+		.pm = &nxp_pm_ops,
+#ifdef CONFIG_DEV_COREDUMP
+		.coredump = nxp_serdev_coredump,
+#endif
+	},
+};
+
+static int __init nxp_bt_init(void)
+{
+	int err;
+
+	err = serdev_device_driver_register(&nxp_serdev_driver);
+	if (err)
+		return err;
+
+	err = auxiliary_driver_register(&nxp_bt_aux_driver);
+	if (err)
+		serdev_device_driver_unregister(&nxp_serdev_driver);
+
+	return err;
+}
+module_init(nxp_bt_init);
+
+static void __exit nxp_bt_exit(void)
+{
+	auxiliary_driver_unregister(&nxp_bt_aux_driver);
+	serdev_device_driver_unregister(&nxp_serdev_driver);
+}
+module_exit(nxp_bt_exit);
 
 MODULE_AUTHOR("Neeraj Sanjay Kale <neeraj.sanjaykale@nxp.com>");
 MODULE_DESCRIPTION("NXP Bluetooth Serial driver");

-- 
2.53.0

