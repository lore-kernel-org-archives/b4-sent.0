From: Weidong Wang <weidongw@illinois.edu>
Date: Thu, 17 Dec 2026 15:29:38 -0600
Subject: [PATCH net 2/3] net: xgene: Unregister the MDIO bus on
 xgene_mdiobus_register() errors
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261217-kbug-l2876-v1-2-d94a49a35915@illinois.edu>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797542976; l=1381;
 i=weidongw@illinois.edu; s=20261108; h=from:subject:message-id;
 bh=LQP/Ey/iQ8Hq04fIXZAKAPeSpCUzyS0EZI9H/gujzw4=;
 b=CVYvSFqP+nxwXZkrBQnr90OqC7NYHY+3P3ypiPtHLXTZGJYYudr2keW/T+q3H8lfEzxzhdMaF
 qc4Z3D/ZPrMDreragrK1qPl6bN5vYeTrPIuCSJPqGC8fdPDvTTX7Jtd
X-Developer-Key: i=weidongw@illinois.edu; a=ed25519;
 pk=DR2S1xPEa5sELrWPfOpvUphJQ2VHC+MDc/wJavE/ifg=
X-Endpoint-Received: by B4 Relay for weidongw@illinois.edu/20261108 with auth_id=1449
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

On the non-DT path, xgene_mdiobus_register() returns -EINVAL or -EIO
after mdiobus_register() has succeeded and leaves the bus registered.
xgene_enet_mdio_config() then calls mdiobus_free(), which triggers the
"not in UNREGISTERED state" WARN and leaks the registered bus device.

Unregister the bus before these two returns.

Found by a static analysis tool.

Fixes: de7b5b3d790a ("net: eth: xgene: change APM X-Gene SoC platform ethernet to support ACPI")
Signed-off-by: Weidong Wang <weidongw@illinois.edu>
---
 drivers/net/ethernet/apm/xgene/xgene_enet_hw.c | 8 ++++++--
 1 file changed, 6 insertions(+), 2 deletions(-)

diff --git a/drivers/net/ethernet/apm/xgene/xgene_enet_hw.c b/drivers/net/ethernet/apm/xgene/xgene_enet_hw.c
index b943016037de..9b4be36b68b0 100644
--- a/drivers/net/ethernet/apm/xgene/xgene_enet_hw.c
+++ b/drivers/net/ethernet/apm/xgene/xgene_enet_hw.c
@@ -926,12 +926,16 @@ static int xgene_mdiobus_register(struct xgene_enet_pdata *pdata,
 	ret = device_property_read_u32(dev, "phy-channel", &phy_addr);
 	if (ret)
 		ret = device_property_read_u32(dev, "phy-addr", &phy_addr);
-	if (ret)
+	if (ret) {
+		mdiobus_unregister(mdio);
 		return -EINVAL;
+	}
 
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

