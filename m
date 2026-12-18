From: Igor Velkov <iav@iav.lv>
Date: Fri, 18 Dec 2026 01:08:26 +0000
Subject: [PATCH v3 1/2] PCI: rockchip-host: Fix hibernation with endpoints
 in D0
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261218-b4-rockchip-pcie-hib-v3-1-07d30efb6636@iav.lv>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=7239; i=iav@iav.lv;
 h=from:subject:message-id; bh=3LBt4fjMulqH+E9/0gAorxp7kTGB9RMqVjv/hDIJ7Ok=;
 b=owGbwMvMwCVmNH1q96v4SmbG02pJDNkq7X23Kuu+zdP2fXSCL+fTiYRcL/sTj3+sqnVY+nyiy
 o547u0bO0pZGMS4GGTFFFkmHNK4lbHk6l9/D/MHMHNYmUCGMHBxCsBEOrcx/FN1367Wulqmg/nx
 CqanfftPN9krzNVa9+FUjmXBgu0VKYkMf0UKo517hLTyDgm9CdR784DJzE1oS1lqv/P5zgey+ea
 z+AA=
X-Developer-Key: i=iav@iav.lv; a=openpgp;
 fpr=90C228DA68A4D5FD4F4837E03297958BEA5F7903
X-Endpoint-Received: by B4 Relay for iav@iav.lv/default with auth_id=1060
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The driver runs its suspend callback on every system sleep transition,
including hibernation freeze and the quiesce step of the kernel that
loads the image. The PCI core leaves the endpoints in D0 there, the
link does not enter L2 after PME_Turn_Off, and hibernation aborts:

  rockchip-pcie f8000000.pcie: PCIe link enter L2 timeout!
  rockchip-pcie f8000000.pcie: PM: failed to freeze noirq: error -110

Outside firmware suspend, broadcast PME_Turn_Off and power the port
down only if pci_host_common_d3cold_possible() allows D3cold for the
hierarchy, and skip resume if the port stayed up. This also keeps the
port up across suspend-to-idle with an endpoint in D0. Firmware suspend
powers the port down as before, because the firmware may cut its power.
On restore, power the port down unless the driver already has, and bring
it up as on resume: the kernel that loaded the image may have left the
PHY, clocks and 0.9 V supply in another state. Mask the parent
interrupt of the chained INTx handler while the port is down:
suspend_device_irqs() does not disable it, the handler reads controller
registers, and on GICv3 disable_irq() masks only with
IRQ_DISABLE_UNLAZY. Do nothing on suspend if the port is already down.

Wakeup from D3cold is not handled.

Fixes: 013dd3d5e183 ("PCI: rockchip: Add system PM support")
Signed-off-by: Igor Velkov <iav@iav.lv>
---
 drivers/pci/controller/Kconfig              |  1 +
 drivers/pci/controller/pcie-rockchip-host.c | 73 +++++++++++++++++++++++++----
 drivers/pci/controller/pcie-rockchip.h      |  2 +
 3 files changed, 68 insertions(+), 8 deletions(-)

diff --git a/drivers/pci/controller/Kconfig b/drivers/pci/controller/Kconfig
index d246bbe37948..5685b501358c 100644
--- a/drivers/pci/controller/Kconfig
+++ b/drivers/pci/controller/Kconfig
@@ -310,6 +310,7 @@ config PCIE_ROCKCHIP_HOST
 	depends on OF
 	depends on PCI_MSI
 	select MFD_SYSCON
+	select PCI_HOST_COMMON
 	select PCIE_ROCKCHIP
 	help
 	  Say Y here if you want internal PCI support on Rockchip SoC.
diff --git a/drivers/pci/controller/pcie-rockchip-host.c b/drivers/pci/controller/pcie-rockchip-host.c
index 1e1556e436b8..bc55c50dc381 100644
--- a/drivers/pci/controller/pcie-rockchip-host.c
+++ b/drivers/pci/controller/pcie-rockchip-host.c
@@ -25,8 +25,10 @@
 #include <linux/phy/phy.h>
 #include <linux/platform_device.h>
 #include <linux/regulator/consumer.h>
+#include <linux/suspend.h>
 
 #include "../pci.h"
+#include "pci-host-common.h"
 #include "pcie-rockchip.h"
 
 static void rockchip_pcie_enable_bw_int(struct rockchip_pcie *rockchip)
@@ -535,6 +537,9 @@ static int rockchip_pcie_setup_irq(struct rockchip_pcie *rockchip)
 	irq_set_chained_handler_and_data(irq,
 					 rockchip_pcie_intx_handler,
 					 rockchip);
+	/* The chained handler ignores a lazy disable: make disable_irq() mask */
+	irq_set_status_flags(irq, IRQ_DISABLE_UNLAZY);
+	rockchip->legacy_irq = irq;
 
 	irq = platform_get_irq_byname(pdev, "client");
 	if (irq < 0)
@@ -841,11 +846,43 @@ static int rockchip_pcie_wait_l2(struct rockchip_pcie *rockchip)
 	return 0;
 }
 
