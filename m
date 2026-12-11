From: Igor Velkov <iav@iav.lv>
Date: Fri, 11 Dec 2026 03:51:54 +0000
Subject: [PATCH v2] PCI: rockchip-host: Fix hibernation with endpoints in
 D0
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261211-b4-rockchip-pcie-hib-v2-1-22ec8411a23b@iav.lv>
X-B4-Tracking: v=1; b=H4sIAFpzG2sC/4WNQQrCMBBFr1Jm7UgmxBZdeQ/pop1MzaA0JZGgl
 N7d2Au4fA/++ytkSSoZLs0KSYpmjXMFe2iAwzDfBdVXBmtsS0RnHB2myA8OuuDCKhh0RGOc0OD
 ZGWehTpckk7737K2vHDS/YvrsL4V+9k+wEBKak5+sY+46aa86lOOzQL9t2xdLd5SUtQAAAA==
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
X-Mailer: b4 0.13.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=6755; i=iav@iav.lv;
 h=from:subject:message-id; bh=PBxLXYGTDK5q3+gikAZ89TSZQaHNxLjvQWjrxmLUI34=;
 b=owGbwMvMwCVmNH1q96v4SmbG02pJDNnSxdHfKlMOrvM2q2G8GbtiFluUwZK1G3gv1naHJaRF6
 FwK/N/VUcrCIMbFICumyDLhkMatjCVX//p7mD+AmcPKBDKEgYtTACai+YLhn/qGBYo3fUPFbOcm
 Xj6Wzun+fbuoNtP9Lax9u36tmpYi6MHwh8s+7vRfT06mRxKHhL7f3BwfWPCs0V7p1qJJnSEf1/y
 dzggA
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
On restore, power the port down and bring it up as on resume, because
the kernel that loaded the image may have left it in any state.

Fixes: 013dd3d5e183 ("PCI: rockchip: Add system PM support")
Signed-off-by: Igor Velkov <iav@iav.lv>
---
Tested on pci/next of 7 Dec with this patch, before the firmware suspend
check was added (it is false on these paths), ROCK Pi 4A with a WD SN770
NVMe: 5 of 5 hibernation cycles restored; s2idle 10 of 10 with ASPM
disabled (NVMe in D3hot, port powered down) and 5 of 5 with ASPM L1
(NVMe left in D0, port left up), the NVMe readable after each. Deep
sleep does not resume on this board, so the firmware suspend path is
untested.
---
Changes in v2:
- Broadcast PME_Turn_Off only if pci_host_common_d3cold_possible()
  allows D3cold, instead of dropping the freeze and thaw callbacks (Mani)
- Keep powering the port down on firmware suspend
- Keep the callbacks listed one by one, now with freeze and thaw:
  NOIRQ_SYSTEM_SLEEP_PM_OPS() followed by .restore_noirq trips
  -Woverride-init with W=1
- Drop the comment above the pm_ops (Mani)
- Say "Fix" in the subject, add the Fixes tag (Mani)
- Rebase onto pci/next 403f34154288
- Link to v1: https://lore.kernel.org/r/20261119-b4-rockchip-pcie-hib-v1-1-05df24cc77e6@iav.lv
---
 drivers/pci/controller/Kconfig              |  1 +
 drivers/pci/controller/pcie-rockchip-host.c | 42 +++++++++++++++++++++++++++--
 drivers/pci/controller/pcie-rockchip.h      |  1 +
 3 files changed, 42 insertions(+), 2 deletions(-)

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
index 1e1556e436b8..285429225efd 100644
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
@@ -844,8 +846,15 @@ static int rockchip_pcie_wait_l2(struct rockchip_pcie *rockchip)
 static int rockchip_pcie_suspend_noirq(struct device *dev)
 {
 	struct rockchip_pcie *rockchip = dev_get_drvdata(dev);
+	struct pci_host_bridge *bridge = pci_host_bridge_from_priv(rockchip);
+	bool pme_capable;
 	int ret;
 
+	/* Keep the link up unless firmware suspend or D3cold may cut power */
+	if (!pm_suspend_via_firmware() &&
+	    !pci_host_common_d3cold_possible(bridge, &pme_capable))
+		return 0;
+
 	/* disable core and cli int since we don't need to ack PME_ACK */
 	rockchip_pcie_write(rockchip, (PCIE_CLIENT_INT_CLI << 16) |
 			    PCIE_CLIENT_INT_CLI, PCIE_CLIENT_INT_MASK);
@@ -863,6 +872,8 @@ static int rockchip_pcie_suspend_noirq(struct device *dev)
 
 	regulator_disable(rockchip->vpcie0v9);
 
+	rockchip->powered_down = true;
+
 	return ret;
 }
 
@@ -871,6 +882,9 @@ static int rockchip_pcie_resume_noirq(struct device *dev)
 	struct rockchip_pcie *rockchip = dev_get_drvdata(dev);
 	int err;
 
+	if (!rockchip->powered_down)
+		return 0;
+
 	err = regulator_enable(rockchip->vpcie0v9);
 	if (err) {
 		dev_err(dev, "fail to enable vpcie0v9 regulator\n");
@@ -893,6 +907,8 @@ static int rockchip_pcie_resume_noirq(struct device *dev)
 	rockchip_pcie_update_txcredit_mui(rockchip);
 	rockchip_pcie_enable_interrupts(rockchip);
 
+	rockchip->powered_down = false;
+
 	return 0;
 
 err_err_deinit_port:
@@ -904,6 +920,24 @@ static int rockchip_pcie_resume_noirq(struct device *dev)
 	return err;
 }
 
+static int rockchip_pcie_restore_noirq(struct device *dev)
+{
+	struct rockchip_pcie *rockchip = dev_get_drvdata(dev);
+
+	/*
+	 * The boot kernel may have left the port in any state. Drop the PHY,
+	 * clock and 0.9 V references held in the image so resume starts afresh.
+	 */
+	if (!rockchip->powered_down) {
+		rockchip_pcie_deinit_phys(rockchip);
+		rockchip_pcie_disable_clocks(rockchip);
+		regulator_disable(rockchip->vpcie0v9);
+		rockchip->powered_down = true;
+	}
+
+	return rockchip_pcie_resume_noirq(dev);
+}
+
 static int rockchip_pcie_probe(struct platform_device *pdev)
 {
 	struct rockchip_pcie *rockchip;
@@ -1012,8 +1046,12 @@ static void rockchip_pcie_remove(struct platform_device *pdev)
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
index b5da15601b58..51877678d3df 100644
--- a/drivers/pci/controller/pcie-rockchip.h
+++ b/drivers/pci/controller/pcie-rockchip.h
@@ -324,6 +324,7 @@ struct rockchip_pcie {
 	void    __iomem *msg_region;
 	phys_addr_t msg_bus_addr;
 	bool is_rc;
+	bool powered_down;
 	struct resource *mem_res;
 };
 

---
base-commit: 403f34154288a368cfbf97fc654ecfdb1894b60e
change-id: 20261119-b4-rockchip-pcie-hib-004e1adc4042

Best regards,
-- 
Igor Velkov <iav@iav.lv>

