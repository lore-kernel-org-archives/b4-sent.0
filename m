From: Gleb Pesin <dormancygrace@gmail.com>
Date: Wed, 09 Dec 2026 15:31:32 +0000
Subject: [PATCH net v2 3/3] net: ethernet: mtk_eth_soc: reset PDMA TX
 completion index on ring setup
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261209-mt7620-pdma-net-20261208-v2-3-be0ed4f7627d@gmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796830291; l=1580;
 i=dormancygrace@gmail.com; s=netdev; h=from:subject:message-id;
 bh=uzfpu6JXlgWH30+wfK1MWv+psrzCdFCLwQ5PsccZHo8=;
 b=KMrCXcEGArxKXRrrLykM1G7MBxs4erUwO6E0ZW/NBX2JwndGpfyQ+FaFIWtgJISKQJLZ4HvcQ
 a7a7r5CyII8B65awSyQKQccKyzcJqYYB5865mKwhK+6u0l9G0G4bSwJ
X-Developer-Key: i=dormancygrace@gmail.com; a=ed25519;
 pk=A9dcnfxBrYDlj5dPQTucdRt6lwNSvfpq1s18faLUrSk=
X-Endpoint-Received: by B4 Relay for dormancygrace@gmail.com/netdev with auth_id=1799
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

mtk_tx_alloc() starts a new PDMA ring at descriptor zero. After a
close and reopen, mtk_poll_tx_pdma() still starts at the index saved
from the previous ring. If that slot is empty, the poll loop stops
without reclaiming the outstanding buffers at the start of the ring.

Reset the software completion index when programming the new PDMA
ring. The QDMA completion path uses separate pointers.

Found by code inspection while working on MT7620. With a mocked DMA
index and one completed skb in slot 0 after reopen, the poll function
reclaims no skb when the old cursor is 5, and one with this change.
This has not been reproduced on MT7628/MT7688 hardware.

Fixes: 296c9120752b ("net: ethernet: mediatek: Add MT7628/88 SoC support")
Link: https://lore.kernel.org/r/20261205172152.3142989-2-hjf3108@gmail.com
Signed-off-by: Gleb Pesin <dormancygrace@gmail.com>
---
 drivers/net/ethernet/mediatek/mtk_eth_soc.c | 1 +
 1 file changed, 1 insertion(+)

diff --git a/drivers/net/ethernet/mediatek/mtk_eth_soc.c b/drivers/net/ethernet/mediatek/mtk_eth_soc.c
index 3a8a2bfd3552..88626e01e1cd 100644
--- a/drivers/net/ethernet/mediatek/mtk_eth_soc.c
+++ b/drivers/net/ethernet/mediatek/mtk_eth_soc.c
@@ -2773,6 +2773,7 @@ static int mtk_tx_alloc(struct mtk_eth *eth)
 		if (mtk_is_netsys_v2_or_greater(eth))
 			mtk_w32(eth, val, soc->reg_map->qdma.tx_sch_rate + 4);
 	} else {
+		ring->cpu_idx = 0;
 		mtk_w32(eth, ring->phys_pdma, MT7628_TX_BASE_PTR0);
 		mtk_w32(eth, ring_size, MT7628_TX_MAX_CNT0);
 		mtk_w32(eth, 0, MT7628_TX_CTX_IDX0);

-- 
2.53.0

