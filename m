From: Gleb Pesin <dormancygrace@gmail.com>
Date: Wed, 23 Dec 2026 00:34:17 +0000
Subject: [PATCH net v3 8/8] net: ethernet: mtk_eth_soc: gate TX on per-MAC
 DMA ownership
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261223-mtk-eth-resource-fixes-v3-8-1d01af3e6104@gmail.com>
References: <20261223-mtk-eth-resource-fixes-v3-0-1d01af3e6104@gmail.com>
In-Reply-To: <20261223-mtk-eth-resource-fixes-v3-0-1d01af3e6104@gmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797986055; l=6030;
 i=dormancygrace@gmail.com; s=netdev; h=from:subject:message-id;
 bh=WUFugzGSU5BafqyLvZrGLhmHzi4gtPvTskE9TtrvzHg=;
 b=c8YYZuG8zrUu9Wer2HeVZxIP+LRbT62sLfOfjoRsCmQt3z+N6/0KwJGTRXUK0m1RtIpz4oZsJ
 /+O3ZOC4Nl0AbReW7RZEaMhrn/mdIRkm3gRAJ+ghvbPAq0D7W+CKU/u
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

Reject a busy XDP ring before taking the lock, then check again
under the lock. Avoid taking the lock on completions unless an
active queue is stopped. Pair the stop and completion barriers so
a concurrent completion cannot strand a queue.

Fixes: 656e705243fd ("net-next: mediatek: add support for MT7623 ethernet")
Signed-off-by: Gleb Pesin <dormancygrace@gmail.com>
---
 drivers/net/ethernet/mediatek/mtk_eth_soc.c | 64 +++++++++++++++++++++--------
 1 file changed, 48 insertions(+), 16 deletions(-)

diff --git a/drivers/net/ethernet/mediatek/mtk_eth_soc.c b/drivers/net/ethernet/mediatek/mtk_eth_soc.c
index 503651209071..191791221789 100644
--- a/drivers/net/ethernet/mediatek/mtk_eth_soc.c
+++ b/drivers/net/ethernet/mediatek/mtk_eth_soc.c
@@ -1773,7 +1773,7 @@ static int mtk_queue_stopped(struct mtk_eth *eth)
 	int i;
 
 	for (i = 0; i < MTK_MAX_DEVS; i++) {
-		if (!eth->netdev[i])
+		if (!eth->netdev[i] || !READ_ONCE(eth->mac[i]->dma_user))
 			continue;
 		if (netif_queue_stopped(eth->netdev[i]))
 			return 1;
@@ -1787,12 +1787,23 @@ static void mtk_wake_queue(struct mtk_eth *eth)
 	int i;
 
 	for (i = 0; i < MTK_MAX_DEVS; i++) {
-		if (!eth->netdev[i])
+		if (!eth->netdev[i] || !READ_ONCE(eth->mac[i]->dma_user))
 			continue;
 		netif_tx_wake_all_queues(eth->netdev[i]);
 	}
 }
 
