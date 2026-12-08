From: Gleb Pesin <dormancygrace@gmail.com>
Subject: [PATCH net 0/2] net: ethernet: mtk_eth_soc: fix PDMA transmit DMA
 bookkeeping
Date: Tue, 08 Dec 2026 15:30:33 +0000
Message-Id: <20261208-mt7620-pdma-net-20261208-v1-0-870182e54926@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/z2MwQ7CIBBEf6XZsxuBxmL9FeNhoavFpNgAmiZN/
 12g0ePMvHkrRA6OI1yaFQJ/XHQvn4M8NGBH8g9GN+QMSqhOKnHGKelOCZyHidBzwv+gJUnqzan
 tjYZ8nwPf3VLVV8gk3PYyvs2TbSrSghmKjCaQt2Opdv2x6uv088O2fQHRnzGArQAAAA==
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
 Gleb Pesin <dormancygrace@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796743860; l=1333;
 i=dormancygrace@gmail.com; s=netdev; h=from:subject:message-id;
 bh=UhbLsEaQUHVQmWrYMiilQG6j9zMkbW0M91md2AIbTwk=;
 b=dL1ZZBX0Gfc3jPMJT3QaJ8VZZoyedCSbYLjX+ZCHLkbGS0XE4FFxwInWG3dE3oSkfIJFXn28I
 Nur+dgOGpQXBL8BYTZUnBfhqqdSDig5XkASQLnGlEz0x2y0dsdQT5kP
X-Developer-Key: i=dormancygrace@gmail.com; a=ed25519;
 pk=A9dcnfxBrYDlj5dPQTucdRt6lwNSvfpq1s18faLUrSk=
X-Endpoint-Received: by B4 Relay for dormancygrace@gmail.com/netdev with auth_id=1799
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

PDMA packs two buffers in one TX descriptor. Keep the skb until its
last descriptor completes, match each DMA mapping with its unmap call,
and clear the saved lengths so ring teardown skips completed mappings.
The first patch also corrects the shared mapping-error unwind, which is
used by QDMA as well.

These issues were identified by code inspection while developing the
MT7620 port. With these two patches applied to net at 06fe740f7bec,
mtk_eth_soc.o builds with W=1 and KCFLAGS=-Werror on little-endian MIPS
and arm64. The standalone pair has not been run on hardware. Earlier
WE826 tests covered a larger MT7620 integration tree, including active
teardown with DMA API debugging. No MT7628 or QDMA hardware reproduction
or DMA mapping failure injection is claimed here.

Codex assisted with analysis, preparation and validation.

---
Gleb Pesin (2):
      net: ethernet: mtk_eth_soc: fix PDMA TX buffer ownership
      net: ethernet: mtk_eth_soc: do not unmap completed PDMA TX buffers twice

 drivers/net/ethernet/mediatek/mtk_eth_soc.c | 32 ++++++++++++++++++++++-------
 1 file changed, 25 insertions(+), 7 deletions(-)
---
base-commit: 06fe740f7becfac128bb83c66326184e2c5ffa93
change-id: 20261208-mt7620-pdma-net-20261208-71a1a9b539b7

Best regards,
--  
Gleb Pesin <dormancygrace@gmail.com>

