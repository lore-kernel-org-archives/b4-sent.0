From: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
Date: Tue, 01 Dec 2026 23:14:13 +0400
Subject: [PATCH net] net: stmmac: intel: Do not call pcim_enable_device()
 on resume
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261201-s2p-d103-v1-1-4304d05f8af8@mbzuai.ac.ae>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yWMQQqDMBQFryJv3UCSihivUrqI5qvfRZR8lULw7
 k3rcoZhMoQSk6CrMhKdLLzGAuZRYZh9nEhxKAyrbWOsNkrspoLRT1Vr713t2t61ASXfEo38+a9
 eiLTjfUs5+oWG/TfBdX0BchpjWnEAAAA=
X-Change-ID: 20261201-s2p-d103-40aa9498b98d
To: Maxime Chevallier <maxime.chevallier@bootlin.com>, 
 Andrew Lunn <andrew+netdev@lunn.ch>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>, 
 Maxime Coquelin <mcoquelin.stm32@gmail.com>, 
 Alexandre Torgue <alexandre.torgue@foss.st.com>, 
 Bjorn Helgaas <bhelgaas@google.com>, 
 =?utf-8?q?Krzysztof_Wilczy=C5=84ski?= <kwilczynski@kernel.org>, 
 Philipp Stanner <phasta@kernel.org>
Cc: netdev@vger.kernel.org, linux-stm32@st-md-mailman.stormreply.com, 
 linux-arm-kernel@lists.infradead.org, linux-pci@vger.kernel.org, 
 Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796152581; l=2145;
 i=arina.kharlamova@mbzuai.ac.ae; s=20261123; h=from:subject:message-id;
 bh=rFvvbm+G/C1TFRCWgLXbVSwvaHvzktYa44u7OeGvpRE=;
 b=bWXn+vizcWOQjMhOIiiMTzKwMozEJL32rbICRLDFZa5w8K5l9+A5dvU3GL8C4h9+8wZkpH6yC
 fGfR0TN0dvlDTLYlxw90E9Zl4Q9jFZhHb4qxfojbL9CauHWEeNgKkmD
X-Developer-Key: i=arina.kharlamova@mbzuai.ac.ae; a=ed25519;
 pk=DzQWwMpUtJvSDuzprqvRdbrC72n4Sq8dW6cq3NRt2Mk=
X-Endpoint-Received: by B4 Relay for arina.kharlamova@mbzuai.ac.ae/20261123 with auth_id=1625
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

intel_eth_pci_resume() calls pcim_enable_device() although the device
is enabled in probe and intel_eth_pci_suspend() does not disable it.
Since commit 77f79ac8de0f ("PCI: Remove struct pci_devres.enabled
status bit") each call raises the enable count. Since commit
f748a07a0b64 ("PCI: Remove legacy pcim_release()") each call also adds
a pcim_disable_device() devres action. Both pile up with every
suspend and resume until the device is unbound. The call does not
touch the hardware, because the enable count is already above zero
there.

The device stays enabled across suspend, so drop the call.

Fixes: 77f79ac8de0f ("PCI: Remove struct pci_devres.enabled status bit")
Fixes: f748a07a0b64 ("PCI: Remove legacy pcim_release()")
Signed-off-by: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
---
I found this while checking the other drivers that call
pcim_enable_device() again on resume, after the discussion of the t7xx
fix:
https://lore.kernel.org/all/20261201-s2p-d64-v1-1-c9147b2eedb0@mbzuai.ac.ae/

With the help of an AI coding assistant (Claude); I reviewed the
analysis and the fix. Not triggered at runtime. Compile-tested only,
not tested on hardware.
---
 drivers/net/ethernet/stmicro/stmmac/dwmac-intel.c | 6 ------
 1 file changed, 6 deletions(-)

diff --git a/drivers/net/ethernet/stmicro/stmmac/dwmac-intel.c b/drivers/net/ethernet/stmicro/stmmac/dwmac-intel.c
index fcd8008545c2..d624f61a35d9 100644
--- a/drivers/net/ethernet/stmicro/stmmac/dwmac-intel.c
+++ b/drivers/net/ethernet/stmicro/stmmac/dwmac-intel.c
@@ -1269,15 +1269,9 @@ static int intel_eth_pci_suspend(struct device *dev, void *bsp_priv)
 static int intel_eth_pci_resume(struct device *dev, void *bsp_priv)
 {
 	struct pci_dev *pdev = to_pci_dev(dev);
-	int ret;
 
 	pci_restore_state(pdev);
 	pci_set_power_state(pdev, PCI_D0);
-
-	ret = pcim_enable_device(pdev);
-	if (ret)
-		return ret;
-
 	pci_set_master(pdev);
 
 	return 0;

---
base-commit: c712df600d056cc35ef7621e43c8e12513bae886
change-id: 20261201-s2p-d103-40aa9498b98d

Best regards,
--  
Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>

