From: Gleb Pesin <dormancygrace@gmail.com>
Date: Sat, 02 Jan 2027 16:57:22 +0000
Subject: [PATCH net 2/2] net: ethernet: mtk_eth_soc: unmap the QDMA scratch
 buffers
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270102-mtk-dma-unmap-fixes-v1-2-8db25353f417@gmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798909042; l=3406;
 i=dormancygrace@gmail.com; s=netdev; h=from:subject:message-id;
 bh=PyjJf5tKQH+oPUbfWg+Bt5//7wGxAkk3XQvG/Z+t2HM=;
 b=2p4YOovnjhP60qo+2P2rAz/5GtQ831huTGSEWaC34PBW2zJqjtQk3f5cNSYTm2Ubznm6QU/Z7
 lYUo3x3zvXaCvnTS18Z204pvH5esxdSVYn90uubgjgGsUF4xO2jtZGC
X-Developer-Key: i=dormancygrace@gmail.com; a=ed25519;
 pk=A9dcnfxBrYDlj5dPQTucdRt6lwNSvfpq1s18faLUrSk=
X-Endpoint-Received: by B4 Relay for dormancygrace@gmail.com/netdev with auth_id=1799
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

mtk_init_fq_dma() maps the scratch buffers with dma_map_single().
mtk_dma_free() only frees them, so each open of the first MAC and each
reset leaves their mappings behind.

Keep the DMA addresses and unmap the buffers before freeing them. If
the mapping fails, free that buffer right away, so that
mtk_dma_free() only sees mapped ones.

On a Zbtlink ZBT-Z8102AX (MT7981B) running the net tree with
CONFIG_DMA_API_DEBUG, each close of both MACs left one more 4 MiB
mapping behind, 21 after 21 closes, and reopening them triggered

  DMA-API: exceeded 7 overlapping mappings of cacheline 0x00000000011a0000

With this series applied no scratch mapping was left after any of the
closes in two runs of 20, and the message did not appear.

Claude assisted with finding the cause, the fix, the board tests and
the commit message.

Fixes: 656e705243fd ("net-next: mediatek: add support for MT7623 ethernet")
Signed-off-by: Gleb Pesin <dormancygrace@gmail.com>
---
 drivers/net/ethernet/mediatek/mtk_eth_soc.c | 15 ++++++++++++++-
 drivers/net/ethernet/mediatek/mtk_eth_soc.h |  2 ++
 2 files changed, 16 insertions(+), 1 deletion(-)

diff --git a/drivers/net/ethernet/mediatek/mtk_eth_soc.c b/drivers/net/ethernet/mediatek/mtk_eth_soc.c
index 5be8b89d7b49..ab63e2a6f5e2 100644
--- a/drivers/net/ethernet/mediatek/mtk_eth_soc.c
+++ b/drivers/net/ethernet/mediatek/mtk_eth_soc.c
@@ -1347,8 +1347,12 @@ static int mtk_init_fq_dma(struct mtk_eth *eth)
 					  eth->scratch_head[j], len * MTK_QDMA_PAGE_SIZE,
 					  DMA_FROM_DEVICE);
 
-		if (unlikely(dma_mapping_error(eth->dma_dev, dma_addr)))
+		if (unlikely(dma_mapping_error(eth->dma_dev, dma_addr))) {
+			kfree(eth->scratch_head[j]);
+			eth->scratch_head[j] = NULL;
 			return -ENOMEM;
+		}
+		eth->phy_scratch_head[j] = dma_addr;
 
 		for (i = 0; i < len; i++) {
 			struct mtk_tx_dma_v2 *txd;
@@ -3365,6 +3369,15 @@ static void mtk_dma_free(struct mtk_eth *eth)
 	}
 
 	for (i = 0; i < DIV_ROUND_UP(soc->tx.fq_dma_size, MTK_FQ_DMA_LENGTH); i++) {
+		int len;
+
+		if (!eth->scratch_head[i])
+			continue;
+
+		len = min_t(int, soc->tx.fq_dma_size - i * MTK_FQ_DMA_LENGTH,
+			    MTK_FQ_DMA_LENGTH);
+		dma_unmap_single(eth->dma_dev, eth->phy_scratch_head[i],
+				 len * MTK_QDMA_PAGE_SIZE, DMA_FROM_DEVICE);
 		kfree(eth->scratch_head[i]);
 		eth->scratch_head[i] = NULL;
 	}
diff --git a/drivers/net/ethernet/mediatek/mtk_eth_soc.h b/drivers/net/ethernet/mediatek/mtk_eth_soc.h
index 88a9b3b23bea..44e72fc29b7c 100644
--- a/drivers/net/ethernet/mediatek/mtk_eth_soc.h
+++ b/drivers/net/ethernet/mediatek/mtk_eth_soc.h
@@ -1284,6 +1284,7 @@ struct mtk_soc_data {
  * @scratch_ring:	Newer SoCs need memory for a second HW managed TX ring
  * @phy_scratch_ring:	physical address of scratch_ring
  * @scratch_head:	The scratch memory that scratch_ring points to.
+ * @phy_scratch_head:	DMA addresses of the scratch_head buffers
  * @clks:		clock array for all clocks required
  * @mii_bus:		If there is a bus we need to create an instance for it
  * @pending_work:	The workqueue used to reset the dma ring
@@ -1319,6 +1320,7 @@ struct mtk_eth {
 	void				*scratch_ring;
 	dma_addr_t			phy_scratch_ring;
 	void				*scratch_head[MTK_FQ_DMA_HEAD];
+	dma_addr_t			phy_scratch_head[MTK_FQ_DMA_HEAD];
 	struct clk			*clks[MTK_CLK_MAX];
 
 	struct mii_bus			*mii_bus;

-- 
2.53.0

