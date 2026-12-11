From: =?utf-8?q?Dawid_Wr=C3=B3bel?= <me@dawidwrobel.com>
Date: Fri, 11 Dec 2026 02:51:13 +0100
Subject: [PATCH RFC 2/7] bus: mhi: host: pci_generic: add a DT-selected
 flashless SDX55M profile
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
Message-Id: <20261211-work-sdx55m-rfc-b4-v1-2-760486466777@dawidwrobel.com>
References: <20261211-work-sdx55m-rfc-b4-v1-0-760486466777@dawidwrobel.com>
In-Reply-To: <20261211-work-sdx55m-rfc-b4-v1-0-760486466777@dawidwrobel.com>
To: Manivannan Sadhasivam <mani@kernel.org>, 
 Jeff Hugo <jeff.hugo@oss.qualcomm.com>, Bjorn Helgaas <bhelgaas@google.com>, 
 Andrew Lunn <andrew+netdev@lunn.ch>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>, 
 Abel Vesa <abelvesa@kernel.org>, 
 =?utf-8?q?Dawid_Wr=C3=B3bel?= <me@dawidwrobel.com>
Cc: Loic Poulain <loic.poulain@oss.qualcomm.com>, 
 Krishna Chaitanya Chundru <krishna.chundru@oss.qualcomm.com>, 
 Kishore Batta <kishore.batta@oss.qualcomm.com>, 
 Lorenzo Pieralisi <lpieralisi@kernel.org>, 
 =?utf-8?q?Krzysztof_Wilczy=C5=84ski?= <kwilczynski@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, 
 "Rafael J. Wysocki" <rafael@kernel.org>, Johan Hovold <johan@kernel.org>, 
 Chris Lew <christopher.lew@oss.qualcomm.com>, 
 Daniel J Blueman <daniel@quora.org>, 
 Sergey Ryazanov <ryazanov.s.a@gmail.com>, 
 Johannes Berg <johannes@sipsolutions.net>, mhi@lists.linux.dev, 
 linux-arm-msm@vger.kernel.org, linux-pci@vger.kernel.org, 
 linux-pm@vger.kernel.org, devicetree@vger.kernel.org, 
 netdev@vger.kernel.org, linux-kernel@vger.kernel.org
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=openpgp-sha256; l=7190; i=me@dawidwrobel.com;
 h=from:subject:message-id; bh=JU6nADn3UcbBN34Dn2QfZhHPmspHEvLIkMLaJMdI+Pk=;
 b=owGbwMvMwCV2qrTGfeXVd28ZT6slMWRLh4vuLA03vG2w1XLvZFf2RcdfyJivKWL+bfJ+3xu3Z
 q7V6eUuHaUsDGJcDLJiiix6aUF7rIJffn/34nc4zBxWJpAhDFycAjCRWeEM//RcV+7zdDUoYF/B
 JhX0+0H5IdaczKuT/lRpHVvu1nvUdDcjw/7AVWvNTuXdzqxhNpyR8PdJ29KP4sZH3u0q5uOp6OT
 L4QYA
X-Developer-Key: i=me@dawidwrobel.com; a=openpgp;
 fpr=B64A778E0E64049A70C831C8B7B81FA12B282A92
X-Endpoint-Received: by B4 Relay for me@dawidwrobel.com/default with auth_id=901
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Embedded SDX55M modems without flash of their own boot from the host:
MHI pushes sbl1 over BHI, and SBL then requests the rest of the boot
chain from the host over Sahara on channels 2/3. These modems report
the same PCI IDs, including the subsystem pair 17cb:0306/17cb:010c, as
the on-board SDX55 of the SC8280XP CRD, which boots from its own flash,
so the PCI ID table alone cannot tell them apart.

- Add a flashless SDX55M profile with the SAHARA channel pair and the
  image table the downstream mdm_helper uses.
- Route its channels to event rings as downstream does, because the
  modem does not complete QMI control transfers on the shared control
  ring 0.
- Select the profile when the endpoint's DT node has "qcom,flashless",
  while other devices keep their PCI ID match.

Signed-off-by: Dawid Wróbel <me@dawidwrobel.com>
---
 drivers/bus/mhi/host/pci_generic.c | 119 ++++++++++++++++++++++++++++++++++++-
 1 file changed, 118 insertions(+), 1 deletion(-)

