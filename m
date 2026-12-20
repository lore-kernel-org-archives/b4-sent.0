From: Brien Oberstein <coderbri@gmail.com>
Subject: [PATCH net-next 0/2] net: ethernet: mtk_eth_soc: flush the PPE
 cache as MediaTek's driver does
Date: Sun, 20 Dec 2026 11:03:04 -0500
Message-Id: <20261220-mtk-ppe-cache-flush-v1-0-a5451d7e5269@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/x3MQQrCMBBG4auUWTvgzKJQryIuQvLHDNUYkiiF0
 rs3uPwW7+3UUA2NbtNOFT9r9skDcpnIJ5efYAvDpFedRUX43VcuBeydT+D4+rbECItGCU40zjT
 KUhFt+1/vlNE5Y+v0OI4T+QKLwm8AAAA=
X-Change-ID: 20261211-mtk-ppe-cache-flush-ed92f1da12f6
To: Felix Fietkau <nbd@nbd.name>, Lorenzo Bianconi <lorenzo@kernel.org>, 
 Andrew Lunn <andrew+netdev@lunn.ch>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 Pablo Neira Ayuso <pablo@netfilter.org>
Cc: netdev@vger.kernel.org, linux-kernel@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, linux-mediatek@lists.infradead.org, 
 Brien Oberstein <coderbri@gmail.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797782584; l=1684;
 i=coderbri@gmail.com; h=from:subject:message-id;
 bh=aUDCDBpKzxfo3baO1VU75UgaBPn0KivPiNJuAKKLKLQ=;
 b=7Eb/pJL0Bq0eb5nw9rFR8V/GhS1xFGDzMa6wSz+aDAWaaR1SZkjZRbqem0SxUDUo/Mi7MHABC
 YXDfCSCETlGC2pYvvzZf5AfQCilyBCvHXEmy+lGkyd7eNMcpWVVJ4sb
X-Developer-Key: i=coderbri@gmail.com; a=ed25519;
 pk=21O24+mkya41Nqc3fL/I1otkl/+rxkd8PN7Bikxqfh0=
X-Endpoint-Received: by B4 Relay for coderbri@gmail.com/default with auth_id=1844
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Two changes to when and how mtk_eth_soc flushes the PPE's entry cache,
both bringing it in line with MediaTek's own SDK driver. With flows
binding at a high rate, the current flushing makes the PPE relearn
long-lived bound flows: it starts one over as a new unbound entry and
sends its packets to the CPU until it binds again.

Patch 1 stops flushing after binding an entry. Only an unbound slot is
ever bound, so the cache holds no bound copy to drop.

Patch 2 makes the flushes that remain, after an entry is invalidated,
clear the cache only while the PPE is idle, and lock the cache's
reserved line again afterwards, which needs the cache enabled after
the PPE.

On MT7986 the two together ended the relearns in a test that provoked
them; which of the two does it was not separated. Each patch says how
it was tested. Both were found by an AI coding assistant (Claude)
comparing this driver with MediaTek's SDK driver, and the patches and
their messages were written with it.

Patch 1 relies on commit 6ed628e598a2 ("net: ethernet: mtk_eth_soc: set
MIB counting before a PPE entry binds").

---
Brien Oberstein (2):
      net: ethernet: mtk_eth_soc: do not flush the PPE cache after binding an entry
      net: ethernet: mtk_eth_soc: clear the PPE cache only while the PPE is idle

 drivers/net/ethernet/mediatek/mtk_ppe.c      | 85 +++++++++++++++++++++++++++-
 drivers/net/ethernet/mediatek/mtk_ppe_regs.h | 26 +++++++++
 2 files changed, 108 insertions(+), 3 deletions(-)
---
base-commit: 08e870ac6066dad19bf644aba63d5c8660f02212
change-id: 20261211-mtk-ppe-cache-flush-ed92f1da12f6

Best regards,
-- 
Brien Oberstein <coderbri@gmail.com>

