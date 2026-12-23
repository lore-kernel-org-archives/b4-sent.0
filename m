From: Joshua Warren <joshua.s.warren@gmail.com>
Date: Wed, 23 Dec 2026 11:59:19 -0600
Subject: [PATCH net v4] net: atlantic: drop redundant PCI state restore in
 atl_resume_common
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261223-atlantic-net-v4-v4-1-ede15a635648@gmail.com>
X-B4-Tracking: v=1; b=H4sIAPcLLGsC/yWM2wrCMBBEf6XMswt1exH8FfEhjdN2i0RJYhFK/
 92oj2eYczYkRmPCudoQuVqyRyjQHir42YWJYrfC0Fr7o2ojLt9dyOYlMMvaSj3SD0677tQQxXp
 Gjvb+FS8oH1z/Y3oNC33+trDvH7W8qrx4AAAA
X-Change-ID: 20261223-atlantic-net-v4-0fecba25573e
To: Sukhdeep Singh <sukhdeeps@marvell.com>
Cc: Igor Russkikh <irusskikh@marvell.com>, 
 Andrew Lunn <andrew+netdev@lunn.ch>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>, 
 Willem de Bruijn <willemb@google.com>, Simon Horman <horms@kernel.org>, 
 Lukas Wunner <lukas@wunner.de>, Bjorn Helgaas <bhelgaas@google.com>, 
 "Rafael J. Wysocki" <rafael@kernel.org>, linux-pci@vger.kernel.org, 
 netdev@vger.kernel.org, linux-kernel@vger.kernel.org, 
 stable@vger.kernel.org, Joshua Warren <joshua.s.warren@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798048760; l=4747;
 i=joshua.s.warren@gmail.com; s=20261219; h=from:subject:message-id;
 bh=aNqTHOEkXhed2OIYdZ5llnrP47edCXuqcNSiHBDqjLI=;
 b=FEML+6f7YscU2/ZMCw7rw54RScp6aA4mAA2G4SbQFx3o7d+gOuHGJAiKfFyWmn/u1zhXWQ+eE
 YrTN9jTzU6WB3WQP5hQlpT9r8zEiNdmzDoEzMVuX3rvUTLv/vLOnC7M
X-Developer-Key: i=joshua.s.warren@gmail.com; a=ed25519;
 pk=gWXk6dgJENx57crDiv+dwLFKB9yZU9q6+oi/N54jOuo=
X-Endpoint-Received: by B4 Relay for joshua.s.warren@gmail.com/20261219 with auth_id=1933
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

