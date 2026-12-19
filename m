From: Gleb Pesin <dormancygrace@gmail.com>
Date: Sat, 19 Dec 2026 12:05:17 +0000
Subject: [PATCH net v2 8/8] net: ethernet: mtk_eth_soc: gate TX on per-MAC
 DMA ownership
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261219-mtk-eth-resource-fixes-v2-8-0723d5df86db@gmail.com>
References: <20261219-mtk-eth-resource-fixes-v2-0-0723d5df86db@gmail.com>
In-Reply-To: <20261219-mtk-eth-resource-fixes-v2-0-0723d5df86db@gmail.com>
To: Felix Fietkau <nbd@nbd.name>, Lorenzo Bianconi <lorenzo@kernel.org>, 
 Andrew Lunn <andrew+netdev@lunn.ch>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 Russell King <linux@armlinux.org.uk>, Alexei Starovoitov <ast@kernel.org>, 
 Daniel Borkmann <daniel@iogearbox.net>, 
 Jesper Dangaard Brouer <hawk@kernel.org>, 
 John Fastabend <john.fastabend@gmail.com>, 
 Stanislav Fomichev <sdf@fomichev.me>, Sean Wang <sean.wang@mediatek.com>
Cc: Frank Wunderlich <frank-w@public-files.de>, 
 =?utf-8?q?Ar=C4=B1n=C3=A7_=C3=9CNAL?= <arinc.unal@arinc9.com>, 
 netdev@vger.kernel.org, linux-kernel@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, linux-mediatek@lists.infradead.org, 
 John Crispin <john@phrozen.org>, Michael Lee <igvtee@gmail.com>, 
 Stefan Roese <sr@denx.de>, bpf@vger.kernel.org, 
 Piotr Kubik <piotr@kubik.pl>, Gleb Pesin <dormancygrace@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797681915; l=4363;
 i=dormancygrace@gmail.com; s=netdev; h=from:subject:message-id;
 bh=ut8Ts17XaHY2m2Z+qOnh24l5692+vFG8Uwc+x/+GbWA=;
 b=bYs6EB3r9jtEzbCI+PZ1FMUK4EhEfuhnjzQ7MX8aHeVNOZtfxAz1nR8mWnC7Fjy1gzD2c80gz
 BA9tF0dwS4uBiICVhsrLxrbbsVNN0zHOTe+6JI2FduRnZA0GNHX4gLQ
X-Developer-Key: i=dormancygrace@gmail.com; a=ed25519;
 pk=A9dcnfxBrYDlj5dPQTucdRt6lwNSvfpq1s18faLUrSk=
X-Endpoint-Received: by B4 Relay for dormancygrace@gmail.com/netdev with auth_id=1799
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A reset can stop one MAC while another still owns the shared DMA
rings. If the stopped MAC fails to reopen, mtk_poll_tx() can wake
its queue from a completion on the other MAC. The core closes the
failed MAC shortly afterwards, but TX and XDP redirect can run
before that close. The failed MAC must not submit through its
former ring ownership.

Set and clear dma_user under the page lock used by both TX paths.
Check ownership after taking that lock, before touching TX ring
descriptors. Wake only queues belonging to MACs that still own
DMA, under the same lock. This also keeps a stopped sibling from
making mtk_queue_stopped() report a full active ring.

An AI code review agent identified the half-open TX risk.
OpenAI Codex (GPT-6) assisted with the implementation and tests.
A KUnit test exercised both TX entry points with and without
ownership, using a synthetic empty DMA ring to avoid MMIO. QEMU
ran the test with lockdep. Kernel selftests did not cover this
driver path. The board test used an MT7620 WE826-T2 RAM kernel
with a single MAC; multi-MAC NETSYS v2/v3 hardware was unavailable.

Fixes: 656e705243fd ("net-next: mediatek: add support for MT7623 ethernet")
Signed-off-by: Gleb Pesin <dormancygrace@gmail.com>
---
 drivers/net/ethernet/mediatek/mtk_eth_soc.c | 31 +++++++++++++++++++----------
 1 file changed, 20 insertions(+), 11 deletions(-)

