From: Brien Oberstein <coderbri@gmail.com>
Date: Sun, 20 Dec 2026 11:03:05 -0500
Subject: [PATCH net-next 1/2] net: ethernet: mtk_eth_soc: do not flush the
 PPE cache after binding an entry
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261220-mtk-ppe-cache-flush-v1-1-a5451d7e5269@gmail.com>
References: <20261220-mtk-ppe-cache-flush-v1-0-a5451d7e5269@gmail.com>
In-Reply-To: <20261220-mtk-ppe-cache-flush-v1-0-a5451d7e5269@gmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797782584; l=3335;
 i=coderbri@gmail.com; h=from:subject:message-id;
 bh=0znjk/9RZE7oX5GIyu0ybwcuLdeGa5mo5G1oaVymVTA=;
 b=8BWESXhLu995U0ObSDnEb7ydRvZoN71cNvWsNhdxyhepM9+xZq2BktmAF7sRON2HwkBnoCYBO
 r25GEQNUiORA7nOaDbGBTsYROg9PCFLQrnzK2C60wEkR3RTU9zA5x7j
X-Developer-Key: i=coderbri@gmail.com; a=ed25519;
 pk=21O24+mkya41Nqc3fL/I1otkl/+rxkd8PN7Bikxqfh0=
X-Endpoint-Received: by B4 Relay for coderbri@gmail.com/default with auth_id=1844
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

__mtk_foe_entry_commit() flushes the PPE's entry cache after every bind.
A commit only ever fills a slot that is not bound: __mtk_ppe_check_skb(),
through which both commit paths go, returns early when the slot already
is. The flush is needed where a bound entry is invalidated or changed,
so that the PPE stops using a cached copy of it, and MediaTek's own SDK
driver flushes only there; it binds without one.

The flush is not free. It drops every cached entry, of every flow, and
the driver issues it while the PPE is working, so with flows binding at
a high rate it runs that often against the PPE's own updates to the
cache. Under that load a long-lived bound flow is relearned: the PPE
starts it over as a new unbound entry in another slot of its bucket and
sends its packets to the CPU until it binds again.

Bind without flushing. An entry the PPE reads in the middle of a commit
is still counted from then on, since commit 6ed628e598a2 ("net:
ethernet: mtk_eth_soc: set MIB counting before a PPE entry binds") sets
its MIB counting bit before the write that binds it.

The relearns were seen on MT7986 with OpenWrt's 6.12 kernel, through a
debug patch that logs every move of a flow entry between hardware
slots. A flow bound at 20,000 packets a second ran ten minutes alone
without one. With 100 new flows a second added around it, each sent
over the bind rate for 1.2 s, bound and torn down, the PPE learned it
again within ten minutes at another slot of its bucket while its own
slot was still bound with it, and twice more created an unbound copy of
it beside the bound slot. An AI coding assistant (Claude) comparing this
driver with MediaTek's SDK driver found that the SDK flushes only after
invalidating or changing a bound entry.

Tested on MT7986 with OpenWrt's 6.12 kernel, with the next patch and
other fixes to this driver. The same run, with 60,000 new flows, kept
the flow bound at its first slot throughout, and the debug patch logged
no move of any flow. Which of the two patches ends the relearns was not
separated: both change the flushes the new flows drive. Without the
flush, bindings still take at once and stay: 20 new flows at 20,000
packets a second were each bound 5 s after starting, with 101,800 to
102,200 packets counted, as on a kernel without these patches, and a
bound flow left idle for 5 to 40 s was bound again when it resumed.
Build-tested on net-next (arm64, W=1, no new warnings). No kernel
selftest covers this hardware. The patch and this message were written
with Claude.

Signed-off-by: Brien Oberstein <coderbri@gmail.com>
---
 drivers/net/ethernet/mediatek/mtk_ppe.c | 4 +++-
 1 file changed, 3 insertions(+), 1 deletion(-)

diff --git a/drivers/net/ethernet/mediatek/mtk_ppe.c b/drivers/net/ethernet/mediatek/mtk_ppe.c
index c60aac7fcf03..73dd42d47ebb 100644
--- a/drivers/net/ethernet/mediatek/mtk_ppe.c
+++ b/drivers/net/ethernet/mediatek/mtk_ppe.c
@@ -648,7 +648,9 @@ __mtk_foe_entry_commit(struct mtk_ppe *ppe, struct mtk_foe_entry *entry,
 
 	dma_wmb();
 
-	mtk_ppe_cache_clear(ppe);
+	/* No cache flush: the slot was not bound, and the PPE takes up a
+	 * binding written over an unbound entry without one.
+	 */
 }
 
 void mtk_foe_entry_clear(struct mtk_ppe *ppe, struct mtk_flow_entry *entry)

-- 
2.53.0

