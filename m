From: Weidong Wang <weidongw@illinois.edu>
Date: Wed, 30 Dec 2026 21:59:25 -0600
Subject: [PATCH net v3 1/3] net: xgene: Remove the MDIO bus in probe only
 after it was set up
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261230-kbug-l2876-v3-1-7708486d51db@illinois.edu>
References: <20261230-kbug-l2876-v3-0-7708486d51db@illinois.edu>
In-Reply-To: <20261230-kbug-l2876-v3-0-7708486d51db@illinois.edu>
To: Iyappan Subramanian <iyappan@os.amperecomputing.com>, 
 Keyur Chudgar <keyur@os.amperecomputing.com>, 
 Quan Nguyen <quan@os.amperecomputing.com>, Andrew Lunn <andrew@lunn.ch>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>, 
 Heiner Kallweit <hkallweit1@gmail.com>
Cc: Russell King <linux@armlinux.org.uk>, netdev@vger.kernel.org, 
 Weidong Wang <weidongw@illinois.edu>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798689564; l=1747;
 i=weidongw@illinois.edu; s=20261108; h=from:subject:message-id;
 bh=c74lh20nTtSzBVpWKSfnQtrVtX1yj+JbPd82E15pmQ4=;
 b=yf09uYIlkTv7p0KKoNCCXUGZ/2lGDM4tNiJ51XO01KbCGBjH2X9C47krAfHX2kokdyyFsu+KD
 UUKTQYKtwaUCen/cilCgr7pUrh0JFLHWkJaG62d+qlrxODNTczPqz1a
X-Developer-Key: i=weidongw@illinois.edu; a=ed25519;
 pk=DR2S1xPEa5sELrWPfOpvUphJQ2VHC+MDc/wJavE/ifg=
X-Endpoint-Received: by B4 Relay for weidongw@illinois.edu/20261108 with auth_id=1449
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The error path of xgene_enet_probe() calls xgene_enet_mdio_remove()
for an RGMII port without the MDIO driver also when
xgene_enet_init_hw() or xgene_enet_mdio_config() failed. In both
cases pdata->mdio_bus is NULL and mdiobus_unregister() dereferences
it.

Call xgene_enet_mdio_remove() only for the failures that follow a
successful xgene_enet_mdio_config().

Found by a static analysis tool.

Fixes: 183db4812794 ("drivers: net: xgene: Correct probe sequence handling")
Signed-off-by: Weidong Wang <weidongw@illinois.edu>
---
 drivers/net/ethernet/apm/xgene/xgene_enet_main.c | 9 ++++++---
 1 file changed, 6 insertions(+), 3 deletions(-)

diff --git a/drivers/net/ethernet/apm/xgene/xgene_enet_main.c b/drivers/net/ethernet/apm/xgene/xgene_enet_main.c
index 0e3be3a7d6e1..8ffa46fd3eb4 100644
--- a/drivers/net/ethernet/apm/xgene/xgene_enet_main.c
+++ b/drivers/net/ethernet/apm/xgene/xgene_enet_main.c
@@ -2080,7 +2080,7 @@ static int xgene_enet_probe(struct platform_device *pdev)
 			INIT_DELAYED_WORK(&pdata->link_work, link_state);
 
 		if (ret)
-			goto err1;
+			goto err_rings;
 	}
 
 	spin_lock_init(&pdata->stats_lock);
@@ -2103,13 +2103,16 @@ static int xgene_enet_probe(struct platform_device *pdev)
 	 * the effects of xgene_enet_napi_add()'s calls to netif_napi_add().
 	 */
 
+	if (!pdata->mdio_driver &&
+	    phy_interface_mode_is_rgmii(pdata->phy_mode))
+		xgene_enet_mdio_remove(pdata);
+
+err_rings:
 	xgene_enet_delete_desc_rings(pdata);
 
 err2:
 	if (pdata->mdio_driver)
 		xgene_enet_phy_disconnect(pdata);
-	else if (phy_interface_mode_is_rgmii(pdata->phy_mode))
-		xgene_enet_mdio_remove(pdata);
 err:
 	xgene_enet_gpiod_put(pdata);
 	free_netdev(ndev);

-- 
2.56.1

