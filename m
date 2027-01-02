From: Gleb Pesin <dormancygrace@gmail.com>
Date: Sat, 02 Jan 2027 16:57:21 +0000
Subject: [PATCH net 1/2] net: ethernet: mtk_eth_soc: do not unmap page pool
 buffers in mtk_rx_clean()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270102-mtk-dma-unmap-fixes-v1-1-8db25353f417@gmail.com>
References: <20270102-mtk-dma-unmap-fixes-v1-0-8db25353f417@gmail.com>
In-Reply-To: <20270102-mtk-dma-unmap-fixes-v1-0-8db25353f417@gmail.com>
To: Felix Fietkau <nbd@nbd.name>, Lorenzo Bianconi <lorenzo@kernel.org>, 
 Andrew Lunn <andrew+netdev@lunn.ch>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>
Cc: Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 John Crispin <john@phrozen.org>, Michael Lee <igvtee@gmail.com>, 
 netdev@vger.kernel.org, linux-kernel@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, linux-mediatek@lists.infradead.org, 
 Gleb Pesin <dormancygrace@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798909042; l=2290;
 i=dormancygrace@gmail.com; s=netdev; h=from:subject:message-id;
 bh=3wy9Gy9q3VXHvK2dOHb2bSQXqOprYEji2JC3UYw3jZQ=;
 b=SrGD0zQcJhMrCHwQj60FMAPeIu+NbOUG4O2e++04Ie6Dgg33cb1GZNzN7dhtYazWLrY+tM812
 MsL4ZcRuy8qB4UoVp0ZKIYKyjqSGjndSKHH/cJUbT/TyQHvpp1nFtg9
X-Developer-Key: i=dormancygrace@gmail.com; a=ed25519;
 pk=A9dcnfxBrYDlj5dPQTucdRt6lwNSvfpq1s18faLUrSk=
X-Endpoint-Received: by B4 Relay for dormancygrace@gmail.com/netdev with auth_id=1799
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

On NETSYS v2 and later the RX buffers come from a page pool created
with PP_FLAG_DMA_MAP. The pool maps each page and unmaps it when the
page is released.

mtk_rx_clean() also calls dma_unmap_single() on every buffer left in
the ring when the last MAC is closed or the hardware is reset. The
address is offset by MTK_PP_HEADROOM from the one the pool mapped and
the size differs, so this is not a valid unmap. Where the page is
bounced through swiotlb, it can release a slot that the pool still
owns.

Unmap only the buffers that the driver mapped itself.

On a Zbtlink ZBT-Z8102AX (MT7981B) running the net tree with
CONFIG_DMA_API_DEBUG, each close of both MACs under traffic added 4096
errors, one for every buffer of the two RX rings:

  DMA-API: mtk_soc_eth 15100000.ethernet: device driver tries to free
  DMA memory it has not allocated [device address=0x000000004c64a100]
  [size=2048 bytes]

With this series applied there were none in two runs of 20 closes. No
swiotlb or IOMMU setup was tested.

The Sashiko AI review reported this as an existing problem. Claude
assisted with the fix, the board tests and the commit message.

Fixes: 23233e577ef9 ("net: ethernet: mtk_eth_soc: rely on page_pool for single page buffers")
Signed-off-by: Gleb Pesin <dormancygrace@gmail.com>
---
 drivers/net/ethernet/mediatek/mtk_eth_soc.c | 8 ++++++--
 1 file changed, 6 insertions(+), 2 deletions(-)

diff --git a/drivers/net/ethernet/mediatek/mtk_eth_soc.c b/drivers/net/ethernet/mediatek/mtk_eth_soc.c
index 2acadebb036e..5be8b89d7b49 100644
--- a/drivers/net/ethernet/mediatek/mtk_eth_soc.c
+++ b/drivers/net/ethernet/mediatek/mtk_eth_soc.c
@@ -2964,8 +2964,12 @@ static void mtk_rx_clean(struct mtk_eth *eth, struct mtk_rx_ring *ring, bool in_
 			if (MTK_HAS_CAPS(eth->soc->caps, MTK_36BIT_DMA))
 				addr64 = RX_DMA_GET_ADDR64(rxd->rxd2);
 
-			dma_unmap_single(eth->dma_dev, ((u64)rxd->rxd1 | addr64),
-					 ring->buf_size, DMA_FROM_DEVICE);
+			/* The page pool owns the mapping of its pages. */
+			if (!ring->page_pool)
+				dma_unmap_single(eth->dma_dev,
+						 ((u64)rxd->rxd1 | addr64),
+						 ring->buf_size,
+						 DMA_FROM_DEVICE);
 			mtk_rx_put_buff(ring, ring->data[i], false);
 		}
 		kfree(ring->data);

-- 
2.53.0