+static void rockchip_pcie_power_down(struct rockchip_pcie *rockchip)
+{
+	/*
+	 * suspend_device_irqs() skips the chained INTx handler, which reads
+	 * controller registers: mask its parent until the port is up again.
+	 */
+	disable_irq(rockchip->legacy_irq);
+
+	rockchip_pcie_deinit_phys(rockchip);
+
+	rockchip_pcie_disable_clocks(rockchip);
+
+	regulator_disable(rockchip->vpcie0v9);
+
+	rockchip->powered_down = true;
+}
+
 static int rockchip_pcie_suspend_noirq(struct device *dev)
 {
 	struct rockchip_pcie *rockchip = dev_get_drvdata(dev);
+	struct pci_host_bridge *bridge = pci_host_bridge_from_priv(rockchip);
+	bool pme_capable = false;
 	int ret;
 
+	if (rockchip->powered_down)
+		return 0;
+
+	/* Power down only on firmware suspend or when D3cold is allowed */
+	if (!pm_suspend_via_firmware() &&
+	    !pci_host_common_d3cold_possible(bridge, &pme_capable))
+		return 0;
+
+	/*
+	 * TODO: pme_capable means a wakeup-enabled device can signal PME from
+	 * D3cold; wakeup from D3cold is not handled.
+	 */
+
 	/* disable core and cli int since we don't need to ack PME_ACK */
 	rockchip_pcie_write(rockchip, (PCIE_CLIENT_INT_CLI << 16) |
 			    PCIE_CLIENT_INT_CLI, PCIE_CLIENT_INT_MASK);
@@ -857,13 +894,9 @@ static int rockchip_pcie_suspend_noirq(struct device *dev)
 		return ret;
 	}
 
-	rockchip_pcie_deinit_phys(rockchip);
+	rockchip_pcie_power_down(rockchip);
 
-	rockchip_pcie_disable_clocks(rockchip);
-
-	regulator_disable(rockchip->vpcie0v9);
-
-	return ret;
+	return 0;
 }
 
 static int rockchip_pcie_resume_noirq(struct device *dev)
@@ -871,6 +904,9 @@ static int rockchip_pcie_resume_noirq(struct device *dev)
 	struct rockchip_pcie *rockchip = dev_get_drvdata(dev);
 	int err;
 
+	if (!rockchip->powered_down)
+		return 0;
+
 	err = regulator_enable(rockchip->vpcie0v9);
 	if (err) {
 		dev_err(dev, "fail to enable vpcie0v9 regulator\n");
@@ -893,6 +929,9 @@ static int rockchip_pcie_resume_noirq(struct device *dev)
 	rockchip_pcie_update_txcredit_mui(rockchip);
 	rockchip_pcie_enable_interrupts(rockchip);
 
+	rockchip->powered_down = false;
+	enable_irq(rockchip->legacy_irq);
+
 	return 0;
 
 err_err_deinit_port:
@@ -904,6 +943,20 @@ static int rockchip_pcie_resume_noirq(struct device *dev)
 	return err;
 }
 
+static int rockchip_pcie_restore_noirq(struct device *dev)
+{
+	struct rockchip_pcie *rockchip = dev_get_drvdata(dev);
+
+	/*
+	 * The port may be in any state. Drop the PHY, clock and 0.9 V
+	 * references the driver holds so that resume starts afresh.
+	 */
+	if (!rockchip->powered_down)
+		rockchip_pcie_power_down(rockchip);
+
+	return rockchip_pcie_resume_noirq(dev);
+}
+
 static int rockchip_pcie_probe(struct platform_device *pdev)
 {
 	struct rockchip_pcie *rockchip;
@@ -1012,8 +1065,12 @@ static void rockchip_pcie_remove(struct platform_device *pdev)
 }
 
 static const struct dev_pm_ops rockchip_pcie_pm_ops = {
-	NOIRQ_SYSTEM_SLEEP_PM_OPS(rockchip_pcie_suspend_noirq,
-				  rockchip_pcie_resume_noirq)
+	.suspend_noirq = pm_sleep_ptr(rockchip_pcie_suspend_noirq),
+	.resume_noirq = pm_sleep_ptr(rockchip_pcie_resume_noirq),
+	.freeze_noirq = pm_sleep_ptr(rockchip_pcie_suspend_noirq),
+	.thaw_noirq = pm_sleep_ptr(rockchip_pcie_resume_noirq),
+	.poweroff_noirq = pm_sleep_ptr(rockchip_pcie_suspend_noirq),
+	.restore_noirq = pm_sleep_ptr(rockchip_pcie_restore_noirq),
 };
 
 static const struct of_device_id rockchip_pcie_of_match[] = {
diff --git a/drivers/pci/controller/pcie-rockchip.h b/drivers/pci/controller/pcie-rockchip.h
index b5da15601b58..b9ba882d73bc 100644
--- a/drivers/pci/controller/pcie-rockchip.h
+++ b/drivers/pci/controller/pcie-rockchip.h
@@ -320,10 +320,12 @@ struct rockchip_pcie {
 	int	link_gen;
 	struct	device *dev;
 	struct	irq_domain *irq_domain;
+	int	legacy_irq;	/* parent IRQ of the chained INTx handler */
 	int     offset;
 	void    __iomem *msg_region;
 	phys_addr_t msg_bus_addr;
 	bool is_rc;
+	bool powered_down;
 	struct resource *mem_res;
 };
 

-- 
2.53.0

