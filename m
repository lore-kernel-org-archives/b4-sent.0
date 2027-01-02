From: Gleb Pesin <dormancygrace@gmail.com>
Date: Sat, 02 Jan 2027 09:59:47 +0000
Subject: [PATCH net v2 3/3] net: ethernet: mtk_eth_soc: do not copy ib1
 from an unbound FOE entry
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270102-mtk-ppe-flow-fixes-v2-3-f1dba0cd65bf@gmail.com>
References: <20270102-mtk-ppe-flow-fixes-v2-0-f1dba0cd65bf@gmail.com>
In-Reply-To: <20270102-mtk-ppe-flow-fixes-v2-0-f1dba0cd65bf@gmail.com>
To: Felix Fietkau <nbd@nbd.name>, Lorenzo Bianconi <lorenzo@kernel.org>, 
 Andrew Lunn <andrew+netdev@lunn.ch>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>, 
 Pablo Neira Ayuso <pablo@netfilter.org>
Cc: Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 netfilter-devel@vger.kernel.org, netdev@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-mediatek@lists.infradead.org, Gleb Pesin <dormancygrace@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798883987; l=2288;
 i=dormancygrace@gmail.com; s=netdev; h=from:subject:message-id;
 bh=zUjrg29auRkcfmkomitxpUL21KtFJH5mKs7vWZM6l9c=;
 b=02EOQTZSGSi4E+XyN1wGXlTF/lTkUJ1EfSNyeqTf51ZQC8ocg3t2uYUSER+urE1fm63GSphmP
 +0rR0EInAl1Bl3v+30nVnAxZOQXLVZ0GTPjWuowDBFnpcoLs2uOi3i0
X-Developer-Key: i=dormancygrace@gmail.com; a=ed25519;
 pk=A9dcnfxBrYDlj5dPQTucdRt6lwNSvfpq1s18faLUrSk=
X-Endpoint-Received: by B4 Relay for dormancygrace@gmail.com/netdev with auth_id=1799
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

mtk_flow_entry_update() refreshes the driver's copy of ib1 from the
hardware entry whenever the tuple still matches. When the PPE ages a
flow out it clears the bind state but leaves the tuple in place, so the
driver's copy gets a state other than BIND while entry->hash still
points at the slot.

If the same flow shows up again while netfilter still has it,
__mtk_ppe_check_skb() finds the entry and commits that copy, writing an
unbound entry to the hardware. This repeats for every packet the PPE
reports, and the flow stays on the software path until netfilter drops
it.

Take ib1 from the hardware only while the entry is bound, so that the
next commit binds the flow again. Keep entry->hash, as the slot still
has the counters that were not read yet.

On a Zbtlink Z8102AX (MT7981), a 300 Mbit/s UDP stream that is stopped
for 18 seconds and started again with the same ports is not bound in
four of four cases and loses 1.3 to 8.1% of the datagrams. With the
change four of four are bound and lose 0.1 to 0.3%.

The same is seen on a WE826-T2 (MT7620A) with an out-of-tree port of the
PPE code to that SoC: four of four restarted 90 Mbit/s streams were not
bound and lost 20 to 21% of the datagrams, and with the change six of
six were bound and lost none.

This change was written with Claude (claude-fable-5-2, claude-opus-5-6).

Fixes: c4f033d9e03e ("net: ethernet: mtk_eth_soc: rework hardware flow table management")
Signed-off-by: Gleb Pesin <dormancygrace@gmail.com>
---
 drivers/net/ethernet/mediatek/mtk_ppe.c | 7 +++++++
 1 file changed, 7 insertions(+)

diff --git a/drivers/net/ethernet/mediatek/mtk_ppe.c b/drivers/net/ethernet/mediatek/mtk_ppe.c
index 37478b5a53b1..90797e75dc61 100644
--- a/drivers/net/ethernet/mediatek/mtk_ppe.c
+++ b/drivers/net/ethernet/mediatek/mtk_ppe.c
@@ -612,6 +612,13 @@ mtk_flow_entry_update(struct mtk_ppe *ppe, struct mtk_flow_entry *entry)
 		return false;
 	}
 
+	/* The hardware unbinds an entry that aged out but keeps its tuple and
+	 * counters. Keep the slot, but not ib1: the next commit would write an
+	 * unbound entry.
+	 */
+	if (FIELD_GET(MTK_FOE_IB1_STATE, foe.ib1) != MTK_FOE_STATE_BIND)
+		return false;
+
 	entry->data.ib1 = foe.ib1;
 
 	return true;

-- 
2.53.0

