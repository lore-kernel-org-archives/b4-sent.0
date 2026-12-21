From: Weidong Wang <weidongw@illinois.edu>
Date: Mon, 21 Dec 2026 16:42:38 -0600
Subject: [PATCH net v2 2/3] net: xgene: Do not leave the MDIO bus
 registered on errors
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261221-kbug-l2876-v2-2-1f49adf9b0e9@illinois.edu>
References: <20261221-kbug-l2876-v2-0-1f49adf9b0e9@illinois.edu>
In-Reply-To: <20261221-kbug-l2876-v2-0-1f49adf9b0e9@illinois.edu>
To: Iyappan Subramanian <iyappan@os.amperecomputing.com>, 
 Keyur Chudgar <keyur@os.amperecomputing.com>, 
 Quan Nguyen <quan@os.amperecomputing.com>, 
 Andrew Lunn <andrew+netdev@lunn.ch>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>, 
 Heiner Kallweit <hkallweit1@gmail.com>
Cc: Russell King <linux@armlinux.org.uk>, netdev@vger.kernel.org, 
 Weidong Wang <weidongw@illinois.edu>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797892957; l=1735;
 i=weidongw@illinois.edu; s=20261108; h=from:subject:message-id;
 bh=QuPAmLh9sYDAP6x3aRyhCgzZHk7RwERRutWvugPtvT0=;
 b=8/y+KzngACDgcrrwFnaFkGZ7dEgjUvh9/eWLLOQNZ/Cnb6J5TkQdZ/h8RWcCr50RkcDxMaLTk
 hk8ygpKdP80AjfqEX/7ToT5MrKQ0yjgdF+jPquYJnQUubL1q2+9mIy7
X-Developer-Key: i=weidongw@illinois.edu; a=ed25519;
 pk=DR2S1xPEa5sELrWPfOpvUphJQ2VHC+MDc/wJavE/ifg=
X-Endpoint-Received: by B4 Relay for weidongw@illinois.edu/20261108 with auth_id=1449
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

On the non-DT path, xgene_mdiobus_register() returns -EINVAL or -EIO
after mdiobus_register() has succeeded and leaves the bus registered.
xgene_enet_mdio_config() then calls mdiobus_free(), which triggers the
"not in UNREGISTERED state" WARN and leaks the registered bus device.

Read the PHY address before registering the bus, so that -EINVAL is
returned with nothing to undo. The PHY can only be registered on a
registered bus, so unregister the bus when xgene_enet_phy_register()
fails.

Fixes: de7b5b3d790a ("net: eth: xgene: change APM X-Gene SoC platform ethernet to support ACPI")
Signed-off-by: Weidong Wang <weidongw@illinois.edu>
---
 drivers/net/ethernet/apm/xgene/xgene_enet_hw.c | 14 ++++++++------
 1 file changed, 8 insertions(+), 6 deletions(-)

diff --git a/drivers/net/ethernet/apm/xgene/xgene_enet_hw.c b/drivers/net/ethernet/apm/xgene/xgene_enet_hw.c
index 2926e1e59941..c078a2498a86 100644
--- a/drivers/net/ethernet/apm/xgene/xgene_enet_hw.c
+++ b/drivers/net/ethernet/apm/xgene/xgene_enet_hw.c
@@ -918,20 +918,22 @@ static int xgene_mdiobus_register(struct xgene_enet_pdata *pdata,
 	/* Mask out all PHYs from auto probing. */
 	mdio->phy_mask = ~0;
 
-	/* Register the MDIO bus */
-	ret = mdiobus_register(mdio);
-	if (ret)
-		return ret;
-
 	ret = device_property_read_u32(dev, "phy-channel", &phy_addr);
 	if (ret)
 		ret = device_property_read_u32(dev, "phy-addr", &phy_addr);
 	if (ret)
 		return -EINVAL;
 
+	/* Register the MDIO bus */
+	ret = mdiobus_register(mdio);
+	if (ret)
+		return ret;
+
 	phy = xgene_enet_phy_register(mdio, phy_addr);
-	if (!phy)
+	if (!phy) {
+		mdiobus_unregister(mdio);
 		return -EIO;
+	}
 
 	return ret;
 }

-- 
2.56.1

