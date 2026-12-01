From: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
Date: Tue, 01 Dec 2026 23:13:38 +0400
Subject: [PATCH net 2/5] net: sxgbe: free the interrupts in sxgbe_release()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261201-s2p-lpr-net-v1-2-6d9279b0f3f1@mbzuai.ac.ae>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796152419; l=4573;
 i=arina.kharlamova@mbzuai.ac.ae; s=20261123; h=from:subject:message-id;
 bh=JBZx0vWuA9aMk5sG1Dk4huK4GapTErIkgEGIXZOojUk=;
 b=JmwbDpDijZpRvKLduOEi3tgLxEfzOKbQpOiOvHVGwvu9sQS8zPGKrnLU83hNEnPfTJnzP55CA
 1uayfhWpIS1AIS2kRqvkM/bL/v3uIpuAoEJFwFTT+ddFdzhh8sYoc38
X-Developer-Key: i=arina.kharlamova@mbzuai.ac.ae; a=ed25519;
 pk=DzQWwMpUtJvSDuzprqvRdbrC72n4Sq8dW6cq3NRt2Mk=
X-Endpoint-Received: by B4 Relay for arina.kharlamova@mbzuai.ac.ae/20261123 with auth_id=1625
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

sxgbe_open() requests its interrupts with devm_request_irq(), and
neither sxgbe_release() nor the error path of sxgbe_open() frees them.
The handlers stay installed after the interface is stopped, and the
next sxgbe_open() fails with -EBUSY on the first TX queue interrupt,
which is not shared. The interface cannot be brought up again until
the driver is rebound.

Use request_irq() and free the interrupts in sxgbe_release() and on
the error path of sxgbe_open().

Fixes: 1edb9ca69e8a ("net: sxgbe: add basic framework for Samsung 10Gb ethernet driver")
Signed-off-by: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
---
 drivers/net/ethernet/samsung/sxgbe/sxgbe_main.c | 50 +++++++++++++++++--------
 1 file changed, 34 insertions(+), 16 deletions(-)

diff --git a/drivers/net/ethernet/samsung/sxgbe/sxgbe_main.c b/drivers/net/ethernet/samsung/sxgbe/sxgbe_main.c
index f2fecc3bcea1..4a7d149149ad 100644
--- a/drivers/net/ethernet/samsung/sxgbe/sxgbe_main.c
+++ b/drivers/net/ethernet/samsung/sxgbe/sxgbe_main.c
@@ -1100,8 +1100,8 @@ static int sxgbe_open(struct net_device *dev)
 	}
 
 	/* Request the IRQ lines */
-	ret = devm_request_irq(priv->device, priv->irq, sxgbe_common_interrupt,
-			       IRQF_SHARED, dev->name, dev);
+	ret = request_irq(priv->irq, sxgbe_common_interrupt,
+			  IRQF_SHARED, dev->name, dev);
 	if (unlikely(ret < 0)) {
 		netdev_err(dev, "%s: ERROR: allocating the IRQ %d (error: %d)\n",
 			   __func__, priv->irq, ret);
@@ -1112,39 +1112,36 @@ static int sxgbe_open(struct net_device *dev)
 	 * register a dedicated handler
 	 */
 	if (priv->lpi_irq != dev->irq) {
-		ret = devm_request_irq(priv->device, priv->lpi_irq,
-				       sxgbe_common_interrupt,
-				       IRQF_SHARED, dev->name, dev);
+		ret = request_irq(priv->lpi_irq, sxgbe_common_interrupt,
+				  IRQF_SHARED, dev->name, dev);
 		if (unlikely(ret < 0)) {
 			netdev_err(dev, "%s: ERROR: allocating the LPI IRQ %d (%d)\n",
 				   __func__, priv->lpi_irq, ret);
-			goto init_error;
+			goto lpi_irq_error;
 		}
 	}
 
 	/* Request TX DMA irq lines */
 	SXGBE_FOR_EACH_QUEUE(SXGBE_TX_QUEUES, queue_num) {
-		ret = devm_request_irq(priv->device,
-				       (priv->txq[queue_num])->irq_no,
-				       sxgbe_tx_interrupt, 0,
-				       dev->name, priv->txq[queue_num]);
+		ret = request_irq((priv->txq[queue_num])->irq_no,
+				  sxgbe_tx_interrupt, 0,
+				  dev->name, priv->txq[queue_num]);
 		if (unlikely(ret < 0)) {
 			netdev_err(dev, "%s: ERROR: allocating TX IRQ %d (error: %d)\n",
 				   __func__, priv->irq, ret);
-			goto init_error;
+			goto tx_irq_error;
 		}
 	}
 
 	/* Request RX DMA irq lines */
 	SXGBE_FOR_EACH_QUEUE(SXGBE_RX_QUEUES, queue_num) {
-		ret = devm_request_irq(priv->device,
-				       (priv->rxq[queue_num])->irq_no,
-				       sxgbe_rx_interrupt, 0,
-				       dev->name, priv->rxq[queue_num]);
+		ret = request_irq((priv->rxq[queue_num])->irq_no,
+				  sxgbe_rx_interrupt, 0,
+				  dev->name, priv->rxq[queue_num]);
 		if (unlikely(ret < 0)) {
 			netdev_err(dev, "%s: ERROR: allocating TX IRQ %d (error: %d)\n",
 				   __func__, priv->irq, ret);
-			goto init_error;
+			goto rx_irq_error;
 		}
 	}
 
@@ -1185,6 +1182,17 @@ static int sxgbe_open(struct net_device *dev)
 
 	return 0;
 
+rx_irq_error:
+	while (queue_num--)
+		free_irq(priv->rxq[queue_num]->irq_no, priv->rxq[queue_num]);
+	queue_num = SXGBE_TX_QUEUES;
+tx_irq_error:
+	while (queue_num--)
+		free_irq(priv->txq[queue_num]->irq_no, priv->txq[queue_num]);
+	if (priv->lpi_irq != dev->irq)
+		free_irq(priv->lpi_irq, dev);
+lpi_irq_error:
+	free_irq(priv->irq, dev);
 init_error:
 	free_dma_desc_resources(priv);
 init_phy_error:
@@ -1205,6 +1213,7 @@ phy_error:
 static int sxgbe_release(struct net_device *dev)
 {
 	struct sxgbe_priv_data *priv = netdev_priv(dev);
+	int queue_num;
 
 	if (priv->eee_enabled)
 		timer_delete_sync(&priv->eee_ctrl_timer);
@@ -1229,6 +1238,15 @@ static int sxgbe_release(struct net_device *dev)
 	/* disable MTL queue */
 	sxgbe_disable_mtl_engine(priv);
 
+	/* Free the IRQ lines */
+	SXGBE_FOR_EACH_QUEUE(SXGBE_RX_QUEUES, queue_num)
+		free_irq(priv->rxq[queue_num]->irq_no, priv->rxq[queue_num]);
+	SXGBE_FOR_EACH_QUEUE(SXGBE_TX_QUEUES, queue_num)
+		free_irq(priv->txq[queue_num]->irq_no, priv->txq[queue_num]);
+	if (priv->lpi_irq != dev->irq)
+		free_irq(priv->lpi_irq, dev);
+	free_irq(priv->irq, dev);
+
 	/* Release and free the Rx/Tx resources */
 	free_dma_desc_resources(priv);
 

-- 
Git-157)

