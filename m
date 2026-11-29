From: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
Date: Sun, 29 Nov 2026 11:30:58 +0400
Subject: [PATCH] can: mcp251x: remove the gpiochip before freeing the
 candev
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261129-s2p-d91-v1-1-ba66d8313d99@mbzuai.ac.ae>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/6tWKk4tykwtVrJSqFYqSi3LLM7MzwNyDHUUlJIzE
 vPSU3UzU4B8JSMDIzNDQyNL3WKjAt0US0NdC0sz81Rjk0RjU3NLJaDqgqLUtMwKsEnRsRB+cWl
 SVmpyCUi7Um0tAN1qpA9rAAAA
X-Change-ID: 20261129-s2p-d91-8967e34a3579
To: Marc Kleine-Budde <mkl@pengutronix.de>, 
 Vincent Mailhol <mailhol@kernel.org>, 
 =?utf-8?q?Timo_Schl=C3=BC=C3=9Fler?= <schluessler@krause.de>
Cc: linux-can@vger.kernel.org, 
 Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1795937459; l=2367;
 i=arina.kharlamova@mbzuai.ac.ae; s=20261123; h=from:subject:message-id;
 bh=upBVEFWhizpYs3fUH4gRgiToK9GL5KhCFBFcasVvxtM=;
 b=YE2IfMK6Qd1xHNemHWg+GqTL3z0I0PZ4WZZYvazO9RnAGs20/KGtLF7vBNaS/fpgNCKFvAqC+
 fBiyIpSXKS3ARib4uAcYeOT9jDkLypEKWCT1wwSZsUO3FzUs04y1pjG
X-Developer-Key: i=arina.kharlamova@mbzuai.ac.ae; a=ed25519;
 pk=DzQWwMpUtJvSDuzprqvRdbrC72n4Sq8dW6cq3NRt2Mk=
X-Endpoint-Received: by B4 Relay for arina.kharlamova@mbzuai.ac.ae/20261123 with auth_id=1625
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The gpio_chip is embedded in struct mcp251x_priv, which is the private
area of the CAN net_device, but it is registered with
devm_gpiochip_add_data(). On driver removal mcp251x_can_remove() frees
the net_device with free_candev(), and only after that the devres
release calls gpiochip_remove() on the freed gpio_chip. Until then the
GPIO lines are still usable and their callbacks run on freed memory.

Register the gpiochip with gpiochip_add_data() and remove it first in
mcp251x_can_remove(). The probe does not need an extra error path,
because the gpiochip is set up as the last step.

Fixes: 2d52dabbef60 ("can: mcp251x: add GPIO support")
Signed-off-by: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
---
Found by checks derived from the spec2patch kernel API specifications,
with the help of an AI coding assistant (Claude); I reviewed the
analysis and the fix.
---
 drivers/net/can/spi/mcp251x.c | 14 +++++++++++++-
 1 file changed, 13 insertions(+), 1 deletion(-)

diff --git a/drivers/net/can/spi/mcp251x.c b/drivers/net/can/spi/mcp251x.c
index 0d0190ae094a..3d7950bd6b35 100644
--- a/drivers/net/can/spi/mcp251x.c
+++ b/drivers/net/can/spi/mcp251x.c
@@ -614,7 +614,13 @@ static int mcp251x_gpio_setup(struct mcp251x_priv *priv)
 	gpio->names = mcp251x_gpio_names;
 	gpio->can_sleep = true;
 
-	return devm_gpiochip_add_data(&priv->spi->dev, gpio, priv);
+	return gpiochip_add_data(gpio, priv);
+}
+
+static void mcp251x_gpio_remove(struct mcp251x_priv *priv)
+{
+	if (priv->gpio.parent)
+		gpiochip_remove(&priv->gpio);
 }
 #else
 static inline void mcp251x_gpio_restore(struct spi_device *spi)
@@ -625,6 +631,10 @@ static inline int mcp251x_gpio_setup(struct mcp251x_priv *priv)
 {
 	return 0;
 }
+
+static inline void mcp251x_gpio_remove(struct mcp251x_priv *priv)
+{
+}
 #endif
 
 static void mcp251x_hw_tx_frame(struct spi_device *spi, u8 *buf,
@@ -1478,6 +1488,8 @@ static void mcp251x_can_remove(struct spi_device *spi)
 	struct mcp251x_priv *priv = spi_get_drvdata(spi);
 	struct net_device *net = priv->net;
 
+	mcp251x_gpio_remove(priv);
+
 	unregister_candev(net);
 
 	mcp251x_power_enable(priv->power, 0);

---
base-commit: 25faec9ce61c01fb45abf812a222c5b43c3cd5c5
change-id: 20261129-s2p-d91-8967e34a3579

Best regards,
--  
Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>

