From: Gleb Pesin <dormancygrace@gmail.com>
Subject: [PATCH net v2 0/3] net: ethernet: mtk_eth_soc: fix PDMA transmit
 DMA bookkeeping
Date: Wed, 09 Dec 2026 15:31:29 +0000
Message-Id: <20261209-mt7620-pdma-net-20261208-v2-0-be0ed4f7627d@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/4WOTQ6CMBCFr0Jm7WhbhYIr72FYtGWEGgukRaIh3
 F0o0a3L9/flTRDIWwpwTibwNNpgu3YRYpeAaVRbE9pq0SCYyLhgObpBZoJhXzmFLQ34CyRXXBU
 6PRZawjLvPd3sK6KvsDSh3Mzw1Hcywwpda1oFQu1Va5rV2vCHiI/Rl792GxuGzr/j2ZFH8P9fI
 0eGuWQ8F5SeCpFdaqfsY286B+U8zx9GbavxAwEAAA==
X-Change-ID: 20261208-mt7620-pdma-net-20261208-71a1a9b539b7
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796830291; l=1841;
 i=dormancygrace@gmail.com; s=netdev; h=from:subject:message-id;
 bh=EES7N4wcjITYoBNF+Vj6R9c/P8AkI95NG6ekHpU91ho=;
 b=zx+4E9fkEkjYyxfhPAvEI7wk7N8y1y7PXE8DZtwnXkjUc15mHMxo/LOWOGMCUL/VXWvecpZgF
 eVMW1hSgteMAT1CeWAT99ICd6ll09pKkYkfEIhvZXemgJEOCUWJF7iD
X-Developer-Key: i=dormancygrace@gmail.com; a=ed25519;
 pk=A9dcnfxBrYDlj5dPQTucdRt6lwNSvfpq1s18faLUrSk=
X-Endpoint-Received: by B4 Relay for dormancygrace@gmail.com/netdev with auth_id=1799
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

PDMA packs two buffers in one TX descriptor and completes descriptors
one at a time. Keep the skb until its last descriptor completes, match
each unmap with its original mapping and clear the saved lengths on
completion. The mapping-error unwind in the first patch is shared with
QDMA.

The third patch resets the software TX completion index when allocating
a PDMA ring. This lets the poll loop reclaim buffers from slot zero
after the interface is reopened.

These issues were found by code inspection while developing the MT7620
port. The driver object builds on little-endian MIPS and arm64 with W=1
and KCFLAGS=-Werror. A host test using the driver's PDMA setup and poll
code with mocked hardware reproduced the stale cursor and verified the
reset. Hardware testing of this standalone series is pending.

OpenAI Codex assisted with analysis, preparation and validation.

---
Changes in v2:
- Shorten the slot-zero DMA unmap calls in patch 1 to fit 80 columns.
- Add Ho Jie Feng's Reviewed-by to patches 1 and 2.
- Include my original PDMA completion-index reset as patch 3. Ho Jie
  Feng carried it in RT3883 v1 and offered to drop it from his v2.
- Link to v1: https://patch.msgid.link/20261208-mt7620-pdma-net-20261208-v1-0-870182e54926@gmail.com

---
Gleb Pesin (3):
      net: ethernet: mtk_eth_soc: fix PDMA TX buffer ownership
      net: ethernet: mtk_eth_soc: do not unmap completed PDMA TX buffers twice
      net: ethernet: mtk_eth_soc: reset PDMA TX completion index on ring setup

 drivers/net/ethernet/mediatek/mtk_eth_soc.c | 35 ++++++++++++++++++++++-------
 1 file changed, 27 insertions(+), 8 deletions(-)
---
base-commit: 06fe740f7becfac128bb83c66326184e2c5ffa93
change-id: 20261208-mt7620-pdma-net-20261208-71a1a9b539b7

Best regards,
--  
Gleb Pesin <dormancygrace@gmail.com>

