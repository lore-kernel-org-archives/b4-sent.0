From: =?utf-8?q?Dawid_Wr=C3=B3bel?= <me@dawidwrobel.com>
Date: Fri, 11 Dec 2026 02:51:16 +0100
Subject: [PATCH RFC 5/7] bus: mhi: host: pci_generic: keep the flashless
 SDX55M out of runtime M3
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
Message-Id: <20261211-work-sdx55m-rfc-b4-v1-5-760486466777@dawidwrobel.com>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=3284; i=me@dawidwrobel.com;
 h=from:subject:message-id; bh=cNaIMalrZn2tdFf3HQ4eTXwRT14XuR7NS05sO4kK0Kw=;
 b=owGbwMvMwCV2qrTGfeXVd28ZT6slMWRLh4tZfaydLvxRmDnpjc+abd8azhrLxSYdnvRuY9Ou3
 kLbusy5HaUsDGJcDLJiiix6aUF7rIJffn/34nc4zBxWJpAhDFycAjCRshxGhobAPz0av+NenutQ
 sFSTmOj9a+Orw/fd7ZczXjFPEn/zvo6R4WeZzXFDa0nB9cV7v9+1uM1fe+0ls4bAhszHpQ3qFzb
 NYwMA
X-Developer-Key: i=me@dawidwrobel.com; a=openpgp;
 fpr=B64A778E0E64049A70C831C8B7B81FA12B282A92
X-Endpoint-Received: by B4 Relay for me@dawidwrobel.com/default with auth_id=901
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

In D3hot the flashless SDX55M does not signal a WAKE# edge; it asserts
WAKE# only from D3cold. No DT host controller supports runtime D3cold
yet, so runtime suspend can only put the modem in M3 and D3hot with the
link up, and when an EFS sync happens during runtime M3, it is not
delivered, and the modem dies with ERRFATAL.

Add a no_runtime_pm flag that turns runtime PM off for a profile while
keeping M3 for system suspend, and set it for the flashless SDX55M
profile only, not affecting other SDX55M.

Signed-off-by: Dawid Wróbel <me@dawidwrobel.com>
---
 drivers/bus/mhi/host/pci_generic.c | 16 +++++++++++++---
 1 file changed, 13 insertions(+), 3 deletions(-)

diff --git a/drivers/bus/mhi/host/pci_generic.c b/drivers/bus/mhi/host/pci_generic.c
index 3ca79bc1f399..5931ca50d9df 100644
--- a/drivers/bus/mhi/host/pci_generic.c
+++ b/drivers/bus/mhi/host/pci_generic.c
@@ -47,6 +47,7 @@
  * @sideband_wake: Devices using dedicated sideband GPIO for wakeup instead
  *		   of inband wake support (such as sdx24)
  * @no_m3: M3 not supported
+ * @no_runtime_pm: never runtime suspend, but keep M3 for system suspend
  * @reset_on_remove: Set true for devices that require SoC during driver removal
  * @sahara_fw: Sahara firmware mapping
  */
@@ -64,6 +65,7 @@ struct mhi_pci_dev_info {
 	unsigned int mru_default;
 	bool sideband_wake;
 	bool no_m3;
+	bool no_runtime_pm;
 	bool reset_on_remove;
 };
 
@@ -575,6 +577,7 @@ static const struct mhi_pci_dev_info mhi_qcom_sdx55m_info = {
 	.dma_data_width = 32,
 	.mru_default = 32768,
 	.sideband_wake = false,
+	.no_runtime_pm = true,
 };
 
 static const struct mhi_pci_dev_info mhi_qcom_sdx35_info = {
@@ -1275,6 +1278,7 @@ struct mhi_pci_device {
 	struct timer_list health_check_timer;
 	unsigned long status;
 	bool no_m3;
+	bool no_runtime_pm;
 	bool reset_on_remove;
 };
 
@@ -1605,6 +1609,7 @@ static int mhi_pci_probe(struct pci_dev *pdev, const struct pci_device_id *id)
 	mhi_cntrl->sahara_fw = info->sahara_fw;
 
 	mhi_pdev->no_m3 = info->no_m3;
+	mhi_pdev->no_runtime_pm = info->no_runtime_pm;
 
 	if (!pdev->is_virtfn)
 		mhi_pdev->reset_on_remove = info->reset_on_remove;
@@ -1658,8 +1663,12 @@ static int mhi_pci_probe(struct pci_dev *pdev, const struct pci_device_id *id)
 	if (!pdev->is_virtfn)
 		mod_timer(&mhi_pdev->health_check_timer, jiffies + HEALTH_CHECK_PERIOD);
 
-	/* Allow runtime suspend only if both PME from D3Hot and M3 are supported */
-	if (pci_pme_capable(pdev, PCI_D3hot) && !(info->no_m3)) {
+	/*
+	 * Allow runtime suspend only if both PME from D3Hot and M3 are supported,
+	 * and the profile does not opt out of it
+	 */
+	if (pci_pme_capable(pdev, PCI_D3hot) && !info->no_m3 &&
+	    !info->no_runtime_pm) {
 		pm_runtime_set_autosuspend_delay(&pdev->dev, 2000);
 		pm_runtime_use_autosuspend(&pdev->dev);
 		pm_runtime_mark_last_busy(&pdev->dev);
@@ -1694,7 +1703,8 @@ static void mhi_pci_remove(struct pci_dev *pdev)
 	}
 
 	/* balancing probe put_noidle */
-	if (pci_pme_capable(pdev, PCI_D3hot) && !mhi_pdev->no_m3)
+	if (pci_pme_capable(pdev, PCI_D3hot) && !mhi_pdev->no_m3 &&
+	    !mhi_pdev->no_runtime_pm)
 		pm_runtime_get_noresume(&pdev->dev);
 
 	if (mhi_pdev->reset_on_remove)

-- 
2.56.1

