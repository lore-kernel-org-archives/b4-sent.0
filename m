From: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
Date: Tue, 01 Dec 2026 23:17:11 +0400
Subject: [PATCH] ata: pata_macio: Do not disable the PCI device on suspend
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261201-s2p-d104-v1-1-df4a9ef2b79d@mbzuai.ac.ae>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQ5AMBCF4avIrDVpJ6WJq4gFOhgLpINIpHdXL
 L/kf+8GocAkUGU3BDpZeF0STJ5BP7XLSIp9MqDG0qA2SnBT3mirqMXCWXIW0UHKt0ADX99V3fy
 Wo5up3989xPgAnl4zNmwAAAA=
X-Change-ID: 20261201-s2p-d104-ea2574e74227
To: Damien Le Moal <dlemoal@kernel.org>, Niklas Cassel <cassel@kernel.org>, 
 =?utf-8?q?Krzysztof_Wilczy=C5=84ski?= <kwilczynski@kernel.org>, 
 Bjorn Helgaas <bhelgaas@google.com>, Philipp Stanner <phasta@kernel.org>
Cc: linux-ide@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Weidong Wang <weidongw@illinois.edu>, linux-pci@vger.kernel.org, 
 linuxppc-dev@lists.ozlabs.org, 
 Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796152641; l=3033;
 i=arina.kharlamova@mbzuai.ac.ae; s=20261123; h=from:subject:message-id;
 bh=j0ZGRiEgB7QV2nLkYBgbZHY9oHs+pcnsO4kzb0X0nKc=;
 b=j+c3WdohuHnTtGPvPJVRIGRwr7lIqXdsbQGb7Y9oiD8Qcb1xePrCQsspBssVMGS8WarVacBub
 yXurFcrRkPtCZ1uvDs+HZ7feOdkTCQcoq3USk2s0x+HFr06wfRfcbIe
X-Developer-Key: i=arina.kharlamova@mbzuai.ac.ae; a=ed25519;
 pk=DzQWwMpUtJvSDuzprqvRdbrC72n4Sq8dW6cq3NRt2Mk=
X-Endpoint-Received: by B4 Relay for arina.kharlamova@mbzuai.ac.ae/20261123 with auth_id=1625
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

pata_macio_suspend() disables the PCI device with pci_disable_device(),
and pata_macio_reset_hw() enables it again on resume with
pcim_enable_device(). Since commit f748a07a0b64 ("PCI: Remove legacy
pcim_release()") every pcim_enable_device() call adds a
pcim_disable_device() devres action, so each suspend and resume leaves
one more action behind. On unbind they all run, and every one after
the first warns about disabling an already disabled device.

The device is enabled with pcim_enable_device() in probe and stays
managed until unbind, so the driver should not disable and enable it by
hand. On suspend, clear only the bus master bit, which is all that
pci_disable_device() did on this hardware, and set it again on resume
without enabling the device.

Fixes: f748a07a0b64 ("PCI: Remove legacy pcim_release()")
Signed-off-by: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
---
I found this while checking the other drivers that call
pcim_enable_device() again on resume, after the discussion of the t7xx
fix:
https://lore.kernel.org/all/20261201-s2p-d64-v1-1-c9147b2eedb0@mbzuai.ac.ae/

Weidong Wang's patch for ata_pci_device_do_resume() fixes the same
problem in libata core by switching resume to pci_enable_device():
https://lore.kernel.org/all/20261128-kbug-l080-v1-1-90f7309990ea@illinois.edu/
Philipp replied there that a driver should either use only pcim_ and
never undo it, or use only the pci_ functions. This patch takes the
first way, so the device is no longer disabled on suspend.

With the help of an AI coding assistant (Claude); I reviewed the
analysis and the fix. Not triggered at runtime. Compile-tested only
(powerpc pmac32_defconfig), not tested on hardware.
---
 drivers/ata/pata_macio.c | 12 ++----------
 1 file changed, 2 insertions(+), 10 deletions(-)

diff --git a/drivers/ata/pata_macio.c b/drivers/ata/pata_macio.c
index a11a1eae2ae8..ba946a4116c3 100644
--- a/drivers/ata/pata_macio.c
+++ b/drivers/ata/pata_macio.c
@@ -788,16 +788,8 @@ static void pata_macio_reset_hw(struct pata_macio_priv *priv, int resume)
 
 	/* If resuming a PCI device, restore the config space here */
 	if (priv->pdev && resume) {
-		int rc;
-
 		pci_restore_state(priv->pdev);
-		rc = pcim_enable_device(priv->pdev);
-		if (rc)
-			dev_err(&priv->pdev->dev,
-				"Failed to enable device after resume (%d)\n",
-				rc);
-		else
-			pci_set_master(priv->pdev);
+		pci_set_master(priv->pdev);
 	}
 
 	/* On Kauai, initialize the FCR. We don't perform a reset, doesn't really
@@ -898,7 +890,7 @@ static int pata_macio_do_suspend(struct pata_macio_priv *priv, pm_message_t mesg
 	 */
 	if (priv->pdev) {
 		pci_save_state(priv->pdev);
-		pci_disable_device(priv->pdev);
+		pci_clear_master(priv->pdev);
 	}
 
 	/* Disable the bus on older machines and the cell on kauai */

---
base-commit: d8f7cc53ae072fb64f98d95e1acb7221a5fd6eae
change-id: 20261201-s2p-d104-ea2574e74227

Best regards,
--  
Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>