aq_pm_ops uses generic dev_pm_ops callbacks and relies on the PCI PM core
to save and restore PCI configuration space and power state across sleep.
aq_suspend_common() never calls pci_save_state(), yet atl_resume_common()
unconditionally calls pci_set_power_state(pdev, PCI_D0) and
pci_restore_state(pdev), originally added by commit 8aaa112a57c1 ("net:
atlantic: refactoring pm logic").

Before commit a2f1e22390ac ("PCI/ERR: Ensure error recoverability at all
times"), those redundant calls were harmless: pci_pm_suspend() cleared
pci_dev->state_saved before calling aq_suspend_common(), and
pci_restore_state() returned early whenever !dev->state_saved. That commit
removed the early return from pci_restore_state() and added
pci_save_state(dev) in pci_bus_add_device() at enumeration time, before
aq_pci_probe() enables the device and bus mastering (pci_enable_device()
and pci_set_master()).

Now, if system suspend aborts after dpm_suspend_start() and before
dpm_suspend_noirq() (for example on an early wakeup event, another device
failing suspend, or pm_test=devices) without an earlier suspend cycle
having reached pci_pm_suspend_noirq(), atl_resume_common() calls
pci_restore_state() and restores that stale pre-probe snapshot. While
already-assigned BARs are left untouched by pci_restore_config_space()
(force=false), PCI_COMMAND reverts to its pre-enable value (clearing
PCI_COMMAND_MEMORY and PCI_COMMAND_MASTER) before pci_restore_msi_state()
sets DisINTx+, leaving PCI_COMMAND at 0x0400.

The immediately following aq_nic_init() -> hw_atl2_utils_soft_reset() then
writes HW_ATL2_MCP_HOST_REQ_INT_CLR_ADR (BAR0 + 0x0f08) to a
memory-disabled endpoint, triggering an AER Unsupported Request, 0xffffffff
MMIO reads, "atlantic: Boot code hanged", a WARN in aq_a2_fw_deinit(), and
a -ETIMEDOUT (-110) resume failure that leaves the NIC unusable until
driver reload and PCI reset.

On normal resume, thaw, and restore, the PCI PM core already restores D0
and saved config space in pci_pm_resume_noirq(), pci_pm_thaw_noirq(), and
pci_pm_restore_noirq() (and guards the error path in pci_pm_resume() and
pci_pm_restore() with pci_dev->state_saved). Drop the redundant calls from
atl_resume_common().

This issue was observed in production on an Apple M5 Max MacBook Pro
running Linux with a CalDigit Connect 10G Thunderbolt-to-10GbE adapter
driven by atlantic, where it reproduced on every sleep cycle. The fix
was tested on the same hardware and resolves the resume failure.

Fixes: a2f1e22390ac ("PCI/ERR: Ensure error recoverability at all times")
Signed-off-by: Joshua Warren <joshua.s.warren@gmail.com>
---
Changes in v4:
  - Update Fixes tag to a2f1e22390ac ("PCI/ERR: Ensure error recoverability
    at all times") and reference 8aaa112a57c1 in the commit message.
  - Clarify that pci_restore_state() restores the stale pre-probe snapshot
    saved by pci_bus_add_device() (reverting PCI_COMMAND to 0x0400 rather
    than zeroing already-assigned BARs).
  - CC linux-pci, blamed authors of a2f1e22390ac, and Igor Russkikh.
  - Rebase onto latest net.
  - Link to v3: https://lore.kernel.org/netdev/20261219-b4-atlantic-net-v3-v3-1-554ff351e8e4@gmail.com/

Changes in v3:
  - Rebase onto latest net and resend without mail-client line wrapping.
  - Link to v2: https://lore.kernel.org/netdev/CADjP6_BWD0opw9QBK3hANUUzkTG+cvOMJW-LA_FTGGZZiSyRfQ@mail.gmail.com/

Changes in v2:
  - Rebase cleanly onto latest net tree.
  - Document production discovery and hardware testing in commit message.
  - Link to v1: https://lore.kernel.org/netdev/CADjP6_DcFfzn3MvzurrSkXAoA=ybCQeGkV-_7JqCYXHj1fPjrQ@mail.gmail.com/
---
 drivers/net/ethernet/aquantia/atlantic/aq_pci_func.c | 8 +-------
 1 file changed, 1 insertion(+), 7 deletions(-)

diff --git a/drivers/net/ethernet/aquantia/atlantic/aq_pci_func.c b/drivers/net/ethernet/aquantia/atlantic/aq_pci_func.c
index 8b54fce96844..3b7eb2ad7117 100644
--- a/drivers/net/ethernet/aquantia/atlantic/aq_pci_func.c
+++ b/drivers/net/ethernet/aquantia/atlantic/aq_pci_func.c
@@ -400,17 +400,11 @@ static int aq_suspend_common(struct device *dev)
 
 static int atl_resume_common(struct device *dev)
 {
-	struct pci_dev *pdev = to_pci_dev(dev);
-	struct aq_nic_s *nic;
+	struct aq_nic_s *nic = pci_get_drvdata(to_pci_dev(dev));
 	int ret = 0;
 
-	nic = pci_get_drvdata(pdev);
-
 	rtnl_lock();
 
-	pci_set_power_state(pdev, PCI_D0);
-	pci_restore_state(pdev);
-
 	if (netif_running(nic->ndev)) {
 		ret = aq_nic_init(nic);
 		if (ret)

---
base-commit: c7e9456f54e0ca943a63b627386add955565b9fb
change-id: 20261223-atlantic-net-v4-0fecba25573e

Best regards,
--  
Joshua Warren <joshua.s.warren@gmail.com>

