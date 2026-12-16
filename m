From: Brien Oberstein <coderbri@gmail.com>
Date: Wed, 16 Dec 2026 12:05:54 -0500
Subject: [PATCH net-next v2 2/2] net: ethernet: mtk_eth_soc: set MIB
 counting before a PPE entry binds
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261216-mtk-ppe-mib-counting-v2-2-9c013ce46845@gmail.com>
References: <20261216-mtk-ppe-mib-counting-v2-0-9c013ce46845@gmail.com>
In-Reply-To: <20261216-mtk-ppe-mib-counting-v2-0-9c013ce46845@gmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797440752; l=3201;
 i=coderbri@gmail.com; h=from:subject:message-id;
 bh=WIVElyzTRQ0RaTx9c4H/xiITxhSLzxYCQCjt7h1ZXWI=;
 b=SJQVe7bhBBVVoGgnSqqaeMxuJoc8bHPxp9djxljYcAKTJvaTVpZ2YZhOSoZTi5IU/BEJUsyCk
 2RWhSLTGZY1CHY39YKeck5n09CPIsRyz5CzTyTNlZHBjhD9a2O/BJdz
X-Developer-Key: i=coderbri@gmail.com; a=ed25519;
 pk=21O24+mkya41Nqc3fL/I1otkl/+rxkd8PN7Bikxqfh0=
X-Endpoint-Received: by B4 Relay for coderbri@gmail.com/default with auth_id=1844
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

__mtk_foe_entry_commit() writes the entry's body, then ib1, which binds
it, and only then sets the MIB counting bit in its ib2. If the PPE reads
the entry between the ib1 and ib2 writes, it forwards the flow's packets
without counting them, and they are missing from the byte and packet
counts the driver reports to the flowtable, and from there to conntrack.
That lasts until the cache clear that ends the commit makes the PPE read
the entry again, so only a few packets can be missed.

Set the bit in the entry before it is copied into the table, as
MediaTek's own SDK driver does, so an entry is counted from the moment
it binds. The bit goes into the entry rather than the table's copy
because mtk_foe_entry_ib2() finds ib2 from the packet type in the ib1
it is given, and until ib1 is written, the table's copy holds the type
of the slot's previous entry.

The order also matters beyond this window. MediaTek's driver does not
clear the PPE cache after binding a new entry, and a change that brings
this driver in line with it would leave an entry read mid-commit
uncounted for as long as the PPE keeps it cached. With the bit written
first, no such entry exists.

The issue was found by an AI coding assistant (Claude) comparing this
driver with MediaTek's SDK driver. It has not been triggered, and no
reproducer was written: the window is a few stores long.

Build-tested on net-next (arm64, W=1, no new warnings). In the
generated code only __mtk_foe_entry_commit() changes, where the ib2
store now precedes the copy into the table. Tested on MT7986 with
OpenWrt's 6.12 kernel, with other fixes to this driver: every freshly
bound test flow had the counting bit set in its entry's ib2, and its
packets were counted, before and after a stop and start of the PPEs.
No kernel selftest covers this hardware. The patch and this
message were written with Claude.

Fixes: 3fbe4d8c0e53 ("net: ethernet: mtk_eth_soc: ppe: add support for flow accounting")
Signed-off-by: Brien Oberstein <coderbri@gmail.com>
---
 drivers/net/ethernet/mediatek/mtk_ppe.c | 13 +++++++------
 1 file changed, 7 insertions(+), 6 deletions(-)

diff --git a/drivers/net/ethernet/mediatek/mtk_ppe.c b/drivers/net/ethernet/mediatek/mtk_ppe.c
index 0601be5a8997..c60aac7fcf03 100644
--- a/drivers/net/ethernet/mediatek/mtk_ppe.c
+++ b/drivers/net/ethernet/mediatek/mtk_ppe.c
@@ -632,19 +632,20 @@ __mtk_foe_entry_commit(struct mtk_ppe *ppe, struct mtk_foe_entry *entry,
 					 timestamp);
 	}
 
-	hwe = mtk_foe_get_entry(ppe, hash);
-	memcpy(&hwe->data, &entry->data, eth->soc->foe_entry_size - sizeof(hwe->ib1));
-	wmb();
-	hwe->ib1 = entry->ib1;
-
 	if (ppe->accounting) {
 		if (mtk_is_netsys_v2_or_greater(eth))
 			val = MTK_FOE_IB2_MIB_CNT_V2;
 		else
 			val = MTK_FOE_IB2_MIB_CNT;
-		*mtk_foe_entry_ib2(eth, hwe) |= val;
+		*mtk_foe_entry_ib2(eth, entry) |= val;
 	}
 
+	hwe = mtk_foe_get_entry(ppe, hash);
+	memcpy(&hwe->data, &entry->data, eth->soc->foe_entry_size - sizeof(hwe->ib1));
+	/* the rest of the entry must be visible before ib1 binds it */
+	wmb();
+	hwe->ib1 = entry->ib1;
+
 	dma_wmb();
 
 	mtk_ppe_cache_clear(ppe);

-- 
2.53.0

