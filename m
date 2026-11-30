From: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
Date: Tue, 01 Dec 2026 02:56:31 +0400
Subject: [PATCH net] net: wwan: t7xx: Do not call pcim_enable_device() on
 every reinit
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261201-s2p-d64-v1-1-c9147b2eedb0@mbzuai.ac.ae>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yWMQQ6CQBAEv0L67CbOIJvoV4wHgQbGw0p20JgQ/
 s6qx6pUaoUzGx2XakXm29yeqYAcKnTTPY0M1heGHjWK6Dm4zqGPp8BamthE1oMoSj1nDvb5na5
 IXHD7S3+1D3bL94Ft2wGg6Yh1cAAAAA==
X-Change-ID: 20261129-s2p-d64-e315656e3f12
To: Chandrashekar Devegowda <chandrashekar.devegowda@intel.com>, 
 Liu Haijun <haijun.liu@mediatek.com>, 
 Ricardo Martinez <ricardo.martinez@linux.intel.com>, 
 Loic Poulain <loic.poulain@oss.qualcomm.com>, 
 Sergey Ryazanov <ryazanov.s.a@gmail.com>, 
 Johannes Berg <johannes@sipsolutions.net>, 
 Andrew Lunn <andrew+netdev@lunn.ch>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>, 
 Philipp Stanner <pstanner@redhat.com>, 
 =?utf-8?q?Krzysztof_Wilczy=C5=84ski?= <kwilczynski@kernel.org>, 
 Bjorn Helgaas <bhelgaas@google.com>
Cc: netdev@vger.kernel.org, 
 Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796079393; l=1796;
 i=arina.kharlamova@mbzuai.ac.ae; s=20261123; h=from:subject:message-id;
 bh=bWj0mLyUX9+I8qhbn3+DL9caJUiPL2Ixy8dqFiW043o=;
 b=44oUuQv5+k4mgy+UtmXIyNEbgQfVUqzwRr4HSeUgg1914i+FcGzhH3nA0c78RzjPNGYH4QWms
 MG3q8PsVFPXB6JsMrVHYTEWNHtmnyRwtMEmOgdqySczWDLCOh0eaJ2u
X-Developer-Key: i=arina.kharlamova@mbzuai.ac.ae; a=ed25519;
 pk=DzQWwMpUtJvSDuzprqvRdbrC72n4Sq8dW6cq3NRt2Mk=
X-Endpoint-Received: by B4 Relay for arina.kharlamova@mbzuai.ac.ae/20261123 with auth_id=1625
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

t7xx_pcie_reinit() runs on resume from L2 or L3 and on every reprobe
after a modem reset. It calls pcim_enable_device(), which did nothing
for an already enabled managed device until commit 77f79ac8de0f
("PCI: Remove struct pci_devres.enabled status bit"). Since then each
call raises the enable count. Since commit f748a07a0b64 ("PCI: Remove
legacy pcim_release()") each call also registers a new
pcim_disable_device() devres action, and the actions pile up until the
device is unbound.

The device is enabled once in t7xx_pci_probe() and the driver never
disables it, so drop the call from the reinit path.

Fixes: 77f79ac8de0f ("PCI: Remove struct pci_devres.enabled status bit")
Fixes: f748a07a0b64 ("PCI: Remove legacy pcim_release()")
Signed-off-by: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
---
Found by checks derived from the spec2patch kernel API specifications,
with the help of an AI coding assistant (Claude); I reviewed the
analysis and the fix.
---
 drivers/net/wwan/t7xx/t7xx_pci.c | 6 ------
 1 file changed, 6 deletions(-)

diff --git a/drivers/net/wwan/t7xx/t7xx_pci.c b/drivers/net/wwan/t7xx/t7xx_pci.c
index c51c3b267186..47593e759238 100644
--- a/drivers/net/wwan/t7xx/t7xx_pci.c
+++ b/drivers/net/wwan/t7xx/t7xx_pci.c
@@ -496,12 +496,6 @@ static void t7xx_pcie_interrupt_reinit(struct t7xx_pci_dev *t7xx_dev)
 
 static int t7xx_pcie_reinit(struct t7xx_pci_dev *t7xx_dev, bool is_d3)
 {
-	int ret;
-
-	ret = pcim_enable_device(t7xx_dev->pdev);
-	if (ret)
-		return ret;
-
 	t7xx_pcie_mac_atr_init(t7xx_dev);
 	t7xx_pcie_interrupt_reinit(t7xx_dev);
 

---
base-commit: 25faec9ce61c01fb45abf812a222c5b43c3cd5c5
change-id: 20261129-s2p-d64-e315656e3f12

Best regards,
--  
Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>