diff --git a/drivers/net/ethernet/mediatek/mtk_eth_soc.c b/drivers/net/ethernet/mediatek/mtk_eth_soc.c
index 2dd3a3eb205c..5c01c8bf796b 100644
--- a/drivers/net/ethernet/mediatek/mtk_eth_soc.c
+++ b/drivers/net/ethernet/mediatek/mtk_eth_soc.c
@@ -1755,7 +1755,7 @@ static int mtk_queue_stopped(struct mtk_eth *eth)
 	int i;
 
 	for (i = 0; i < MTK_MAX_DEVS; i++) {
-		if (!eth->netdev[i])
+		if (!eth->netdev[i] || !eth->mac[i]->dma_user)
 			continue;
 		if (netif_queue_stopped(eth->netdev[i]))
 			return 1;
@@ -1769,7 +1769,7 @@ static void mtk_wake_queue(struct mtk_eth *eth)
 	int i;
 
 	for (i = 0; i < MTK_MAX_DEVS; i++) {
-		if (!eth->netdev[i])
+		if (!eth->netdev[i] || !eth->mac[i]->dma_user)
 			continue;
 		netif_tx_wake_all_queues(eth->netdev[i]);
 	}
@@ -1797,7 +1797,8 @@ static netdev_tx_t mtk_start_xmit(struct sk_buff *skb, struct net_device *dev)
 	 */
 	spin_lock(&eth->page_lock);
 
-	if (unlikely(test_bit(MTK_RESETTING, &eth->state)))
+	if (unlikely(!mac->dma_user ||
+		     test_bit(MTK_RESETTING, &eth->state)))
 		goto drop;
 
 	tx_num = mtk_cal_txd_req(eth, skb);
@@ -2008,14 +2009,15 @@ static int mtk_xdp_submit_frame(struct mtk_eth *eth, struct xdp_frame *xdpf,
 	struct mtk_tx_dma *htxd, *txd;
 	void *data = xdpf->data;
 
-	if (unlikely(test_bit(MTK_RESETTING, &eth->state)))
-		return -EBUSY;
-
 	nr_frags = unlikely(xdp_frame_has_frags(xdpf)) ? sinfo->nr_frags : 0;
-	if (unlikely(atomic_read(&ring->free_count) <= 1 + nr_frags))
-		return -EBUSY;
 
 	spin_lock(&eth->page_lock);
+	if (unlikely(!mac->dma_user ||
+		     test_bit(MTK_RESETTING, &eth->state) ||
+		     atomic_read(&ring->free_count) <= 1 + nr_frags)) {
+		spin_unlock(&eth->page_lock);
+		return -EBUSY;
+	}
 
 	txd = ring->next_free;
 	if (txd == ring->last_free) {
@@ -2579,9 +2581,11 @@ static int mtk_poll_tx(struct mtk_eth *eth, int budget)
 			  &dim_sample);
 	net_dim(&eth->tx_dim, &dim_sample);
 
+	spin_lock(&eth->page_lock);
 	if (mtk_queue_stopped(eth) &&
-	    (atomic_read(&ring->free_count) > ring->thresh))
+	    atomic_read(&ring->free_count) > ring->thresh)
 		mtk_wake_queue(eth);
+	spin_unlock(&eth->page_lock);
 
 	return state.total;
 }
@@ -3699,7 +3703,9 @@ static int mtk_open(struct net_device *dev)
 		refcount_inc(&eth->dma_refcnt);
 	}
 
+	spin_lock_bh(&eth->page_lock);
 	mac->dma_user = true;
+	spin_unlock_bh(&eth->page_lock);
 	phylink_start(mac->phylink);
 	netif_tx_start_all_queues(dev);
 
@@ -3753,10 +3759,13 @@ static int mtk_stop(struct net_device *dev)
 	/* Recovery can close a MAC after a failed reopen. Removal
 	 * can also stop a MAC that is already down.
 	 */
-	if (!mac->dma_user)
+	spin_lock_bh(&eth->page_lock);
+	if (!mac->dma_user) {
+		spin_unlock_bh(&eth->page_lock);
 		return 0;
-
+	}
 	mac->dma_user = false;
+	spin_unlock_bh(&eth->page_lock);
 	phylink_stop(mac->phylink);
 
 	netif_tx_disable(dev);

-- 
2.53.0

