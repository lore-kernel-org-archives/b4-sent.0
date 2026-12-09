From: Gleb Pesin <dormancygrace@gmail.com>
Date: Wed, 09 Dec 2026 15:31:30 +0000
Subject: [PATCH net v2 1/3] net: ethernet: mtk_eth_soc: fix PDMA TX buffer
 ownership
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261209-mt7620-pdma-net-20261208-v2-1-be0ed4f7627d@gmail.com>
References: <20261209-mt7620-pdma-net-20261208-v2-0-be0ed4f7627d@gmail.com>
In-Reply-To: <20261209-mt7620-pdma-net-20261208-v2-0-be0ed4f7627d@gmail.com>
To: netdev@vger.kernel.org
Cc: Felix Fietkau <nbd@nbd.name>, Lorenzo Bianconi <lorenzo@kernel.org>, 
 Andrew Lunn <andrew+netdev@lunn.ch>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 Stefan Roese <sr@denx.de>, linux-kernel@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, linux-mediatek@lists.infradead.org, 
 Ho Jie Feng <hjf3108@gmail.com>, Gleb Pesin <dormancygrace@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796830291; l=4604;
 i=dormancygrace@gmail.com; s=netdev; h=from:subject:message-id;
 bh=igv2oTBXnmNZvhiPo6tgKUvJ1Gsungp33V31TVuUVx8=;
 b=hKID3mXkLQz+gX0eGQRmPs/qETe7AKPGbKDP6XLfOtJoq7uXvCVgGSjLmsOotMkjDutMsqikj
 sFCocJw1NvIBW/DkDjAikV19aMga0iFKtTUVOPSGpUrJRLlsagK5vB/
X-Developer-Key: i=dormancygrace@gmail.com; a=ed25519;
 pk=A9dcnfxBrYDlj5dPQTucdRt6lwNSvfpq1s18faLUrSk=
X-Endpoint-Received: by B4 Relay for dormancygrace@gmail.com/netdev with auth_id=1799
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

PDMA packs two DMA buffers into each descriptor and completes
descriptors one at a time. mtk_tx_map() stores the skb in the tx_buf of
the first descriptor, so mtk_poll_tx_pdma() frees a multi-descriptor skb
as soon as its first descriptor completes, while later descriptors still
point at its fragments.

Keep the skb on the last descriptor of the frame instead. QDMA keeps
its current placement.

The same function has three related problems on the PDMA path:

- The descriptor slot is chosen from the fragment index, so a fragment
  that is split because it exceeds the maximum buffer length reuses a
  slot that is already populated. Alternate on the number of mapped
  segments instead.

- The error unwind stops at the descriptor that was about to be used.
  When that descriptor is the ring tail it has not been mapped, and
  when the failing segment shares the previous descriptor, that
  descriptor is skipped. Track the last descriptor that was actually
  mapped and unwind through it.

- The linear head is mapped with dma_map_single() but unmapped with
  dma_unmap_page(). Use the matching call; fragments keep the page API.

These were found by code inspection while preparing MT7620 support,
which uses the same PDMA path with scatter-gather. They have not been
reproduced on MT7628/MT7688 hardware.

Fixes: 296c9120752b ("net: ethernet: mediatek: Add MT7628/88 SoC support")
Reviewed-by: Ho Jie Feng <hjf3108@gmail.com>
Signed-off-by: Gleb Pesin <dormancygrace@gmail.com>
---
 drivers/net/ethernet/mediatek/mtk_eth_soc.c | 32 +++++++++++++++++++++--------
 1 file changed, 24 insertions(+), 8 deletions(-)

