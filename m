From: Gleb Pesin <dormancygrace@gmail.com>
Date: Tue, 08 Dec 2026 15:30:35 +0000
Subject: [PATCH net 2/2] net: ethernet: mtk_eth_soc: do not unmap completed
 PDMA TX buffers twice
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261208-mt7620-pdma-net-20261208-v1-2-870182e54926@gmail.com>
References: <20261208-mt7620-pdma-net-20261208-v1-0-870182e54926@gmail.com>
In-Reply-To: <20261208-mt7620-pdma-net-20261208-v1-0-870182e54926@gmail.com>
To: netdev@vger.kernel.org
Cc: Felix Fietkau <nbd@nbd.name>, Lorenzo Bianconi <lorenzo@kernel.org>, 
 Andrew Lunn <andrew+netdev@lunn.ch>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 Stefan Roese <sr@denx.de>, linux-kernel@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, linux-mediatek@lists.infradead.org, 
 Gleb Pesin <dormancygrace@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796743860; l=1728;
 i=dormancygrace@gmail.com; s=netdev; h=from:subject:message-id;
 bh=HCeqwIW2AUBAJKoCgQ45s9xRgAJWAvsQt1LYTNSQH1Q=;
 b=VDjUBHl4T+R/4ddJmNPlZ46ObxcthNrQDE+YRTWVEGeVq0qyFB7wf/CNh5llsfjhYeX2YmIRx
 V1sMLVpDqAkA6LSw/9749GsbF8o/SUkfCXLOZGwAvvopMkaceitrOGp
X-Developer-Key: i=dormancygrace@gmail.com; a=ed25519;
 pk=A9dcnfxBrYDlj5dPQTucdRt6lwNSvfpq1s18faLUrSk=
X-Endpoint-Received: by B4 Relay for dormancygrace@gmail.com/netdev with auth_id=1799
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

On PDMA, mtk_tx_unmap() decides what to unmap from the lengths stored
in the tx_buf, but only clears the flags and the data pointer when it
is done. A buffer that has been completed by mtk_poll_tx_pdma() keeps
its stale address and length until the slot is reused.

mtk_tx_clean() walks the whole ring when the interface is closed or
the hardware is reset, and unmaps every such buffer a second time.

Clear the lengths once the buffers have been unmapped.

The lengths only exist with CONFIG_NEED_DMA_MAP_STATE, so this is
limited to configurations that keep DMA unmap state. Found by code
inspection; not reproduced on hardware.

Fixes: 296c9120752b ("net: ethernet: mediatek: Add MT7628/88 SoC support")
Signed-off-by: Gleb Pesin <dormancygrace@gmail.com>
---
 drivers/net/ethernet/mediatek/mtk_eth_soc.c | 2 ++
 1 file changed, 2 insertions(+)

diff --git a/drivers/net/ethernet/mediatek/mtk_eth_soc.c b/drivers/net/ethernet/mediatek/mtk_eth_soc.c
index afc92e39c5fa..1d60af957d1e 100644
--- a/drivers/net/ethernet/mediatek/mtk_eth_soc.c
+++ b/drivers/net/ethernet/mediatek/mtk_eth_soc.c
@@ -1432,6 +1432,7 @@ static void mtk_tx_unmap(struct mtk_eth *eth, struct mtk_tx_buf *tx_buf,
 					       dma_unmap_addr(tx_buf, dma_addr0),
 					       dma_unmap_len(tx_buf, dma_len0),
 					       DMA_TO_DEVICE);
+			dma_unmap_len_set(tx_buf, dma_len0, 0);
 		}
 
 		if (dma_unmap_len(tx_buf, dma_len1)) {
@@ -1439,6 +1440,7 @@ static void mtk_tx_unmap(struct mtk_eth *eth, struct mtk_tx_buf *tx_buf,
 				       dma_unmap_addr(tx_buf, dma_addr1),
 				       dma_unmap_len(tx_buf, dma_len1),
 				       DMA_TO_DEVICE);
+			dma_unmap_len_set(tx_buf, dma_len1, 0);
 		}
 	}
 

-- 
2.53.0

