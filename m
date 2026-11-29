From: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
Date: Sun, 29 Nov 2026 11:28:17 +0400
Subject: [PATCH net] net: qcom/emac: only disable the clocks that probe
 enabled
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261129-s2p-v09-v1-1-6b488c52f34e@mbzuai.ac.ae>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yWMQQqDMBQFryJv3YCJIsSriIs2+anfRQz5Ggri3
 Zva5QzDnBDKTIKxOZGpsPAWK+hHA7c845sU+8owrRm0NlaJSaq0VgXqtO+s874PqHXKFPhznyZ
 E2jH/pRyvldz+e+C6vvFuaWxwAAAA
X-Change-ID: 20261129-s2p-v09-fe31d39cdd4f
To: Timur Tabi <timur@kernel.org>, Andrew Lunn <andrew+netdev@lunn.ch>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>
Cc: Timur Tabi <timur@codeaurora.org>, netdev@vger.kernel.org, 
 Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1795937298; l=3490;
 i=arina.kharlamova@mbzuai.ac.ae; s=20261123; h=from:subject:message-id;
 bh=bMDYyP+WO1DQzCjKpJDWgKiWNvaRuSPA7lgHX2fFrj8=;
 b=eLf4UAWsb7IKIMUOY64Eo/wWWOoEWa1trTAUhDAzXk8eCidQJxG4cuN/ufWtUYledD+iNjzvt
 HGK5pXhg1TUBp8ommg8rpWfFDarszSg7q0MNnRvKk1Prw0auB8HZEuL
X-Developer-Key: i=arina.kharlamova@mbzuai.ac.ae; a=ed25519;
 pk=DzQWwMpUtJvSDuzprqvRdbrC72n4Sq8dW6cq3NRt2Mk=
X-Endpoint-Received: by B4 Relay for arina.kharlamova@mbzuai.ac.ae/20261123 with auth_id=1625
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

emac_probe() enables three clocks in emac_clks_phase1_init() and the
other four in emac_clks_phase2_init(), but every error path after
phase 1 runs emac_clks_teardown(), which disables and unprepares all
seven. When emac_phy_config(), emac_sgmii_config() or phase 2 itself
fails, the clock core warns about clocks that are already disabled
and unprepared, and a clock shared with another consumer loses that
consumer's reference.

Let phase 2 undo its own clocks on failure. In probe, disable the phase
2 clocks only on the path taken after phase 2 succeeded, and only the
phase 1 clocks on the earlier ones.

Fixes: b9b17debc69d ("net: emac: emac gigabit ethernet controller driver")
Signed-off-by: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
---
Found by the spec2patch formal prover, with the help of an AI coding
assistant (Claude); I reviewed the analysis and the fix.
---
 drivers/net/ethernet/qualcomm/emac/emac.c | 43 ++++++++++++++++++++++++++-----
 1 file changed, 37 insertions(+), 6 deletions(-)

diff --git a/drivers/net/ethernet/qualcomm/emac/emac.c b/drivers/net/ethernet/qualcomm/emac/emac.c
index 699a8afc214a..8b70412d8cef 100644
--- a/drivers/net/ethernet/qualcomm/emac/emac.c
+++ b/drivers/net/ethernet/qualcomm/emac/emac.c
@@ -513,21 +513,51 @@ static int emac_clks_phase2_init(struct platform_device *pdev,
 
 	ret = clk_set_rate(adpt->clk[EMAC_CLK_HIGH_SPEED], 125000000);
 	if (ret)
-		return ret;
+		goto disable_clk_tx;
 
 	ret = clk_set_rate(adpt->clk[EMAC_CLK_MDIO], 25000000);
 	if (ret)
-		return ret;
+		goto disable_clk_tx;
 
 	ret = clk_prepare_enable(adpt->clk[EMAC_CLK_MDIO]);
 	if (ret)
-		return ret;
+		goto disable_clk_tx;
 
 	ret = clk_prepare_enable(adpt->clk[EMAC_CLK_RX]);
 	if (ret)
-		return ret;
+		goto disable_clk_mdio;
+
+	ret = clk_prepare_enable(adpt->clk[EMAC_CLK_SYS]);
+	if (ret)
+		goto disable_clk_rx;
+
+	return 0;
 
-	return clk_prepare_enable(adpt->clk[EMAC_CLK_SYS]);
+disable_clk_rx:
+	clk_disable_unprepare(adpt->clk[EMAC_CLK_RX]);
+disable_clk_mdio:
+	clk_disable_unprepare(adpt->clk[EMAC_CLK_MDIO]);
+disable_clk_tx:
+	clk_disable_unprepare(adpt->clk[EMAC_CLK_TX]);
+
+	return ret;
+}
+
+/* Disable the clocks emac_clks_phase1_init enabled */
+static void emac_clks_phase1_teardown(struct emac_adapter *adpt)
+{
+	clk_disable_unprepare(adpt->clk[EMAC_CLK_HIGH_SPEED]);
+	clk_disable_unprepare(adpt->clk[EMAC_CLK_CFG_AHB]);
+	clk_disable_unprepare(adpt->clk[EMAC_CLK_AXI]);
+}
+
+/* Disable the clocks emac_clks_phase2_init enabled */
+static void emac_clks_phase2_teardown(struct emac_adapter *adpt)
+{
+	clk_disable_unprepare(adpt->clk[EMAC_CLK_SYS]);
+	clk_disable_unprepare(adpt->clk[EMAC_CLK_RX]);
+	clk_disable_unprepare(adpt->clk[EMAC_CLK_MDIO]);
+	clk_disable_unprepare(adpt->clk[EMAC_CLK_TX]);
 }
 
 static void emac_clks_teardown(struct emac_adapter *adpt)
@@ -707,11 +737,12 @@ static int emac_probe(struct platform_device *pdev)
 
 err_undo_napi:
 	netif_napi_del(&adpt->rx_q.napi);
+	emac_clks_phase2_teardown(adpt);
 err_undo_mdiobus:
 	put_device(&adpt->phydev->mdio.dev);
 	mdiobus_unregister(adpt->mii_bus);
 err_undo_clocks:
-	emac_clks_teardown(adpt);
+	emac_clks_phase1_teardown(adpt);
 err_undo_netdev:
 	free_netdev(netdev);
 

---
base-commit: 25faec9ce61c01fb45abf812a222c5b43c3cd5c5
change-id: 20261129-s2p-v09-fe31d39cdd4f

Best regards,
--  
Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>