diff --git a/drivers/net/ethernet/mediatek/mtk_eth_soc.c b/drivers/net/ethernet/mediatek/mtk_eth_soc.c
index 6c8b039fad41..b857bc437a06 100644
--- a/drivers/net/ethernet/mediatek/mtk_eth_soc.c
+++ b/drivers/net/ethernet/mediatek/mtk_eth_soc.c
@@ -1421,11 +1421,17 @@ static void mtk_tx_unmap(struct mtk_eth *eth, struct mtk_tx_buf *tx_buf,
 				       DMA_TO_DEVICE);
 		}
 	} else {
-		if (dma_unmap_len(tx_buf, dma_len0)) {
-			dma_unmap_page(eth->dma_dev,
-				       dma_unmap_addr(tx_buf, dma_addr0),
-				       dma_unmap_len(tx_buf, dma_len0),
-				       DMA_TO_DEVICE);
+		unsigned int len = dma_unmap_len(tx_buf, dma_len0);
+
+		if (len) {
+			dma_addr_t addr = dma_unmap_addr(tx_buf, dma_addr0);
+
+			if (tx_buf->flags & MTK_TX_FLAGS_SINGLE0)
+				dma_unmap_single(eth->dma_dev, addr, len,
+						 DMA_TO_DEVICE);
+			else
+				dma_unmap_page(eth->dma_dev, addr, len,
+					       DMA_TO_DEVICE);
 		}
 
 		if (dma_unmap_len(tx_buf, dma_len1)) {
@@ -1597,7 +1603,7 @@ static int mtk_tx_map(struct sk_buff *skb, struct net_device *dev,
 	struct mtk_mac *mac = netdev_priv(dev);
 	struct mtk_eth *eth = mac->hw;
 	const struct mtk_soc_data *soc = eth->soc;
-	struct mtk_tx_dma *itxd, *txd;
+	struct mtk_tx_dma *itxd, *txd, *last_mapped;
 	struct mtk_tx_dma *itxd_pdma, *txd_pdma;
 	struct mtk_tx_buf *itx_buf, *tx_buf;
 	int i, n_desc = 1;
@@ -1626,6 +1632,7 @@ static int mtk_tx_map(struct sk_buff *skb, struct net_device *dev,
 		     k++);
 
 	/* TX SG offload */
+	last_mapped = itxd;
 	txd = itxd;
 	txd_pdma = qdma_to_pdma(ring, txd);
 
@@ -1638,7 +1645,7 @@ static int mtk_tx_map(struct sk_buff *skb, struct net_device *dev,
 			bool new_desc = true;
 
 			if (MTK_HAS_CAPS(soc->caps, MTK_QDMA) ||
-			    (i & 0x1)) {
+			    !(k & 0x1)) {
 				txd = mtk_qdma_phys_to_virt(ring, txd->txd2);
 				txd_pdma = qdma_to_pdma(ring, txd);
 				if (txd == ring->last_free)
@@ -1673,12 +1680,19 @@ static int mtk_tx_map(struct sk_buff *skb, struct net_device *dev,
 
 			setup_tx_buf(eth, tx_buf, txd_pdma, txd_info.addr,
 				     txd_info.size, k++);
+			last_mapped = txd;
 
 			frag_size -= txd_info.size;
 			offset += txd_info.size;
 		}
 	}
 
+	/* PDMA completes descriptors individually. Keep the skb until all
+	 * of its mapped fragments have been consumed.
+	 */
+	if (!MTK_HAS_CAPS(soc->caps, MTK_QDMA))
+		itx_buf = mtk_desc_to_tx_buf(ring, txd, soc->tx.desc_size);
+
 	/* store skb to cleanup */
 	itx_buf->type = MTK_TYPE_SKB;
 	itx_buf->data = skb;
@@ -1725,9 +1739,11 @@ static int mtk_tx_map(struct sk_buff *skb, struct net_device *dev,
 		if (!MTK_HAS_CAPS(soc->caps, MTK_QDMA))
 			itxd_pdma->txd2 = TX_DMA_DESP2_DEF;
 
+		if (itxd == last_mapped)
+			break;
 		itxd = mtk_qdma_phys_to_virt(ring, itxd->txd2);
 		itxd_pdma = qdma_to_pdma(ring, itxd);
-	} while (itxd != txd);
+	} while (true);
 
 	return -ENOMEM;
 }

-- 
2.53.0

