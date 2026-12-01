From: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
Date: Tue, 01 Dec 2026 23:13:39 +0400
Subject: [PATCH net 3/5] net: sxgbe: free the TX ring arrays in
 free_tx_ring()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261201-s2p-lpr-net-v1-3-6d9279b0f3f1@mbzuai.ac.ae>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796152419; l=2157;
 i=arina.kharlamova@mbzuai.ac.ae; s=20261123; h=from:subject:message-id;
 bh=ztph/vMRVXsRZnQoWRrHAJKsXp+MpsH2xmvpbOlVqPg=;
 b=4ArQXRWGsPaJs+U+f+aW0oXBxGI/GPli0CmvlqgtjNW0ieHNzXkk2JMSf+PHB+3vycSuK7KCp
 ggyqi8UWzJYDEX6om6KmQWDrQXN/POw4xSkK2w6zFqOaQm/o8YVd28o
X-Developer-Key: i=arina.kharlamova@mbzuai.ac.ae; a=ed25519;
 pk=DzQWwMpUtJvSDuzprqvRdbrC72n4Sq8dW6cq3NRt2Mk=
X-Endpoint-Received: by B4 Relay for arina.kharlamova@mbzuai.ac.ae/20261123 with auth_id=1625
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

init_tx_ring() runs on every sxgbe_open() and allocates the tx_skbuff
and tx_skbuff_dma arrays of each TX queue with devm. free_tx_ring()
frees only the descriptor ring, so the arrays of every open stay
allocated until the driver is unbound.

Allocate the arrays with kzalloc_objs() and free them in
free_tx_ring() and on the error path of init_tx_ring(), as the RX
side already does.

Fixes: 1edb9ca69e8a ("net: sxgbe: add basic framework for Samsung 10Gb ethernet driver")
Signed-off-by: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
---
 drivers/net/ethernet/samsung/sxgbe/sxgbe_main.c | 10 +++++++---
 1 file changed, 7 insertions(+), 3 deletions(-)

diff --git a/drivers/net/ethernet/samsung/sxgbe/sxgbe_main.c b/drivers/net/ethernet/samsung/sxgbe/sxgbe_main.c
index 4a7d149149ad..da8215307502 100644
--- a/drivers/net/ethernet/samsung/sxgbe/sxgbe_main.c
+++ b/drivers/net/ethernet/samsung/sxgbe/sxgbe_main.c
@@ -408,14 +408,14 @@ static int init_tx_ring(struct device *dev, u8 queue_no,
 		return -ENOMEM;
 
 	/* allocate memory for TX skbuff array */
-	tx_ring->tx_skbuff_dma = devm_kzalloc_objs(dev, dma_addr_t, tx_rsize);
+	tx_ring->tx_skbuff_dma = kzalloc_objs(dma_addr_t, tx_rsize);
 	if (!tx_ring->tx_skbuff_dma)
 		goto dmamem_err;
 
-	tx_ring->tx_skbuff = devm_kzalloc_objs(dev, struct sk_buff *, tx_rsize);
+	tx_ring->tx_skbuff = kzalloc_objs(struct sk_buff *, tx_rsize);
 
 	if (!tx_ring->tx_skbuff)
-		goto dmamem_err;
+		goto skbuff_dma_err;
 
 	/* assign queue number */
 	tx_ring->queue_no = queue_no;
@@ -426,6 +426,8 @@ static int init_tx_ring(struct device *dev, u8 queue_no,
 
 	return 0;
 
+skbuff_dma_err:
+	kfree(tx_ring->tx_skbuff_dma);
 dmamem_err:
 	dma_free_coherent(dev, tx_rsize * sizeof(struct sxgbe_tx_norm_desc),
 			  tx_ring->dma_tx, tx_ring->dma_tx_phy);
@@ -545,6 +547,8 @@ static void free_tx_ring(struct device *dev, struct sxgbe_tx_queue *tx_ring,
 {
 	dma_free_coherent(dev, tx_rsize * sizeof(struct sxgbe_tx_norm_desc),
 			  tx_ring->dma_tx, tx_ring->dma_tx_phy);
+	kfree(tx_ring->tx_skbuff_dma);
+	kfree(tx_ring->tx_skbuff);
 }
 
 /**

-- 
Git-157)

