From: Joshua Warren <joshua.s.warren@gmail.com>
Date: Sat, 19 Dec 2026 10:27:16 -0600
Subject: [PATCH net v3] net: atlantic: drop redundant PCI state restore in
 atl_resume_common
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261219-b4-atlantic-net-v3-v3-1-554ff351e8e4@gmail.com>
X-B4-Tracking: v=1; b=H4sIAGSwJmsC/yWMQQ6CMBREr0Jm7U9sS6xyFeOiLV/9hFTTVkJCu
 DtFlm8y7y3InIQzumZB4kmyfGIFc2oQ3i6+mKSvDH3WF6XVjXxLrowuFgkUudBkyBkO2lrl7bV
 FFb+JnzL/o3fUDx7HmH9+4FD2HNZ1AzmgFZl7AAAA
X-Change-ID: 20261219-b4-atlantic-net-v3-a3ec2771b784
To: Sukhdeep Singh <sukhdeeps@marvell.com>
Cc: Andrew Lunn <andrew+netdev@lunn.ch>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>, 
 Willem de Bruijn <willemb@google.com>, Simon Horman <horms@kernel.org>, 
 netdev@vger.kernel.org, linux-kernel@vger.kernel.org, 
 stable@vger.kernel.org, Joshua Warren <joshua.s.warren@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797697637; l=3445;
 i=joshua.s.warren@gmail.com; s=20261219; h=from:subject:message-id;
 bh=iTtjLMviNK90C7lEv2/14HhKJH+8BDc474qjL1pCFtU=;
 b=op2YtmRySTPWpHW1N6NMsXBcEHaKgF3/VQk5G8DqYP0DFEY6d6tDl8b4VMpzmjHV4uQHC0fr0
 i973t64zxCqCuvoTidK6W/+b07cKNe8n3A7JNPpGaNveXoxQsoYGo6m
X-Developer-Key: i=joshua.s.warren@gmail.com; a=ed25519;
 pk=gWXk6dgJENx57crDiv+dwLFKB9yZU9q6+oi/N54jOuo=
X-Endpoint-Received: by B4 Relay for joshua.s.warren@gmail.com/20261219 with auth_id=1933
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

aq_pm_ops uses generic dev_pm_ops callbacks and relies on the PCI PM core
to save and restore PCI configuration space and power state across sleep.
aq_suspend_common() never calls pci_save_state(), yet atl_resume_common()
unconditionally calls pci_set_power_state(pdev, PCI_D0) and
pci_restore_state(pdev).

If system suspend aborts after dpm_suspend_start() and before
dpm_suspend_noirq() (for example on an early wakeup event, another device
failing suspend, or pm_test=devices), pci_pm_suspend_noirq() never runs
and pci_save_state() has never populated pdev->saved_config_space. Because
pci_restore_state() does not check dev->state_saved, atl_resume_common()
overwrites PCI_COMMAND (clearing PCI_COMMAND_MEMORY and
PCI_COMMAND_MASTER) and the BARs with zeroes before pci_restore_msi_state()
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

Fixes: 8aaa112a57c1 ("net: atlantic: refactoring pm logic")
Signed-off-by: Joshua Warren <joshua.s.warren@gmail.com>
---
v3:
  - rebase onto latest net and resend without mail-client line wrapping
v2: https://lore.kernel.org/netdev/CADjP6_BWD0opw9QBK3hANUUzkTG+cvOMJW-LA_FTGGZZiSyRfQ@mail.gmail.com/
  - rebase cleanly onto latest net tree
  - document production discovery and hardware testing in commit message
v1: https://lore.kernel.org/netdev/CADjP6_DcFfzn3MvzurrSkXAoA=ybCQeGkV-_7JqCYXHj1fPjrQ@mail.gmail.com/
---
 drivers/net/ethernet/aquantia/atlantic/aq_pci_func.c | 8 +-------
 1 file changed, 1 insertion(+), 7 deletions(-)

diff --git a/drivers/net/ethernet/aquantia/atlantic/aq_pci_func.c b/drivers/net/ethernet/aquantia/atlantic/aq_pci_func.c
index 7a4afd25d240..c58cf898647b 100644
--- a/drivers/net/ethernet/aquantia/atlantic/aq_pci_func.c
+++ b/drivers/net/ethernet/aquantia/atlantic/aq_pci_func.c
@@ -399,17 +399,11 @@ static int aq_suspend_common(struct device *dev)
 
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
base-commit: d8c41f8aceb7fa355df5af7c0ea51675489c25f6
change-id: 20261219-b4-atlantic-net-v3-a3ec2771b784

Best regards,
--  
Joshua Warren <joshua.s.warren@gmail.com>

