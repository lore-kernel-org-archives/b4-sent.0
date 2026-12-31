From: Gleb Pesin <dormancygrace@gmail.com>
Date: Thu, 31 Dec 2026 19:04:15 +0000
Subject: [PATCH net 2/3] net: ethernet: mtk_eth_soc: report lastused only
 for bound flows
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261231-mtk-ppe-flow-fixes-v1-2-4db1d50e6e8e@gmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798743855; l=3108;
 i=dormancygrace@gmail.com; s=netdev; h=from:subject:message-id;
 bh=kK6bXwi1iMRc6z+sxcaiBQOHZIExSSH27IskWmmVDCo=;
 b=snhldxV8dMmPMvJzls4FBC95JkkFPRVP9WsuwrjUMRghaFjVb1V9pEjSpDMhAV2/59K2of7vP
 JNvhTZFGUwQDQrj/yn4iCaNHN3Sdy1ZCLvEsolpk3/cOtaofZZz0Th/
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
unset otherwise.

Seen on a WE826-T2 (MT7620A, 32-bit MIPS) with an out-of-tree MT7620
PPE port of this driver: from 300 seconds of uptime on, every one-way
UDP flow was removed and added again every 4 seconds. TCP flows, which
bind both directions, were not affected. With the change four UDP flows
of 40 seconds each, started after 370 seconds of uptime, were offloaded
once each. The problem does not show on a 64-bit kernel; an MT7981
board runs with the change without regressions.

This change was written with Claude (claude-fable-5-2).

Fixes: 502e84e2382d ("net: ethernet: mtk_eth_soc: add flow offloading support")
Signed-off-by: Gleb Pesin <dormancygrace@gmail.com>
---
 drivers/net/ethernet/mediatek/mtk_ppe.c         | 5 +++++
 drivers/net/ethernet/mediatek/mtk_ppe_offload.c | 5 +++--
 2 files changed, 8 insertions(+), 2 deletions(-)

diff --git a/drivers/net/ethernet/mediatek/mtk_ppe.c b/drivers/net/ethernet/mediatek/mtk_ppe.c
index c60aac7fcf03..1519ab498052 100644
--- a/drivers/net/ethernet/mediatek/mtk_ppe.c
+++ b/drivers/net/ethernet/mediatek/mtk_ppe.c
@@ -818,6 +818,11 @@ int mtk_foe_entry_idle_time(struct mtk_ppe *ppe, struct mtk_flow_entry *entry)
 {
 	mtk_flow_entry_update(ppe, entry);
 
+	/* The timestamp is only valid while the hardware has the flow bound. */
+	if (entry->type == MTK_FLOW_TYPE_L2 ? hlist_empty(&entry->l2_flows) :
+					      entry->hash == 0xffff)
+		return -ENOENT;
+
 	return __mtk_foe_entry_idle_time(ppe, entry->data.ib1);
 }
 
diff --git a/drivers/net/ethernet/mediatek/mtk_ppe_offload.c b/drivers/net/ethernet/mediatek/mtk_ppe_offload.c
index a947c354a75f..1b9a964a6a71 100644
--- a/drivers/net/ethernet/mediatek/mtk_ppe_offload.c
+++ b/drivers/net/ethernet/mediatek/mtk_ppe_offload.c
@@ -532,10 +532,11 @@ mtk_flow_offload_update_stats(struct mtk_eth *eth, struct flow_cls_offload *f,
 			      struct mtk_flow_entry *entry)
 {
 	struct mtk_foe_accounting diff;
-	u32 idle;
+	int idle;
 
 	idle = mtk_foe_entry_idle_time(eth->ppe[entry->ppe_index], entry);
-	f->stats.lastused = jiffies - idle * HZ;
+	if (idle >= 0)
+		f->stats.lastused = jiffies - idle * HZ;
 
 	if (entry->hash != 0xFFFF &&
 	    mtk_foe_entry_get_mib(eth->ppe[entry->ppe_index], entry->hash,

-- 
2.53.0

