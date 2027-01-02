From: Gleb Pesin <dormancygrace@gmail.com>
Date: Sat, 02 Jan 2027 09:59:46 +0000
Subject: [PATCH net v2 2/3] net: ethernet: mtk_eth_soc: report lastused
 only for bound flows
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270102-mtk-ppe-flow-fixes-v2-2-f1dba0cd65bf@gmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798883987; l=4544;
 i=dormancygrace@gmail.com; s=netdev; h=from:subject:message-id;
 bh=sl79104EJwe67Gwwx0kzTdl/12D4LG1TtGwS9qyH3J0=;
 b=xaavCGv8kEUsV9nVig28kfpzZ9E5tGHw4yGzSxXa9S2kgL+dtIeqfXvERbFL0QdTzu0ln2ew7
 K4HjUQgVJCbDYvg2X4KvKF5p+b+PDcpRRLIXhSJ5i5AMARJtLt86xuE
X-Developer-Key: i=dormancygrace@gmail.com; a=ed25519;
 pk=A9dcnfxBrYDlj5dPQTucdRt6lwNSvfpq1s18faLUrSk=
X-Endpoint-Received: by B4 Relay for dormancygrace@gmail.com/netdev with auth_id=1799
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

mtk_flow_offload_update_stats() derives lastused from the timestamp in
the driver's copy of the FOE entry. That copy only gets a timestamp when
the entry is written to the hardware. For a flow direction that the PPE
never bound, such as the reply direction of a one-way UDP stream, the
timestamp is zero and the idle time is the whole PPE uptime.

lastused then is jiffies minus the uptime, which is a constant near
INITIAL_JIFFIES. On a 32-bit kernel, once jiffies has wrapped five
minutes after boot, this value is larger than the lastused of the bound
direction when the flowtable compares them as u64. The flow timeout is
then set from it and lies in the past, so the flow is torn down and
offloaded again every few seconds.

Report lastused only while the hardware has the flow bound, and leave it
unset otherwise. Check that and read the timestamp under ppe_lock, as
the receive path can bind the flow at any time.

Seen on a WE826-T2 (MT7620A, 32-bit MIPS) with an out-of-tree MT7620
PPE port of this driver: from 300 seconds of uptime on, every one-way
UDP flow was removed and added again every 4 seconds. TCP flows, which
bind both directions, were not affected. With the change four one-way
UDP flows of 40 seconds each, started after 1284 seconds of uptime, were
offloaded once each. The problem does not show on a 64-bit kernel; an
MT7981 board runs with the change without regressions.

This change was written with Claude (claude-fable-5-2, claude-opus-5-6).

Fixes: c4f033d9e03e ("net: ethernet: mtk_eth_soc: rework hardware flow table management")
Signed-off-by: Gleb Pesin <dormancygrace@gmail.com>
---
 drivers/net/ethernet/mediatek/mtk_ppe.c         | 24 +++++++++++++++---------
 drivers/net/ethernet/mediatek/mtk_ppe_offload.c |  5 +++--
 2 files changed, 18 insertions(+), 11 deletions(-)

diff --git a/drivers/net/ethernet/mediatek/mtk_ppe.c b/drivers/net/ethernet/mediatek/mtk_ppe.c
index 59814a22bd66..37478b5a53b1 100644
--- a/drivers/net/ethernet/mediatek/mtk_ppe.c
+++ b/drivers/net/ethernet/mediatek/mtk_ppe.c
@@ -588,33 +588,33 @@ mtk_flow_entry_update_l2(struct mtk_ppe *ppe, struct mtk_flow_entry *entry)
 	}
 }
 
-static void
+/* Returns true if the hardware has the flow bound. */
+static bool
 mtk_flow_entry_update(struct mtk_ppe *ppe, struct mtk_flow_entry *entry)
 {
 	struct mtk_foe_entry foe = {};
 	struct mtk_foe_entry *hwe;
 
-	spin_lock_bh(&ppe_lock);
+	lockdep_assert_held(&ppe_lock);
 
 	if (entry->type == MTK_FLOW_TYPE_L2) {
 		mtk_flow_entry_update_l2(ppe, entry);
-		goto out;
+		return !hlist_empty(&entry->l2_flows);
 	}
 
 	if (entry->hash == 0xffff)
-		goto out;
+		return false;
 
 	hwe = mtk_foe_get_entry(ppe, entry->hash);
 	memcpy(&foe, hwe, ppe->eth->soc->foe_entry_size);
 	if (!mtk_flow_entry_match(ppe->eth, entry, &foe)) {
 		entry->hash = 0xffff;
-		goto out;
+		return false;
 	}
 
 	entry->data.ib1 = foe.ib1;
 
-out:
-	spin_unlock_bh(&ppe_lock);
+	return true;
 }
 
 static void
@@ -820,9 +820,15 @@ void __mtk_ppe_check_skb(struct mtk_ppe *ppe, struct sk_buff *skb, u16 hash)
 
 int mtk_foe_entry_idle_time(struct mtk_ppe *ppe, struct mtk_flow_entry *entry)
 {
-	mtk_flow_entry_update(ppe, entry);
+	int idle = -ENOENT;
+
+	spin_lock_bh(&ppe_lock);
+	/* The timestamp is only valid while the hardware has the flow bound. */
+	if (mtk_flow_entry_update(ppe, entry))
+		idle = __mtk_foe_entry_idle_time(ppe, entry->data.ib1);
+	spin_unlock_bh(&ppe_lock);
 
-	return __mtk_foe_entry_idle_time(ppe, entry->data.ib1);
+	return idle;
 }
 
 int mtk_ppe_prepare_reset(struct mtk_ppe *ppe)
diff --git a/drivers/net/ethernet/mediatek/mtk_ppe_offload.c b/drivers/net/ethernet/mediatek/mtk_ppe_offload.c
index 2afc59251f49..86def0073984 100644
--- a/drivers/net/ethernet/mediatek/mtk_ppe_offload.c
+++ b/drivers/net/ethernet/mediatek/mtk_ppe_offload.c
@@ -534,14 +534,15 @@ mtk_flow_offload_update_stats(struct mtk_eth *eth, struct flow_stats *stats,
 			      struct mtk_flow_entry *entry)
 {
 	struct mtk_foe_accounting diff;
-	u32 idle;
+	int idle;
 
 	/* On driver removal the clocks go off before the flows are gone. */
 	if (!test_bit(MTK_HW_INIT, &eth->state))
 		return;
 
 	idle = mtk_foe_entry_idle_time(eth->ppe[entry->ppe_index], entry);
-	stats->lastused = jiffies - idle * HZ;
+	if (idle >= 0)
+		stats->lastused = jiffies - idle * HZ;
 
 	if (entry->hash != 0xFFFF &&
 	    mtk_foe_entry_get_mib(eth->ppe[entry->ppe_index], entry->hash,

-- 
2.53.0

