From: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
Date: Tue, 01 Dec 2026 23:13:37 +0400
Subject: [PATCH net 1/5] net: rtsn: fix irq name leak in rtsn_request_irq()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261201-s2p-lpr-net-v1-1-6d9279b0f3f1@mbzuai.ac.ae>
References: <20261201-s2p-lpr-net-v1-0-6d9279b0f3f1@mbzuai.ac.ae>
In-Reply-To: <20261201-s2p-lpr-net-v1-0-6d9279b0f3f1@mbzuai.ac.ae>
To: Andrew Lunn <andrew+netdev@lunn.ch>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>, 
 Michal Simek <michal.simek@amd.com>, Esben Haabendal <esben@geanix.com>, 
 David Heidelberg <david@ixit.cz>, Jialu Xu <xujialu@vimux.org>, 
 Linus Walleij <linusw@kernel.org>, 
 Bartosz Golaszewski <bartosz.golaszewski@oss.qualcomm.com>, 
 Byungho An <bh74.an@samsung.com>, 
 =?utf-8?q?Niklas_S=C3=B6derlund?= <niklas.soderlund@ragnatech.se>
Cc: =?utf-8?q?Niklas_S=C3=B6derlund?= <niklas.soderlund+renesas@ragnatech.se>, 
 Andrew Lunn <andrew@lunn.ch>, netdev@vger.kernel.org, 
 linux-renesas-soc@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 oe-linux-nfc@lists.linux.dev, 
 Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796152419; l=1924;
 i=arina.kharlamova@mbzuai.ac.ae; s=20261123; h=from:subject:message-id;
 bh=mjrdTwGn/Iae55JwHRw3xlYp0But9ej+P6ekKPtGbCs=;
 b=QhRS3lJIluzrxNx6j/vRlz0iFSZqhPXFceXfpkboiQ14DjlaPB4P4YiMSISWg7bDE2anPmedA
 H9du9gAV1dVAiSgGZ66zUprn28QftzTZVqaJmSG2v+y4FONkhtj1CFr
X-Developer-Key: i=arina.kharlamova@mbzuai.ac.ae; a=ed25519;
 pk=DzQWwMpUtJvSDuzprqvRdbrC72n4Sq8dW6cq3NRt2Mk=
X-Endpoint-Received: by B4 Relay for arina.kharlamova@mbzuai.ac.ae/20261123 with auth_id=1625
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

rtsn_request_irq() runs on every ndo_open and allocates the irq name
with devm_kasprintf() on the platform device. rtsn_free_irqs() only
calls free_irq(), so every open leaves two names allocated until the
driver is unbound.

Allocate the name with kasprintf() and free the pointer that
free_irq() returns. Also free it when request_irq() fails.

Fixes: b0d3969d2b4d ("net: ethernet: rtsn: Add support for Renesas Ethernet-TSN")
Signed-off-by: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
---
 drivers/net/ethernet/renesas/rtsn.c | 13 +++++++------
 1 file changed, 7 insertions(+), 6 deletions(-)

diff --git a/drivers/net/ethernet/renesas/rtsn.c b/drivers/net/ethernet/renesas/rtsn.c
index f7beeb73eb16..4e4d356f6466 100644
--- a/drivers/net/ethernet/renesas/rtsn.c
+++ b/drivers/net/ethernet/renesas/rtsn.c
@@ -514,22 +514,23 @@ static int rtsn_request_irq(unsigned int irq, irq_handler_t handler,
 	char *name;
 	int ret;
 
-	name = devm_kasprintf(&priv->pdev->dev, GFP_KERNEL, "%s:%s",
-			      priv->ndev->name, ch);
+	name = kasprintf(GFP_KERNEL, "%s:%s", priv->ndev->name, ch);
 	if (!name)
 		return -ENOMEM;
 
 	ret = request_irq(irq, handler, flags, name, priv);
-	if (ret)
+	if (ret) {
 		netdev_err(priv->ndev, "Cannot request IRQ %s\n", name);
+		kfree(name);
+	}
 
 	return ret;
 }
 
 static void rtsn_free_irqs(struct rtsn_private *priv)
 {
-	free_irq(priv->tx_data_irq, priv);
-	free_irq(priv->rx_data_irq, priv);
+	kfree(free_irq(priv->tx_data_irq, priv));
+	kfree(free_irq(priv->rx_data_irq, priv));
 }
 
 static int rtsn_request_irqs(struct rtsn_private *priv)
@@ -550,7 +551,7 @@ static int rtsn_request_irqs(struct rtsn_private *priv)
 
 	ret = rtsn_request_irq(priv->rx_data_irq, rtsn_irq, 0, priv, "rx");
 	if (ret) {
-		free_irq(priv->tx_data_irq, priv);
+		kfree(free_irq(priv->tx_data_irq, priv));
 		return ret;
 	}
 

-- 
Git-157)

