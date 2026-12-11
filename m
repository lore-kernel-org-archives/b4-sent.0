From: =?utf-8?q?Dawid_Wr=C3=B3bel?= <me@dawidwrobel.com>
Date: Fri, 11 Dec 2026 02:51:15 +0100
Subject: [PATCH RFC 4/7] bus: mhi: sahara: answer the SDX55M EFS sync
 without persisting it
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
Message-Id: <20261211-work-sdx55m-rfc-b4-v1-4-760486466777@dawidwrobel.com>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=7865; i=me@dawidwrobel.com;
 h=from:subject:message-id; bh=O3qFcuskwjNYBQvZ0RrkwGxU899qDvjGMCHtSIShel0=;
 b=owGbwMvMwCV2qrTGfeXVd28ZT6slMWRLh4tZPbRUYLgyNX3a8vuBNx/o+a5g2Xf7vy/DissGH
 Do1Pv/9O0pZGMS4GGTFFFn00oL2WAW//P7uxe9wmDmsTCBDGLg4BWAiwncZGb4+yb3rKNN18Z3W
 U7e9Lodu2C+1zDhyuvPjst1rpt4vFlnP8Fdwjfs6adYVQYzVZlkNyq/dVn+U/v9WZMqr9ZFb/Fw
 Fc3kA
X-Developer-Key: i=me@dawidwrobel.com; a=openpgp;
 fpr=B64A778E0E64049A70C831C8B7B81FA12B282A92
X-Endpoint-Received: by B4 Relay for me@dawidwrobel.com/default with auth_id=901
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

After boot, the flashless SDX55M periodically hands its NV/EFS regions
to the host with the Sahara memory-debug flow on MHI channels 10/11.
If nobody answers, the modem raises ERRFATAL and stops. Downstream
answers with Qualcomm's ks tool, which writes the regions back to the
m9kefs partitions.

Serve this by:

- adding the EFS channel pair to the flashless SDX55M profile on event
  ring 1, with the DL channel wake-capable, as downstream routes it,
  and binding the Sahara driver to it;
- answering HELLO on this channel with memory-debug mode, as ks -m
  does, instead of echoing the device mode;
- reporting a wakeup event for each packet received on a wake-capable
  channel, and ending it when the device acknowledges the final RESET,
  so autosleep does not suspend the system in the middle of a sync.
  Each event also expires after 1 s, which bounds an exchange that
  stops without a RESET; a whole sync takes about 100 ms, so 1 s leaves
  a safe margin.

The existing memory-debug implementation then reads every offered
region, hands it to devcoredump and sends RESET. We only need this to
keep the modem alive: it does not persist the data, so NV changes are
lost across reboots.

Signed-off-by: Dawid Wróbel <me@dawidwrobel.com>
---
 drivers/bus/mhi/host/clients/sahara/sahara.c | 37 ++++++++++++++++++++++++++--
 drivers/bus/mhi/host/pci_generic.c           | 29 ++++++++++++++++++----
 2 files changed, 59 insertions(+), 7 deletions(-)

diff --git a/drivers/bus/mhi/host/clients/sahara/sahara.c b/drivers/bus/mhi/host/clients/sahara/sahara.c
index 5f0ed9647aa6..3fde35e9659d 100644
--- a/drivers/bus/mhi/host/clients/sahara/sahara.c
+++ b/drivers/bus/mhi/host/clients/sahara/sahara.c
@@ -14,6 +14,7 @@
 #include <linux/minmax.h>
 #include <linux/mutex.h>
 #include <linux/overflow.h>
+#include <linux/pm_wakeup.h>
 #include <linux/types.h>
 #include <linux/vmalloc.h>
 #include <linux/workqueue.h>
@@ -55,6 +56,15 @@
 #define SAHARA_MODE_MEMORY_DEBUG	0x2
 #define SAHARA_MODE_COMMAND		0x3
 
