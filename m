From: Weidong Wang <weidongw@illinois.edu>
Date: Mon, 21 Dec 2026 16:42:39 -0600
Subject: [PATCH net v2 3/3] net: mdio: xgene: Return NULL when PHY
 registration fails
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261221-kbug-l2876-v2-3-1f49adf9b0e9@illinois.edu>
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
 Andrew Lunn <andrew@lunn.ch>, Weidong Wang <weidongw@illinois.edu>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797892957; l=1291;
 i=weidongw@illinois.edu; s=20261108; h=from:subject:message-id;
 bh=kTDVuL2o21EkMm0KdbV3i5rizAnIZwfo9qrsg3B5264=;
 b=JuqplXP3GexUwRGLak23LXXbgJr+wV3O0u5Nrx1ebCm8PPQFngHfBNJwbwEGkYcVh+N4oDU9F
 l+Mj3XieQ/UDd06A/qhkUmIHeMeJQVuLqFNfeUZxPmdRFyWN7TPIc32
X-Developer-Key: i=weidongw@illinois.edu; a=ed25519;
 pk=DR2S1xPEa5sELrWPfOpvUphJQ2VHC+MDc/wJavE/ifg=
X-Endpoint-Received: by B4 Relay for weidongw@illinois.edu/20261108 with auth_id=1449
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

xgene_enet_phy_register() frees the PHY device when
phy_device_register() fails but still returns the pointer. The ACPI
path stores it in adev->driver_data, and xgene_enet_phy_connect()
later passes the freed phy_device to phy_connect_direct(), a
use-after-free. xgene_mdiobus_register() takes the non-NULL return as
success.

Return NULL after freeing the device. xgene_mdiobus_register() and
xgene_enet_phy_connect(), which reads the pointer back from
adev->driver_data, both treat NULL as a failure.

Fixes: 43b3cf6634a4 ("drivers: net: phy: xgene: Add MDIO driver")
Reviewed-by: Andrew Lunn <andrew@lunn.ch>
Signed-off-by: Weidong Wang <weidongw@illinois.edu>
---
 drivers/net/mdio/mdio-xgene.c | 4 +++-
 1 file changed, 3 insertions(+), 1 deletion(-)

diff --git a/drivers/net/mdio/mdio-xgene.c b/drivers/net/mdio/mdio-xgene.c
index 78475749a625..070c5ef36cb5 100644
--- a/drivers/net/mdio/mdio-xgene.c
+++ b/drivers/net/mdio/mdio-xgene.c
@@ -268,8 +268,10 @@ struct phy_device *xgene_enet_phy_register(struct mii_bus *bus, int phy_addr)
 	if (!phy_dev || IS_ERR(phy_dev))
 		return NULL;
 
-	if (phy_device_register(phy_dev))
+	if (phy_device_register(phy_dev)) {
 		phy_device_free(phy_dev);
+		return NULL;
+	}
 
 	return phy_dev;
 }

-- 
2.56.1