+static void mtk_tx_stop(struct net_device *dev, struct mtk_tx_ring *ring)
+{
+	netif_tx_stop_all_queues(dev);
+	/* Pair with mtk_poll_tx() so a concurrent completion cannot
+	 * miss the stop while we miss the newly freed descriptors.
+	 */
+	smp_mb();
+	if (atomic_read(&ring->free_count) > ring->thresh)
+		netif_tx_wake_all_queues(dev);
+}
+
 static netdev_tx_t mtk_start_xmit(struct sk_buff *skb, struct net_device *dev)
 {
 	struct mtk_mac *mac = netdev_priv(dev);
@@ -1815,12 +1826,13 @@ static netdev_tx_t mtk_start_xmit(struct sk_buff *skb, struct net_device *dev)
 	 */
 	spin_lock(&eth->page_lock);
 
-	if (unlikely(test_bit(MTK_RESETTING, &eth->state)))
+	if (unlikely(!mac->dma_user ||
+		     test_bit(MTK_RESETTING, &eth->state)))
 		goto drop;
 
 	tx_num = mtk_cal_txd_req(eth, skb);
 	if (unlikely(atomic_read(&ring->free_count) <= tx_num)) {
-		netif_tx_stop_all_queues(dev);
+		mtk_tx_stop(dev, ring);
 		netif_err(eth, tx_queued, dev,
 			  "Tx Ring full when queue awake!\n");
 		spin_unlock(&eth->page_lock);
@@ -1846,7 +1858,7 @@ static netdev_tx_t mtk_start_xmit(struct sk_buff *skb, struct net_device *dev)
 		goto drop;
 
 	if (unlikely(atomic_read(&ring->free_count) <= ring->thresh))
-		netif_tx_stop_all_queues(dev);
+		mtk_tx_stop(dev, ring);
 
 	spin_unlock(&eth->page_lock);
 
@@ -2008,6 +2020,14 @@ static int mtk_xdp_frame_map(struct mtk_eth *eth, struct net_device *dev,
 	return 0;
 }
 
+static bool mtk_xdp_tx_busy(struct mtk_mac *mac, struct mtk_tx_ring *ring,
+			    unsigned int nr_frags)
+{
+	return !READ_ONCE(mac->dma_user) ||
+	       test_bit(MTK_RESETTING, &mac->hw->state) ||
+	       atomic_read(&ring->free_count) <= 1 + nr_frags;
+}
+
 static int mtk_xdp_submit_frame(struct mtk_eth *eth, struct xdp_frame *xdpf,
 				struct net_device *dev, bool dma_map)
 {
@@ -2026,14 +2046,16 @@ static int mtk_xdp_submit_frame(struct mtk_eth *eth, struct xdp_frame *xdpf,
 	struct mtk_tx_dma *htxd, *txd;
 	void *data = xdpf->data;
 
-	if (unlikely(test_bit(MTK_RESETTING, &eth->state)))
-		return -EBUSY;
-
 	nr_frags = unlikely(xdp_frame_has_frags(xdpf)) ? sinfo->nr_frags : 0;
-	if (unlikely(atomic_read(&ring->free_count) <= 1 + nr_frags))
+
+	if (unlikely(mtk_xdp_tx_busy(mac, ring, nr_frags)))
 		return -EBUSY;
 
 	spin_lock(&eth->page_lock);
+	if (unlikely(mtk_xdp_tx_busy(mac, ring, nr_frags))) {
+		spin_unlock(&eth->page_lock);
+		return -EBUSY;
+	}
 
 	txd = ring->next_free;
 	if (txd == ring->last_free) {
@@ -2597,9 +2619,14 @@ static int mtk_poll_tx(struct mtk_eth *eth, int budget)
 			  &dim_sample);
 	net_dim(&eth->tx_dim, &dim_sample);
 
-	if (mtk_queue_stopped(eth) &&
-	    (atomic_read(&ring->free_count) > ring->thresh))
-		mtk_wake_queue(eth);
+	/* Pair with mtk_tx_stop() after returning descriptors. */
+	smp_mb();
+	if (mtk_queue_stopped(eth)) {
+		spin_lock(&eth->page_lock);
+		if (atomic_read(&ring->free_count) > ring->thresh)
+			mtk_wake_queue(eth);
+		spin_unlock(&eth->page_lock);
+	}
 
 	return state.total;
 }
@@ -3718,7 +3745,9 @@ static int mtk_open(struct net_device *dev)
 		refcount_inc(&eth->dma_refcnt);
 	}
 
-	mac->dma_user = true;
+	spin_lock_bh(&eth->page_lock);
+	WRITE_ONCE(mac->dma_user, true);
+	spin_unlock_bh(&eth->page_lock);
 	phylink_start(mac->phylink);
 	netif_tx_start_all_queues(dev);
 
@@ -3772,10 +3801,13 @@ static int mtk_stop(struct net_device *dev)
 	/* Recovery can close a MAC after a failed reopen. Removal
 	 * can also stop a MAC that is already down.
 	 */
-	if (!mac->dma_user)
+	spin_lock_bh(&eth->page_lock);
+	if (!mac->dma_user) {
+		spin_unlock_bh(&eth->page_lock);
 		return 0;
-
-	mac->dma_user = false;
+	}
+	WRITE_ONCE(mac->dma_user, false);
+	spin_unlock_bh(&eth->page_lock);
 	phylink_stop(mac->phylink);
 
 	netif_tx_disable(dev);

-- 
2.53.0

