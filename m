From: Gleb Pesin <dormancygrace@gmail.com>
Subject: [PATCH net 0/2] net: ethernet: mtk_eth_soc: fix DMA unmapping on
 close
Date: Sat, 02 Jan 2027 16:57:20 +0000
Message-Id: <20270102-mtk-dma-unmap-fixes-v1-0-8db25353f417@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/0VNSw7CIBC9SjNrJwKpafQqxsUAU4sGbBjamDS9u
 6ALd+//NhDOgQUu3QaZ1yDhlSrRhw7cROnOGHzlYJQZlFYGY3mij4RLijTjGN4sOLhee3W2bE4
 EtTln/hq1eIXEBW4/URb7YFfaXotZEkabKbmpSZYrOEqhXP4PsO8fPCnZl6QAAAA=
X-Change-ID: 20270102-mtk-dma-unmap-fixes-7c41d09be25a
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798909042; l=1453;
 i=dormancygrace@gmail.com; s=netdev; h=from:subject:message-id;
 bh=vqGWOrdFBzxsKxgCpc49tJ+vsQiO6NuaDzzaYOyv88I=;
 b=xBOMKC+oafODziW5k3+lcayE0CnO0a1wqd3eP3L5pUi2HJSJ0lB41KBnkyQZ2WEWAOsmab6aQ
 llavGZ12CdjClvYROmE5Cb7c2UkRRBiGGhYtccznH/53ZP4HevT9p6Y
X-Developer-Key: i=dormancygrace@gmail.com; a=ed25519;
 pk=A9dcnfxBrYDlj5dPQTucdRt6lwNSvfpq1s18faLUrSk=
X-Endpoint-Received: by B4 Relay for dormancygrace@gmail.com/netdev with auth_id=1799
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Two fixes for streaming DMA mappings in the close and reset path:

 - on NETSYS v2 and later the driver unmaps RX buffers whose mapping
   belongs to the page pool;
 - the QDMA scratch buffers are freed without being unmapped.

Both problems are old. The series applies to net on its own and does
not depend on my other pending mtk_eth_soc patches.

Tested on a Zbtlink ZBT-Z8102AX (MT7981B) with the net tree,
CONFIG_DMA_API_DEBUG, KASAN and lockdep, closing both MACs under
traffic 20 times:

                                 net       with this series
  DMA-API errors per close       4096      0
  4 MiB mappings left per close  1         0

The run with the series was repeated with heavier traffic, with the
same result. No DMA-API, KASAN or lockdep report was seen with the
series applied. No swiotlb or IOMMU setup was tested.

Claude assisted with both fixes, the board tests and the text.

---
Gleb Pesin (2):
      net: ethernet: mtk_eth_soc: do not unmap page pool buffers in mtk_rx_clean()
      net: ethernet: mtk_eth_soc: unmap the QDMA scratch buffers

 drivers/net/ethernet/mediatek/mtk_eth_soc.c | 23 ++++++++++++++++++++---
 drivers/net/ethernet/mediatek/mtk_eth_soc.h |  2 ++
 2 files changed, 22 insertions(+), 3 deletions(-)
---
base-commit: a3aa9c4fb37098bc972a552399045aedb911300c
change-id: 20270102-mtk-dma-unmap-fixes-7c41d09be25a

Best regards,
--  
Gleb Pesin <dormancygrace@gmail.com>

