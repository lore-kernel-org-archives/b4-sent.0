From: Gleb Pesin <dormancygrace@gmail.com>
Date: Thu, 31 Dec 2026 19:04:16 +0000
Subject: [PATCH net 3/3] net: ethernet: mtk_eth_soc: do not copy ib1 from
 an unbound FOE entry
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261231-mtk-ppe-flow-fixes-v1-3-4db1d50e6e8e@gmail.com>
References: <20261231-mtk-ppe-flow-fixes-v1-0-4db1d50e6e8e@gmail.com>
In-Reply-To: <20261231-mtk-ppe-flow-fixes-v1-0-4db1d50e6e8e@gmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798743855; l=2568;
 i=dormancygrace@gmail.com; s=netdev; h=from:subject:message-id;
 bh=cl28LIWMEXRwkdiXu5Sego/2/j1Rv4AWqqavTM3rNEc=;
 b=+1nv1eF3ffWl6i4m8kDVdO0sYrFUskuOPM7ZGmhzsYANDZPlCoYX3N7fPdpe3XK1/wKCSlpvO
 glP2pp//lmWBQQODwqj/LG4jBph3mxqR8hcjpzJxkgCTrtJ0SqT+ZeH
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

Treat an entry that is no longer bound like one whose tuple changed:
forget the slot and keep the driver's ib1, so that the next commit
binds the flow again.

On a Zbtlink Z8102AX (MT7981), a 300 Mbit/s UDP stream that is stopped
for longer than the PPE UDP age and started again with the same ports
ran at 225 and 261 Mbit/s in two runs and lost 24% and 12% of the
datagrams; a trace of the first run shows a commit with state 0 every
100 ms. With the change the second stream is bound by a single commit
and ran at 299 and 300 Mbit/s with 0.26% and 0.11% loss.

The same is seen on a WE826-T2 (MT7620A) with an out-of-tree port of the
PPE code to that SoC: four of four restarted 90 Mbit/s streams were not
bound and lost 20 to 21% of the datagrams, and with the change four of
four were bound and lost none.

This change was written with Claude (claude-fable-5-2).

Fixes: c4f033d9e03e ("net: ethernet: mtk_eth_soc: rework hardware flow table management")
Signed-off-by: Gleb Pesin <dormancygrace@gmail.com>
---
 drivers/net/ethernet/mediatek/mtk_ppe.c | 7 ++++++-
 1 file changed, 6 insertions(+), 1 deletion(-)

diff --git a/drivers/net/ethernet/mediatek/mtk_ppe.c b/drivers/net/ethernet/mediatek/mtk_ppe.c
index 1519ab498052..2c4600106940 100644
--- a/drivers/net/ethernet/mediatek/mtk_ppe.c
+++ b/drivers/net/ethernet/mediatek/mtk_ppe.c
@@ -602,7 +602,12 @@ mtk_flow_entry_update(struct mtk_ppe *ppe, struct mtk_flow_entry *entry)
 
 	hwe = mtk_foe_get_entry(ppe, entry->hash);
 	memcpy(&foe, hwe, ppe->eth->soc->foe_entry_size);
-	if (!mtk_flow_entry_match(ppe->eth, entry, &foe)) {
+	/* The hardware unbinds an entry that aged out but keeps its tuple.
+	 * Taking ib1 from such an entry would make the next commit write an
+	 * unbound entry.
+	 */
+	if (!mtk_flow_entry_match(ppe->eth, entry, &foe) ||
+	    FIELD_GET(MTK_FOE_IB1_STATE, foe.ib1) != MTK_FOE_STATE_BIND) {
 		entry->hash = 0xffff;
 		goto out;
 	}

-- 
2.53.0

