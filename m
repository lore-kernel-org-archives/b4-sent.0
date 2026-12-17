From: Weidong Wang <weidongw@illinois.edu>
Date: Thu, 17 Dec 2026 15:29:37 -0600
Subject: [PATCH net 1/3] net: xgene: Check for a NULL MDIO bus in
 xgene_enet_mdio_remove()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261217-kbug-l2876-v1-1-d94a49a35915@illinois.edu>
References: <20261217-kbug-l2876-v1-0-d94a49a35915@illinois.edu>
In-Reply-To: <20261217-kbug-l2876-v1-0-d94a49a35915@illinois.edu>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797542976; l=1145;
 i=weidongw@illinois.edu; s=20261108; h=from:subject:message-id;
 bh=+7Zl49xsUp8Rn0HJ1/HcY+s/TOwPJZTsiVejU45Xi8A=;
 b=LBsZBmknFlgjDL0vJJBpMtyCKKPHqXQaktCR8cWdhi1IF60MT5aeo5zqSdkLz/Kx8ZM/J1Frj
 Yb0hps8h2sBBYB3HrP+hM159TgYG2oaaNno+1dYLIz5sBYfzxtP+SbO
X-Developer-Key: i=weidongw@illinois.edu; a=ed25519;
 pk=DR2S1xPEa5sELrWPfOpvUphJQ2VHC+MDc/wJavE/ifg=
X-Endpoint-Received: by B4 Relay for weidongw@illinois.edu/20261108 with auth_id=1449
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The error path of xgene_enet_probe() calls xgene_enet_mdio_remove()
for an RGMII port without the MDIO driver also when
xgene_enet_init_hw() or xgene_enet_mdio_config() failed. In both
cases pdata->mdio_bus is NULL and mdiobus_unregister() dereferences
it.

Return from xgene_enet_mdio_remove() when there is no bus.

Found by a static analysis tool.

Fixes: 183db4812794 ("drivers: net: xgene: Correct probe sequence handling")
Signed-off-by: Weidong Wang <weidongw@illinois.edu>
---
 drivers/net/ethernet/apm/xgene/xgene_enet_hw.c | 3 +++
 1 file changed, 3 insertions(+)

diff --git a/drivers/net/ethernet/apm/xgene/xgene_enet_hw.c b/drivers/net/ethernet/apm/xgene/xgene_enet_hw.c
index 2926e1e59941..b943016037de 100644
--- a/drivers/net/ethernet/apm/xgene/xgene_enet_hw.c
+++ b/drivers/net/ethernet/apm/xgene/xgene_enet_hw.c
@@ -985,6 +985,9 @@ void xgene_enet_mdio_remove(struct xgene_enet_pdata *pdata)
 	if (ndev->phydev)
 		phy_disconnect(ndev->phydev);
 
+	if (!pdata->mdio_bus)
+		return;
+
 	mdiobus_unregister(pdata->mdio_bus);
 	mdiobus_free(pdata->mdio_bus);
 	pdata->mdio_bus = NULL;

-- 
2.56.1

