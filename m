From: Brien Oberstein <coderbri@gmail.com>
Subject: [PATCH net-next v2 0/2] net: ethernet: mtk_eth_soc: fix the PPE's
 flow accounting setup
Date: Wed, 16 Dec 2026 12:05:52 -0500
Message-Id: <20261216-mtk-ppe-mib-counting-v2-0-9c013ce46845@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/32NQQqDMBBFryKz7pQkUpWueo/iQpOJDm0SSVKxi
 Hdv8ABdPh7//R0SRaYE92qHSCsnDr6AulSg58FPhGwKgxKqkUpKdPmFy0LoeEQdPj6zn/Cmu64
 21NrWNFCmSyTL25l9gqeMnrYMfTEzpxzi9/xb5en/p1eJAsmoUQjbWKvrx+QGfl91cNAfx/EDE
 1YB08IAAAA=
X-Change-ID: 20261211-mtk-ppe-mib-counting-5c883de7f7d6
To: Felix Fietkau <nbd@nbd.name>, Lorenzo Bianconi <lorenzo@kernel.org>, 
 Andrew Lunn <andrew+netdev@lunn.ch>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 Daniel Golle <daniel@makrotopia.org>
Cc: netdev@vger.kernel.org, linux-kernel@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, linux-mediatek@lists.infradead.org, 
 Brien Oberstein <coderbri@gmail.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797440752; l=2088;
 i=coderbri@gmail.com; h=from:subject:message-id;
 bh=wqUtqkZN1TvqWFKZbCH4YQGhsN/ddk0RoDUq2iTfWcM=;
 b=Dj2ku4JuuDK33J+cv6uKVnW2irZ8eYdg1KVGIeagtoZuD90FPPLDSDYOMqHjnV8G+ujxOFdCe
 MIO0ykiXp+WAcXTRvTLEqX0K82KIAlQ4ruY9gbrF177dHxpahZEk3sT
X-Developer-Key: i=coderbri@gmail.com; a=ed25519;
 pk=21O24+mkya41Nqc3fL/I1otkl/+rxkd8PN7Bikxqfh0=
X-Endpoint-Received: by B4 Relay for coderbri@gmail.com/default with auth_id=1844
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Two fixes to how mtk_eth_soc sets up the PPE's per-flow counters (MIB),
both dating from the commit that added them, 3fbe4d8c0e53 ("net:
ethernet: mtk_eth_soc: ppe: add support for flow accounting").

Patch 1 turns on the MIB counter cache, which mtk_ppe_start() means to
enable but leaves off, and turns it off again in mtk_ppe_stop(). On
MT7986 that takes about 150 ns off each packet the PPE forwards.

Patch 2 sets an entry's MIB counting bit before the write that binds the
entry rather than after it, so no packet forwarded by a newly bound
entry goes uncounted. That race has not been seen.

Neither has a user-visible effect beyond patch 1's latency, hence
net-next. Both were found by an AI coding assistant (Claude) comparing
this driver with MediaTek's SDK driver, and the patches and their
messages were written with it. Each patch says how it was tested.

---
Changes in v2:
- Patch 2: set the counting bit in the entry before it is copied into
  the table, so ib2 is found from the new entry's packet type and not
  from the type of the slot's previous entry (Sashiko).
- Patch 1: turn the cache off in mtk_ppe_stop(), waiting for the
  write-back the hardware runs as it turns off, so no count is left in
  it across a stop or over a freed table (Sashiko). It is turned off
  before the PPE is disabled: the write-back finishes only while the PPE
  is enabled.
- Patch 1: drop the MT7629 paragraph. This driver sets up no PPE there,
  so the patch does not reach it (Sashiko).
- Link to v1: https://lore.kernel.org/r/20261211-mtk-ppe-mib-counting-v1-0-ed2b00f6ffc3@gmail.com

---
Brien Oberstein (2):
      net: ethernet: mtk_eth_soc: enable the PPE MIB cache
      net: ethernet: mtk_eth_soc: set MIB counting before a PPE entry binds

 drivers/net/ethernet/mediatek/mtk_ppe.c | 26 +++++++++++++++++++-------
 1 file changed, 19 insertions(+), 7 deletions(-)
---
base-commit: 1d68037c9a04535d3cd58aec346a2a9bdb680584
change-id: 20261211-mtk-ppe-mib-counting-5c883de7f7d6

Best regards,
-- 
Brien Oberstein <coderbri@gmail.com>

