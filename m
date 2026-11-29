From: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
Date: Sun, 29 Nov 2026 11:31:04 +0400
Subject: [PATCH] can: mcp251xfd: remove the gpiochip before freeing the
 candev
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261129-s2p-d92-v1-1-3344fe3dca9c@mbzuai.ac.ae>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMyw5AMBCF4VeRWWuiE3V7FbEoBmOBdBBJ490Vy
 y/5z/Eg5JgEqsiDo5OF1yVAxxF0k11GUtwHAyaYaY2lEtxUX6JCbU1qTWGGPINQb44Gvr6nuvk
 tRztTt79zuO8HOLBYnGsAAAA=
X-Change-ID: 20261129-s2p-d92-21a54a585f76
To: Marc Kleine-Budde <mkl@pengutronix.de>, 
 Manivannan Sadhasivam <mani@kernel.org>, 
 Thomas Kopp <thomas.kopp@microchip.com>, 
 Vincent Mailhol <mailhol@kernel.org>, 
 Viken Dadhaniya <viken.dadhaniya@oss.qualcomm.com>, 
 Bartosz Golaszewski <brgl@kernel.org>, 
 Gregor Herburger <gregor.herburger@ew.tq-group.com>
Cc: linux-can@vger.kernel.org, 
 Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1795937465; l=2591;
 i=arina.kharlamova@mbzuai.ac.ae; s=20261123; h=from:subject:message-id;
 bh=0aACfgX58NKdEwl9lWSohTFJiQ9rodaHQLN2xKqKhss=;
 b=mMWYuSEhXje3kID4x96JF/9oeclB/z3EkukRR8Cpk30rnd60aJHmemGrPBZUecIb1kfydSYSv
 fqXPVOgq+EIChRh242g3l6keHRhDA80N2llAPv2eR7rBF1tM0TkazGl
X-Developer-Key: i=arina.kharlamova@mbzuai.ac.ae; a=ed25519;
 pk=DzQWwMpUtJvSDuzprqvRdbrC72n4Sq8dW6cq3NRt2Mk=
X-Endpoint-Received: by B4 Relay for arina.kharlamova@mbzuai.ac.ae/20261123 with auth_id=1625
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The gpio_chip is embedded in struct mcp251xfd_priv, which is the
private area of the CAN net_device, but it is registered with
devm_gpiochip_add_data(). mcp251xfd_remove() and the error path of
mcp251xfd_probe() free the net_device with free_candev(), and only
after that the devres release calls gpiochip_remove() on the freed
gpio_chip.

Register the gpiochip with gpiochip_add_data(), remove it in
mcp251xfd_unregister() before the interface goes away, and add the
missing removal to the error path of mcp251xfd_register().

Fixes: c6106336ec2b ("can: mcp251xfd: add gpio functionality")
Signed-off-by: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
---
Found by checks derived from the spec2patch kernel API specifications,
with the help of an AI coding assistant (Claude); I reviewed the
analysis and the fix.
---
 drivers/net/can/spi/mcp251xfd/mcp251xfd-core.c | 13 +++++++++++--
 1 file changed, 11 insertions(+), 2 deletions(-)

diff --git a/drivers/net/can/spi/mcp251xfd/mcp251xfd-core.c b/drivers/net/can/spi/mcp251xfd/mcp251xfd-core.c
index f441f2265299..9f9e58fcc6d7 100644
--- a/drivers/net/can/spi/mcp251xfd/mcp251xfd-core.c
+++ b/drivers/net/can/spi/mcp251xfd/mcp251xfd-core.c
@@ -1983,7 +1983,13 @@ static int mcp251fdx_gpio_setup(struct mcp251xfd_priv *priv)
 	gc->ngpio = ARRAY_SIZE(mcp251xfd_gpio_names);
 	gc->names = mcp251xfd_gpio_names;
 
-	return devm_gpiochip_add_data(&priv->spi->dev, gc, priv);
+	return gpiochip_add_data(gc, priv);
+}
+
+static void mcp251fdx_gpio_remove(struct mcp251xfd_priv *priv)
+{
+	if (priv->gc.parent)
+		gpiochip_remove(&priv->gc);
 }
 
 static int
@@ -2127,7 +2133,7 @@ static int mcp251xfd_register(struct mcp251xfd_priv *priv)
 
 	err = register_candev(ndev);
 	if (err)
-		goto out_runtime_disable;
+		goto out_gpio_remove;
 
 	err = mcp251xfd_register_done(priv);
 	if (err)
@@ -2147,6 +2153,8 @@ static int mcp251xfd_register(struct mcp251xfd_priv *priv)
 
 out_unregister_candev:
 	unregister_candev(ndev);
+out_gpio_remove:
+	mcp251fdx_gpio_remove(priv);
 out_runtime_disable:
 	pm_runtime_disable(ndev->dev.parent);
 out_runtime_put_noidle:
@@ -2163,6 +2171,7 @@ static inline void mcp251xfd_unregister(struct mcp251xfd_priv *priv)
 {
 	struct net_device *ndev	= priv->ndev;
 
+	mcp251fdx_gpio_remove(priv);
 	unregister_candev(ndev);
 
 	if (pm_runtime_enabled(ndev->dev.parent)) {

---
base-commit: 25faec9ce61c01fb45abf812a222c5b43c3cd5c5
change-id: 20261129-s2p-d92-21a54a585f76

Best regards,
--  
Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>

