From: Igor Velkov <iav@iav.lv>
Date: Fri, 18 Dec 2026 01:08:27 +0000
Subject: [PATCH v3 2/2] PCI: rockchip-host: Power the port down even if the
 link does not enter L2
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261218-b4-rockchip-pcie-hib-v3-2-07d30efb6636@iav.lv>
References: <20261218-b4-rockchip-pcie-hib-v3-0-07d30efb6636@iav.lv>
In-Reply-To: <20261218-b4-rockchip-pcie-hib-v3-0-07d30efb6636@iav.lv>
To: Shawn Lin <shawn.lin@rock-chips.com>, 
 Manivannan Sadhasivam <mani@kernel.org>, 
 Lorenzo Pieralisi <lpieralisi@kernel.org>, 
 =?utf-8?q?Krzysztof_Wilczy=C5=84ski?= <kwilczynski@kernel.org>, 
 Bjorn Helgaas <bhelgaas@google.com>
Cc: Rob Herring <robh@kernel.org>, Heiko Stuebner <heiko@sntech.de>, 
 Brian Norris <briannorris@chromium.org>, Anand Moon <linux.amoon@gmail.com>, 
 linux-pci@vger.kernel.org, linux-rockchip@lists.infradead.org, 
 linux-arm-kernel@lists.infradead.org, linux-kernel@vger.kernel.org, 
 Igor Velkov <iav@iav.lv>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=openpgp-sha256; l=2340; i=iav@iav.lv;
 h=from:subject:message-id; bh=CII433FdCcK0RgSUH0Ha61XFR3eGKsa5Q7lM9FPmq+c=;
 b=owGbwMvMwCVmNH1q96v4SmbG02pJDNkq7X07ZNRW7k04yBqapWE1pztPYOP860dZQh7pmW+0j
 V+x8ltkRykLgxgXg6yYIsuEQxq3MpZc/evvYf4AZg4rE8gQBi5OAZjI/fMM/ysFr/p9sPgQcfso
 h7yf3ubAFs1/ipo3fhc+nsbinBTNGcLI8NCJTTH6KQdr//Opj9yYrKv/pLMVb7gZepn70Ub3A02
 sTAA=
X-Developer-Key: i=iav@iav.lv; a=openpgp;
 fpr=90C228DA68A4D5FD4F4837E03297958BEA5F7903
X-Endpoint-Received: by B4 Relay for iav@iav.lv/default with auth_id=1060
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

rockchip_pcie_suspend_noirq() aborts the sleep if the link does not
enter L2 within 5 s of PME_Turn_Off. PCIe r7.0, sec 5.3.3.2.1 recommends
going on with the power-down even if a device does not answer, and
dw_pcie_suspend_noirq() does so.

Warn and power the port down anyway.

Fixes: 013dd3d5e183 ("PCI: rockchip: Add system PM support")
Signed-off-by: Igor Velkov <iav@iav.lv>
---
 drivers/pci/controller/pcie-rockchip-host.c | 18 +++++-------------
 1 file changed, 5 insertions(+), 13 deletions(-)

diff --git a/drivers/pci/controller/pcie-rockchip-host.c b/drivers/pci/controller/pcie-rockchip-host.c
index bc55c50dc381..fe757b102778 100644
--- a/drivers/pci/controller/pcie-rockchip-host.c
+++ b/drivers/pci/controller/pcie-rockchip-host.c
@@ -826,7 +826,7 @@ static int rockchip_pcie_cfg_atu(struct rockchip_pcie *rockchip)
 	return err;
 }
 
-static int rockchip_pcie_wait_l2(struct rockchip_pcie *rockchip)
+static void rockchip_pcie_wait_l2(struct rockchip_pcie *rockchip)
 {
 	u32 value;
 	int err;
@@ -838,12 +838,9 @@ static int rockchip_pcie_wait_l2(struct rockchip_pcie *rockchip)
 	err = readl_poll_timeout(rockchip->apb_base + PCIE_CLIENT_DEBUG_OUT_0,
 				 value, PCIE_LINK_IS_L2(value), 20,
 				 jiffies_to_usecs(5 * HZ));
-	if (err) {
-		dev_err(rockchip->dev, "PCIe link enter L2 timeout!\n");
-		return err;
-	}
-
-	return 0;
+	/* PCIe r7.0, sec 5.3.3.2.1: power down even without PME_TO_Ack */
+	if (err)
+		dev_warn(rockchip->dev, "PCIe link enter L2 timeout!\n");
 }
 
 static void rockchip_pcie_power_down(struct rockchip_pcie *rockchip)
@@ -868,7 +865,6 @@ static int rockchip_pcie_suspend_noirq(struct device *dev)
 	struct rockchip_pcie *rockchip = dev_get_drvdata(dev);
 	struct pci_host_bridge *bridge = pci_host_bridge_from_priv(rockchip);
 	bool pme_capable = false;
-	int ret;
 
 	if (rockchip->powered_down)
 		return 0;
@@ -888,11 +884,7 @@ static int rockchip_pcie_suspend_noirq(struct device *dev)
 			    PCIE_CLIENT_INT_CLI, PCIE_CLIENT_INT_MASK);
 	rockchip_pcie_write(rockchip, (u32)PCIE_CORE_INT, PCIE_CORE_INT_MASK);
 
-	ret = rockchip_pcie_wait_l2(rockchip);
-	if (ret) {
-		rockchip_pcie_enable_interrupts(rockchip);
-		return ret;
-	}
+	rockchip_pcie_wait_l2(rockchip);
 
 	rockchip_pcie_power_down(rockchip);
 

-- 
2.53.0