diff --git a/drivers/bus/mhi/host/pci_generic.c b/drivers/bus/mhi/host/pci_generic.c
index dcd49cd15074..55af4ea0a252 100644
--- a/drivers/bus/mhi/host/pci_generic.c
+++ b/drivers/bus/mhi/host/pci_generic.c
@@ -11,6 +11,7 @@
 #include <linux/delay.h>
 #include <linux/device.h>
 #include <linux/mhi.h>
+#include <linux/of.h>
 #include <linux/module.h>
 #include <linux/pci.h>
 #include <linux/pm_runtime.h>
@@ -340,6 +341,40 @@ static const struct mhi_pci_dev_info mhi_qcom_qdu100_info = {
 	.reset_on_remove = true,
 };
 
+/*
+ * Flashless SDX55M modems pull their whole boot chain from the host over
+ * Sahara after MHI has pushed sbl1 via BHI. The image IDs match those the
+ * downstream mdm_helper passes to its Sahara server; images 16, 17, 20 and 34
+ * live in dedicated partitions on such devices (the modem EFS and the DDR
+ * training data), so userspace has to stage those as firmware files.
+ */
+static const char * const sdx55m_image_table[] = {
+	[6]  = "qcom/sdx55m/apps.mbn",
+	[8]  = "qcom/sdx55m/qdsp6sw.mbn",
+	[16] = "qcom/sdx55m/efs1.bin",
+	[17] = "qcom/sdx55m/efs2.bin",
+	[20] = "qcom/sdx55m/efs3.bin",
+	[21] = "qcom/sdx55m/sbl1.mbn",
+	[23] = "qcom/sdx55m/aop.mbn",
+	[25] = "qcom/sdx55m/tz.mbn",
+	[29] = "qcom/sdx55m/acdb.mbn",
+	[33] = "qcom/sdx55m/hyp.mbn",
+	[34] = "qcom/sdx55m/mdmddr.mbn",
+	[36] = "qcom/sdx55m/multi_image_qti.mbn",
+	[37] = "qcom/sdx55m/multi_image.mbn",
+	[38] = "qcom/sdx55m/xbl_config.elf",
+	[40] = "qcom/sdx55m/apdp.mbn",
+	[41] = "qcom/sdx55m/devcfg.mbn",
+	[42] = "qcom/sdx55m/sec.elf",
+};
+
+static const struct mhi_sahara_fw_table sdx55m_sahara_fw = {
+	.image_table = sdx55m_image_table,
+	.table_size = ARRAY_SIZE(sdx55m_image_table),
+	.fw_folder = "sdx55m",
+	.non_streaming = false,
+};
+
 static const struct mhi_channel_config mhi_qcom_sa8775p_channels[] = {
 	MHI_CHANNEL_CONFIG_UL(46, "IP_SW0", 2048, 1),
 	MHI_CHANNEL_CONFIG_DL(47, "IP_SW0", 2048, 2),
@@ -413,6 +448,58 @@ static const struct mhi_controller_config modem_qcom_v1_mhiv_config = {
 	.event_cfg = modem_qcom_v1_mhi_events,
 };
 
+/*
+ * The channels of modem_qcom_v1 without DUN, plus the SBL-mode SAHARA
+ * channels a flashless SDX55M requests its firmware images on, with the
+ * ring sizes and event ring routing of the downstream SDX55M
+ * configuration.
+ */
+static const struct mhi_channel_config mhi_qcom_sdx55m_channels[] = {
+	MHI_CHANNEL_CONFIG_UL_SBL(2, "SAHARA", 128, 1),
+	MHI_CHANNEL_CONFIG_DL_SBL(3, "SAHARA", 128, 1),
+	MHI_CHANNEL_CONFIG_UL(4, "DIAG", 64, 1),
+	MHI_CHANNEL_CONFIG_DL(5, "DIAG", 64, 3),
+	MHI_CHANNEL_CONFIG_UL(12, "MBIM", 4, 0),
+	MHI_CHANNEL_CONFIG_DL(13, "MBIM", 4, 0),
+	MHI_CHANNEL_CONFIG_UL(14, "QMI", 64, 1),
+	MHI_CHANNEL_CONFIG_DL(15, "QMI", 64, 2),
+	MHI_CHANNEL_CONFIG_UL(20, "IPCR", 64, 2),
+	MHI_CHANNEL_CONFIG_DL(21, "IPCR", 64, 2),
+	MHI_CHANNEL_CONFIG_UL_FP(34, "FIREHOSE", 32, 0),
+	MHI_CHANNEL_CONFIG_DL_FP(35, "FIREHOSE", 32, 0),
+	MHI_CHANNEL_CONFIG_UL(46, "IP_SW0", 64, 2),
+	MHI_CHANNEL_CONFIG_DL(47, "IP_SW0", 64, 3),
+	MHI_CHANNEL_CONFIG_HW_UL(100, "IP_HW0", 512, 4),
+	MHI_CHANNEL_CONFIG_HW_DL(101, "IP_HW0", 512, 5),
+};
+
+static struct mhi_event_config mhi_qcom_sdx55m_events[] = {
+	/* first ring is control+data ring */
+	MHI_EVENT_CONFIG_CTRL(0, 64),
+	/*
+	 * As downstream routes them: SAHARA and the DIAG and QMI UL channels
+	 * use ring 1, QMI DL and IPCR ring 2, and DIAG DL ring 3. The modem
+	 * does not complete QMI control transfers on the shared control
+	 * ring 0, and ring 1 must hold the Sahara driver's 64K firmware
+	 * buffers.
+	 */
+	MHI_EVENT_CONFIG_SW_DATA(1, 256),
+	MHI_EVENT_CONFIG_SW_DATA(2, 256),
+	MHI_EVENT_CONFIG_SW_DATA(3, 256),
+	/* Hardware channels request dedicated hardware event rings */
+	MHI_EVENT_CONFIG_HW_DATA(4, 1024, 100),
+	MHI_EVENT_CONFIG_HW_DATA(5, 2048, 101),
+};
+
+static const struct mhi_controller_config mhi_qcom_sdx55m_config = {
+	.max_channels = 128,
+	.timeout_ms = 120000,
+	.num_channels = ARRAY_SIZE(mhi_qcom_sdx55m_channels),
+	.ch_cfg = mhi_qcom_sdx55m_channels,
+	.num_events = ARRAY_SIZE(mhi_qcom_sdx55m_events),
+	.event_cfg = mhi_qcom_sdx55m_events,
+};
+
 static const struct mhi_pci_dev_info mhi_qcom_sa8775p_info = {
 	.name = "qcom-sa8775p",
 	.edl_trigger = false,
@@ -457,6 +544,20 @@ static const struct mhi_pci_dev_info mhi_qcom_sdx55_info = {
 	.sideband_wake = false,
 };
 
+/* Flashless SDX55M, selected from DT by mhi_pci_get_dev_info() */
+static const struct mhi_pci_dev_info mhi_qcom_sdx55m_info = {
+	.name = "qcom-sdx55m",
+	.fw = "qcom/sdx55m/sbl1.mbn",
+	.edl = "qcom/sdx55m/edl.mbn",
+	.edl_trigger = true,
+	.config = &mhi_qcom_sdx55m_config,
+	.sahara_fw = &sdx55m_sahara_fw,
+	.bar_num = MHI_PCI_DEFAULT_BAR_NUM,
+	.dma_data_width = 32,
+	.mru_default = 32768,
+	.sideband_wake = false,
+};
+
 static const struct mhi_pci_dev_info mhi_qcom_sdx35_info = {
 	.name = "qcom-sdx35m",
 	.config = &modem_qcom_v2_mhiv_config,
@@ -1420,9 +1521,25 @@ static int mhi_pci_generic_edl_trigger(struct mhi_controller *mhi_cntrl)
 	return ret;
 }
 
+/*
+ * Modules and embedded modems built around the same Qualcomm chip can
+ * share the exact same PCI IDs (including the subsystem IDs) while
+ * needing different firmware. On DT platforms the endpoint node tells
+ * whether an SDX55M has no flash of its own.
+ */
+static const struct mhi_pci_dev_info *mhi_pci_get_dev_info(struct pci_dev *pdev,
+					const struct pci_device_id *id)
+{
+	if (pdev->vendor == PCI_VENDOR_ID_QCOM && pdev->device == 0x0306 &&
+	    of_property_read_bool(pdev->dev.of_node, "qcom,flashless"))
+		return &mhi_qcom_sdx55m_info;
+
+	return (const struct mhi_pci_dev_info *)id->driver_data;
+}
+
 static int mhi_pci_probe(struct pci_dev *pdev, const struct pci_device_id *id)
 {
-	const struct mhi_pci_dev_info *info = (struct mhi_pci_dev_info *) id->driver_data;
+	const struct mhi_pci_dev_info *info = mhi_pci_get_dev_info(pdev, id);
 	const struct mhi_controller_config *mhi_cntrl_config;
 	struct mhi_pci_device *mhi_pdev;
 	struct mhi_controller *mhi_cntrl;

-- 
2.56.1