+/* mhi_device_id.driver_data flags */
+#define SAHARA_CHAN_FORCE_MEMORY_DEBUG	BIT(0)
+
+/*
+ * How long a packet received on a wake-capable channel keeps the system awake
+ * if the exchange stops before the device acknowledges the final RESET
+ */
+#define SAHARA_WAKEUP_MS		1000
+
 #define SAHARA_HELLO_LENGTH		0x30
 #define SAHARA_READ_DATA_LENGTH		0x14
 #define SAHARA_END_OF_IMAGE_LENGTH	0x10
@@ -224,6 +234,8 @@ struct sahara_context {
 	bool				is_mem_dump_mode;
 	/* Width selected by the memory debug command the device sent */
 	bool				mem_dump_32bit;
+	/* EFS-sync channel: steer every session into memory-debug mode */
+	bool				force_memory_debug;
 	bool				non_streaming;
 	const char			*fw_folder;
 	bool				is_cmd_mode;
@@ -499,7 +511,11 @@ static void sahara_hello(struct sahara_context *context)
 	context->tx[0]->hello_resp.version = cpu_to_le32(SAHARA_VERSION);
 	context->tx[0]->hello_resp.version_compat = cpu_to_le32(SAHARA_VERSION);
 	context->tx[0]->hello_resp.status = cpu_to_le32(SAHARA_SUCCESS);
-	context->tx[0]->hello_resp.mode = context->rx->hello_resp.mode;
+	/* Like the downstream `ks -m`, force memory-debug mode on the EFS sync */
+	if (context->force_memory_debug)
+		context->tx[0]->hello_resp.mode = cpu_to_le32(SAHARA_MODE_MEMORY_DEBUG);
+	else
+		context->tx[0]->hello_resp.mode = context->rx->hello_resp.mode;
 
 	ret = mhi_queue_buf(context->mhi_dev, DMA_TO_DEVICE, context->tx[0],
 			    SAHARA_HELLO_LENGTH, MHI_EOT);
@@ -948,7 +964,8 @@ static void sahara_processing(struct work_struct *work)
 		/* Intentional do nothing as we don't need to exit an app */
 		break;
 	case SAHARA_RESET_RESP_CMD:
-		/* Intentional do nothing as we don't need to exit an app */
+		/* The exchange is over: end the wakeup event of its last packet */
+		pm_relax(&context->mhi_dev->dev);
 		break;
 	case SAHARA_MEM_DEBUG_CMD:
 		sahara_memory_debug(context);
@@ -1233,6 +1250,8 @@ static int sahara_mhi_probe(struct mhi_device *mhi_dev, const struct mhi_device_
 	if (!context->rx)
 		return -ENOMEM;
 
+	context->force_memory_debug = id->driver_data & SAHARA_CHAN_FORCE_MEMORY_DEBUG;
+
 	sahara_fw = mhi_dev->mhi_cntrl->sahara_fw;
 	if (!sahara_fw || !sahara_fw->image_table || !sahara_fw->table_size)
 		return -ENODEV;
@@ -1349,6 +1368,14 @@ static void sahara_mhi_dl_xfer_cb(struct mhi_device *mhi_dev, struct mhi_result
 	if (mhi_result->transaction_status)
 		return;
 
+	/*
+	 * The EFS sync channel is wake-capable: keep the system awake until the
+	 * device acknowledges the final RESET, or until the exchange has gone
+	 * quiet if it stops early, so autosleep does not suspend in the middle
+	 * of it. This is a no-op on the other, non-wakeup channels.
+	 */
+	pm_wakeup_event(&mhi_dev->dev, SAHARA_WAKEUP_MS);
+
 	/*
 	 * Raw training payload completions arrive for cmd_buff[] buffers.
 	 * Do not schedule cmd_work for those.
@@ -1410,6 +1437,12 @@ static void sahara_mhi_dl_xfer_cb(struct mhi_device *mhi_dev, struct mhi_result
 static const struct mhi_device_id sahara_mhi_match_table[] = {
 	{ .chan = "QAIC_SAHARA", },
 	{ .chan = "SAHARA", },
+	/*
+	 * Mission-mode EFS sync: the modem hands its NV/EFS regions to the host
+	 * with the memory-debug commands, and shuts itself down if nobody reads
+	 * them. A controller opts in by naming the channel "SAHARA_EFS".
+	 */
+	{ .chan = "SAHARA_EFS", .driver_data = SAHARA_CHAN_FORCE_MEMORY_DEBUG },
 	{},
 };
 MODULE_DEVICE_TABLE(mhi, sahara_mhi_match_table);
diff --git a/drivers/bus/mhi/host/pci_generic.c b/drivers/bus/mhi/host/pci_generic.c
index 55af4ea0a252..3ca79bc1f399 100644
--- a/drivers/bus/mhi/host/pci_generic.c
+++ b/drivers/bus/mhi/host/pci_generic.c
@@ -97,6 +97,22 @@ struct mhi_pci_dev_info {
 		.doorbell_mode_switch = false,		\
 	}
 
+#define MHI_CHANNEL_CONFIG_DL_WAKE(ch_num, ch_name, el_count, ev_ring) \
+	{						\
+		.num = ch_num,				\
+		.name = ch_name,			\
+		.num_elements = el_count,		\
+		.event_ring = ev_ring,			\
+		.dir = DMA_FROM_DEVICE,			\
+		.ee_mask = BIT(MHI_EE_AMSS),		\
+		.pollcfg = 0,				\
+		.doorbell = MHI_DB_BRST_DISABLE,	\
+		.lpm_notify = false,			\
+		.offload_channel = false,		\
+		.doorbell_mode_switch = false,		\
+		.wake_capable = true,			\
+	}
+
 #define MHI_EVENT_CONFIG_CTRL(ev_ring, el_count) \
 	{					\
 		.num_elements = el_count,	\
@@ -459,6 +475,9 @@ static const struct mhi_channel_config mhi_qcom_sdx55m_channels[] = {
 	MHI_CHANNEL_CONFIG_DL_SBL(3, "SAHARA", 128, 1),
 	MHI_CHANNEL_CONFIG_UL(4, "DIAG", 64, 1),
 	MHI_CHANNEL_CONFIG_DL(5, "DIAG", 64, 3),
+	/* EFS sync, served by the Sahara driver; the name selects that flow */
+	MHI_CHANNEL_CONFIG_UL(10, "SAHARA_EFS", 64, 1),
+	MHI_CHANNEL_CONFIG_DL_WAKE(11, "SAHARA_EFS", 64, 1),
 	MHI_CHANNEL_CONFIG_UL(12, "MBIM", 4, 0),
 	MHI_CHANNEL_CONFIG_DL(13, "MBIM", 4, 0),
 	MHI_CHANNEL_CONFIG_UL(14, "QMI", 64, 1),
@@ -477,11 +496,11 @@ static struct mhi_event_config mhi_qcom_sdx55m_events[] = {
 	/* first ring is control+data ring */
 	MHI_EVENT_CONFIG_CTRL(0, 64),
 	/*
-	 * As downstream routes them: SAHARA and the DIAG and QMI UL channels
-	 * use ring 1, QMI DL and IPCR ring 2, and DIAG DL ring 3. The modem
-	 * does not complete QMI control transfers on the shared control
-	 * ring 0, and ring 1 must hold the Sahara driver's 64K firmware
-	 * buffers.
+	 * As downstream routes them: SAHARA, EFS and the DIAG and QMI UL
+	 * channels use ring 1, QMI DL and IPCR ring 2, and DIAG DL ring 3.
+	 * The modem does not complete QMI control transfers on the shared
+	 * control ring 0, and ring 1 must hold the Sahara driver's 64K
+	 * firmware buffers.
 	 */
 	MHI_EVENT_CONFIG_SW_DATA(1, 256),
 	MHI_EVENT_CONFIG_SW_DATA(2, 256),

-- 
2.56.1

