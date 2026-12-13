From: Han Gao <gaohan@iscas.ac.cn>
Date: Mon, 14 Dec 2026 04:06:19 +0800
Subject: [PATCH 1/2] PCI: cadence: Add flag to disable the Completion
 Timeout on Root Ports
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261214-b4-sg2042-pcie-cto-v1-1-2135fb251015@iscas.ac.cn>
References: <20261214-b4-sg2042-pcie-cto-v1-0-2135fb251015@iscas.ac.cn>
In-Reply-To: <20261214-b4-sg2042-pcie-cto-v1-0-2135fb251015@iscas.ac.cn>
To: Aksh Garg <a-garg7@ti.com>, Lorenzo Pieralisi <lpieralisi@kernel.org>, 
 =?utf-8?q?Krzysztof_Wilczy=C5=84ski?= <kwilczynski@kernel.org>, 
 Manivannan Sadhasivam <mani@kernel.org>, Rob Herring <robh@kernel.org>, 
 Bjorn Helgaas <bhelgaas@google.com>, Chen Wang <unicorn_wang@outlook.com>
Cc: Chen Wang <chen.wang@linux.dev>, Inochi Amaoto <inochiama@gmail.com>, 
 Han Gao <rabenda.cn@gmail.com>, linux-pci@vger.kernel.org, 
 sophgo@lists.linux.dev, stable@vger.kernel.org, 
 Han Gao <gaohan@iscas.ac.cn>
X-Mailer: b4 0.14.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797192389; l=2242;
 i=gaohan@iscas.ac.cn; s=20261021; h=from:subject:message-id;
 bh=nPHod7Cm3735FjRraPkNWOBlYsas+AxMQpDClsTOeAA=;
 b=Z/cRt7gebQDRZ19OUkDCsEnhwpxl/wfVywx+ethSOVc93ExukonwF7wkW/M18S/8YRpaHFaDt
 qz+nBw+C4m8CMXp91uHU4RB8RHaZLD90Lu2VnvHZFW3mtIBClo1dTgo
X-Developer-Key: i=gaohan@iscas.ac.cn; a=ed25519;
 pk=J8WHEK3filS86QaCaIHDGafqhxKyQ4K7+vFgRirTIiY=
X-Endpoint-Received: by B4 Relay for gaohan@iscas.ac.cn/20261021 with auth_id=1262
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add a flag that sets the Completion Timeout Disable bit in the Device
Control 2 Register of the Root Port through the local management bus.
This allows platforms to disable the Completion Timeout on their Root
Ports.

Cc: stable@vger.kernel.org # 7.1.x
Signed-off-by: Han Gao <gaohan@iscas.ac.cn>
---
 drivers/pci/controller/cadence/pcie-cadence-host.c | 8 ++++++++
 drivers/pci/controller/cadence/pcie-cadence.h      | 2 ++
 2 files changed, 10 insertions(+)

diff --git a/drivers/pci/controller/cadence/pcie-cadence-host.c b/drivers/pci/controller/cadence/pcie-cadence-host.c
index 15aabaac3dcd7b3373fbfb0d802ff489945b854c..8621c7c227bdeb78917b16d46898ce24020359f5 100644
--- a/drivers/pci/controller/cadence/pcie-cadence-host.c
+++ b/drivers/pci/controller/cadence/pcie-cadence-host.c
@@ -155,6 +155,14 @@ static int cdns_pcie_host_init_root_port(struct cdns_pcie_rc *rc)
 		value &= ~PCI_EXP_LNKCAP_ASPM_L1;
 	cdns_pcie_rp_writel(pcie, CDNS_PCIE_RP_CAP_OFFSET + PCI_EXP_LNKCAP, value);
 
+	if (rc->quirk_disable_cpl_timeout) {
+		value = cdns_pcie_rp_readl(pcie, CDNS_PCIE_RP_CAP_OFFSET +
+					   PCI_EXP_DEVCTL2);
+		value |= PCI_EXP_DEVCTL2_COMP_TMOUT_DIS;
+		cdns_pcie_rp_writel(pcie, CDNS_PCIE_RP_CAP_OFFSET +
+				    PCI_EXP_DEVCTL2, value);
+	}
+
 	return 0;
 }
 
diff --git a/drivers/pci/controller/cadence/pcie-cadence.h b/drivers/pci/controller/cadence/pcie-cadence.h
index 4a96e1869e53596e246c252c2fe073d31d74ae8d..ccb238bb782220d01b0dd116a00c9d5b70fac257 100644
--- a/drivers/pci/controller/cadence/pcie-cadence.h
+++ b/drivers/pci/controller/cadence/pcie-cadence.h
@@ -298,6 +298,7 @@ struct cdns_pcie {
  * @no_inbound_map: Whether inbound mapping is supported
  * @quirk_broken_aspm_l0s: Disable ASPM L0s support as quirk
  * @quirk_broken_aspm_l1: Disable ASPM L1 support as quirk
+ * @quirk_disable_cpl_timeout: Disable Completion Timeout as quirk
  */
 struct cdns_pcie_rc {
 	struct cdns_pcie	pcie;
@@ -312,6 +313,7 @@ struct cdns_pcie_rc {
 	unsigned int            no_inbound_map:1;
 	unsigned int            quirk_broken_aspm_l0s:1;
 	unsigned int            quirk_broken_aspm_l1:1;
+	unsigned int            quirk_disable_cpl_timeout:1;
 };
 
 /**

-- 
2.47.3

