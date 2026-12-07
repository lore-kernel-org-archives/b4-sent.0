From: Christopher Griffin <christophergriffin05@gmail.com>
Date: Mon, 07 Dec 2026 15:35:56 -0600
Subject: [PATCH ath-next] wifi: ath12k: hold a freed REO queue buffer for a
 few seconds
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261207-b235-reoq-v1-1-464bd0e2ff6a@gmail.com>
X-B4-Tracking: v=1; b=H4sIALsmF2sC/yWMzQ6CMBAGX4V8ZzdZWqmRVzEe+NnCeijSVkNCe
 HerHiczmR1JokpCW+2I8takSyhQnyoMcxcmIR0Lw7BxteEz9cY2FGVZ6WLZjZ6d9XxF6Z9RvG6
 /1w1dninIlnH/m/TqHzLk7wrH8QHI1W+9dwAAAA==
X-Change-ID: 20261204-b235-reoq-7306df063f09
To: Jeff Johnson <jjohnson@kernel.org>
Cc: Baochen Qiang <baochen.qiang@oss.qualcomm.com>, 
 Vasanthakumar Thiagarajan <vasanthakumar.thiagarajan@oss.qualcomm.com>, 
 Jeff Johnson <jeff.johnson@oss.qualcomm.com>, 
 linux-wireless@vger.kernel.org, ath12k@lists.infradead.org, 
 linux-kernel@vger.kernel.org, 
 Christopher Griffin <christophergriffin05@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796679356; l=13218;
 i=christophergriffin05@gmail.com; s=20261024; h=from:subject:message-id;
 bh=aeZFWaPMBenYZJpcNNUsfiCb5GzAVPm3HcsDH0TxuJw=;
 b=VBuWmy57nvW3PfOK2Z4d+BAH++6Atf5MSB7BEbN6HWjEMrs41v68KEEWmIb+R75HI8yg/n06h
 Gf4pZcPf2zyDTiD7CGfwkU67e8NtxuS3aGwtXrvRbzbd7ay7D5wIGRN
X-Developer-Key: i=christophergriffin05@gmail.com; a=ed25519;
 pk=oa9tkTNpiGoFWdGvpDHXLSobApmsh9BfrJRJrRJAvWA=
X-Endpoint-Received: by B4 Relay for christophergriffin05@gmail.com/20261024 with auth_id=1309
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When a peer goes away, ath12k flushes each rx TID's queue descriptor
out of the REO cache and frees the buffer from the flush status
callback. On a QCN9224 AP (IPQ9574, 6 GHz) with a client that leaves
and joins again every 8 to 13 seconds under TCP load, slab poisoning
reports a freed kmalloc-2k object overwritten with 768 bytes (offsets
0x100 to 0x3ff, the extension descriptors) of a REO queue descriptor,
up to 1.4 seconds after the buffer was freed, about once every 26
client cycles. Without poisoning the same writes surface as freelist
corruption and an Oops in whatever allocated the object next (a packet
socket, an iperf3 skb). The FLUSH_CACHE status was SUCCESS every time,
and a second flush of the tail of the buffer is rejected by the
hardware (status 2 for every QoS TID).

Do not hand the buffer back in the status callback. Put it on a list
and free it from a delayed work five seconds later; the list is drained
when the REO command lists are cleaned up. The hold time is empirical:
why the hardware writes after a successful flush is not known.

While there, make the callback honour the status. It printed a warning
and freed the buffer anyway; free only on SUCCESS or DRAIN, otherwise
queue the flush again, and after a few failed tries keep the buffer.

dp_peer->reoq_bufs[tid] also kept the address of the freed buffer,
because only the rx_tid copy was cleared, so a later
ath12k_wifi7_dp_rx_assign_reoq() could hand it to the hardware again.
Clear it when the TID delete is queued, and when the update element of
ath12k_dp_rx_peer_tid_setup() cannot be allocated.

With slub_debug=FZPU on an Arista C-460, the unchanged driver reported
poison after 9 minutes of this test. With this change 166 client
cycles (65 minutes) ran with no report, Oops or warning.

The change and this message were written with Claude, an AI coding
assistant.

Tested-on: QCN9224 hw2.0 PCI WLAN.WBE.1.6-01243
Signed-off-by: Christopher Griffin <christophergriffin05@gmail.com>
---
Found on an Arista C-460 AP (IPQ9574, three QCN9224) running OpenWrt
with Linux 6.18 and ath12k from backports 7.2, where the same change
runs. On ath-next it applies with line offsets and is compile-tested
only.

Test: RAM boot with slub_debug=FZPU, a 6 GHz AP, one client removed by
hostapd every 8 to 13 seconds and rejoining, iperf3 in both directions
through the AP (about 25 s per cycle):

- unchanged driver: "Poison overwritten" after 9 minutes, then about
  once every 26 cycles, always a freed kmalloc-2k object written at
  offsets 0x100 to 0x3ff, up to 1.4 s after the free; the flush status
  was SUCCESS. Without slub debugging the same writes ended in Oopses
  in unrelated allocators;
- with the five second hold alone: no report in 117 cycles;
- with this patch: no report, Oops or warning in 166 cycles (65 min).

Not understood: why the hardware writes into the descriptor after a
successful flush. Offsets 0x100 to 0x3ff lie in the extension
descriptors of the queue. A flush of the tail (offset 0x400, length
1 KB) is rejected with status 2 on every QoS TID, so it is not a way
to cover them. The hold time is empirical.

Questions for Qualcomm: is there a flush flag or sequence that also
covers the extension descriptors of a queue with a block ack window
above 256 (0x600 bytes in total)? Is the write-back after a confirmed
flush known?
---
 drivers/net/wireless/ath/ath12k/dp.c          |   3 +
 drivers/net/wireless/ath/ath12k/dp.h          |   4 +
 drivers/net/wireless/ath/ath12k/dp_rx.c       | 115 ++++++++++++++++++++++++--
 drivers/net/wireless/ath/ath12k/dp_rx.h       |  13 +++
 drivers/net/wireless/ath/ath12k/wifi7/dp_rx.c |   8 ++
 5 files changed, 138 insertions(+), 5 deletions(-)

diff --git a/drivers/net/wireless/ath/ath12k/dp.c b/drivers/net/wireless/ath/ath12k/dp.c
index d49576d29da9a..09fa9c140d2dd 100644
--- a/drivers/net/wireless/ath/ath12k/dp.c
+++ b/drivers/net/wireless/ath/ath12k/dp.c
@@ -1536,6 +1536,9 @@ static int ath12k_dp_setup(struct ath12k_base *ab)
 	INIT_LIST_HEAD(&dp->reo_cmd_update_rx_queue_list);
 	spin_lock_init(&dp->reo_cmd_lock);
 	spin_lock_init(&dp->reo_rxq_flush_lock);
+	INIT_LIST_HEAD(&dp->reo_free_list);
+	spin_lock_init(&dp->reo_free_lock);
+	INIT_DELAYED_WORK(&dp->reo_free_work, ath12k_dp_rx_reoq_free_work);
 
 	spin_lock_init(&dp->dp_lock);
 	INIT_LIST_HEAD(&dp->peers);
diff --git a/drivers/net/wireless/ath/ath12k/dp.h b/drivers/net/wireless/ath/ath12k/dp.h
index 82724b87733a8..0024c588d393b 100644
--- a/drivers/net/wireless/ath/ath12k/dp.h
+++ b/drivers/net/wireless/ath/ath12k/dp.h
@@ -480,6 +480,10 @@ struct ath12k_dp {
 	 * - reo_cmd_list
 	 */
 	spinlock_t reo_cmd_lock;
+	struct list_head reo_free_list;
+	/* protects access to reo_free_list */
+	spinlock_t reo_free_lock;
+	struct delayed_work reo_free_work;
 	struct ath12k_hp_update_timer reo_cmd_timer;
 	struct ath12k_hp_update_timer tx_ring_timer[DP_TCL_NUM_RING_MAX];
 	struct ath12k_spt_info *spt_info;
diff --git a/drivers/net/wireless/ath/ath12k/dp_rx.c b/drivers/net/wireless/ath/ath12k/dp_rx.c
index 52838ade1b1d5..bb4262d8b837d 100644
--- a/drivers/net/wireless/ath/ath12k/dp_rx.c
+++ b/drivers/net/wireless/ath/ath12k/dp_rx.c
@@ -360,6 +360,7 @@ void ath12k_dp_init_rx_tid_rxq(struct ath12k_dp_rx_tid_rxq *rx_tid_rxq,
 {
 	rx_tid_rxq->tid = rx_tid->tid;
 	rx_tid_rxq->active = active;
+	rx_tid_rxq->flush_tries = 0;
 	rx_tid_rxq->qbuf = rx_tid->qbuf;
 }
 EXPORT_SYMBOL(ath12k_dp_init_rx_tid_rxq);
@@ -375,12 +376,82 @@ static void ath12k_dp_rx_tid_cleanup(struct ath12k_base *ab,
 	}
 }
 
+/* Free the REO queue buffers that were held back after their flush. */
+void ath12k_dp_rx_reoq_free_work(struct work_struct *work)
+{
+	struct ath12k_dp *dp = container_of(to_delayed_work(work),
+					    struct ath12k_dp, reo_free_work);
+	struct ath12k_dp_rx_reoq_grave *g, *tmp;
+	unsigned long hold = msecs_to_jiffies(ATH12K_DP_RX_REO_BUF_HOLD_MS);
+	LIST_HEAD(ripe);
+
+	spin_lock_bh(&dp->reo_free_lock);
+	list_for_each_entry_safe(g, tmp, &dp->reo_free_list, list) {
+		if (time_before(jiffies, g->ts + hold))
+			break;
+		list_move_tail(&g->list, &ripe);
+	}
+	if (!list_empty(&dp->reo_free_list)) {
+		g = list_first_entry(&dp->reo_free_list, typeof(*g), list);
+		schedule_delayed_work(&dp->reo_free_work,
+				      max_t(long, 1, g->ts + hold - jiffies));
+	}
+	spin_unlock_bh(&dp->reo_free_lock);
+
+	list_for_each_entry_safe(g, tmp, &ripe, list) {
+		list_del(&g->list);
+		ath12k_dp_rx_tid_cleanup(dp->ab, &g->qbuf);
+		kfree(g);
+	}
+}
+
+/* The hardware reported the flush of this queue as done, but it was seen
+ * writing into the descriptor after the driver freed it (up to a second
+ * later), corrupting whatever had been allocated in its place. Keep the
+ * buffer a few seconds before it goes back to the allocator.
+ */
+static void ath12k_dp_rx_reoq_release(struct ath12k_dp *dp,
+				      struct ath12k_reoq_buf *qbuf)
+{
+	struct ath12k_dp_rx_reoq_grave *g;
+
+	if (!qbuf->vaddr)
+		return;
+
+	g = kzalloc_obj(*g, GFP_ATOMIC);
+	if (!g) {
+		ath12k_dp_rx_tid_cleanup(dp->ab, qbuf);
+		return;
+	}
+
+	g->ts = jiffies;
+	g->qbuf = *qbuf;
+	qbuf->vaddr = NULL;
+
+	spin_lock_bh(&dp->reo_free_lock);
+	list_add_tail(&g->list, &dp->reo_free_list);
+	if (!delayed_work_pending(&dp->reo_free_work))
+		schedule_delayed_work(&dp->reo_free_work,
+				      msecs_to_jiffies(ATH12K_DP_RX_REO_BUF_HOLD_MS));
+	spin_unlock_bh(&dp->reo_free_lock);
+}
+
 void ath12k_dp_rx_reo_cmd_list_cleanup(struct ath12k_base *ab)
 {
 	struct ath12k_dp *dp = ath12k_ab_to_dp(ab);
 	struct ath12k_dp_rx_reo_cmd *cmd, *tmp;
 	struct ath12k_dp_rx_reo_cache_flush_elem *cmd_cache, *tmp_cache;
 	struct dp_reo_update_rx_queue_elem *cmd_queue, *tmp_queue;
+	struct ath12k_dp_rx_reoq_grave *grave, *tmp_grave;
+
+	cancel_delayed_work_sync(&dp->reo_free_work);
+	spin_lock_bh(&dp->reo_free_lock);
+	list_for_each_entry_safe(grave, tmp_grave, &dp->reo_free_list, list) {
+		list_del(&grave->list);
+		ath12k_dp_rx_tid_cleanup(ab, &grave->qbuf);
+		kfree(grave);
+	}
+	spin_unlock_bh(&dp->reo_free_lock);
 
 	spin_lock_bh(&dp->reo_rxq_flush_lock);
 	list_for_each_entry_safe(cmd_queue, tmp_queue, &dp->reo_cmd_update_rx_queue_list,
@@ -411,12 +482,43 @@ void ath12k_dp_reo_cmd_free(struct ath12k_dp *dp, void *ctx,
 			    enum hal_reo_cmd_status status)
 {
 	struct ath12k_dp_rx_tid_rxq *rx_tid = ctx;
+	struct ath12k_dp_rx_reo_cache_flush_elem *elem;
 
-	if (status != HAL_REO_CMD_SUCCESS)
-		ath12k_warn(dp->ab, "failed to flush rx tid hw desc, tid %d status %d\n",
-			    rx_tid->tid, status);
+	/* DRAIN: the command ring was drained (reset), nothing is cached any more. */
+	if (status == HAL_REO_CMD_SUCCESS || status == HAL_REO_CMD_DRAIN) {
+		ath12k_dp_rx_reoq_release(dp, &rx_tid->qbuf);
+		return;
+	}
+
+	ath12k_warn(dp->ab, "failed to flush rx tid hw desc, tid %d status %d\n",
+		    rx_tid->tid, status);
+
+	/* The hardware did not confirm the flush, so it may still hold dirty
+	 * lines of this queue descriptor in its cache and write them back after
+	 * the memory is reused. Never free the buffer here: queue another flush
+	 * and, if that keeps failing or cannot be queued, keep the buffer.
+	 */
+	if (rx_tid->flush_tries >= ATH12K_DP_RX_REO_FLUSH_MAX_TRIES)
+		goto keep;
+
+	elem = kzalloc_obj(*elem, GFP_ATOMIC);
+	if (!elem)
+		goto keep;
+
+	elem->ts = jiffies;
+	memcpy(&elem->data, rx_tid, sizeof(*rx_tid));
+	elem->data.flush_tries++;
+
+	spin_lock_bh(&dp->reo_rxq_flush_lock);
+	list_add_tail(&elem->list, &dp->reo_cmd_cache_flush_list);
+	dp->reo_cmd_cache_flush_count++;
+	spin_unlock_bh(&dp->reo_rxq_flush_lock);
+
+	return;
 
-	ath12k_dp_rx_tid_cleanup(dp->ab, &rx_tid->qbuf);
+keep:
+	ath12k_warn(dp->ab, "keeping rx tid %d hw desc, the flush was not confirmed\n",
+		    rx_tid->tid);
 }
 EXPORT_SYMBOL(ath12k_dp_reo_cmd_free);
 
@@ -511,7 +613,7 @@ void ath12k_dp_rx_tid_del_func(struct ath12k_dp *dp, void *ctx,
 
 	return;
 free_desc:
-	ath12k_dp_rx_tid_cleanup(ab, &rx_tid->qbuf);
+	ath12k_dp_rx_reoq_release(dp, &rx_tid->qbuf);
 }
 EXPORT_SYMBOL(ath12k_dp_rx_tid_del_func);
 
@@ -684,6 +786,9 @@ int ath12k_dp_rx_peer_tid_setup(struct ath12k *ar, const u8 *peer_mac, int vdev_
 	if (ret) {
 		ath12k_warn(ab, "failed to alloc update_rxq_list for rx tid %u\n", tid);
 		ath12k_dp_rx_tid_cleanup(ab, &rx_tid->qbuf);
+		peer->rx_tid_active_bitmask &= ~(1 << tid);
+		memset(&peer->dp_peer->reoq_bufs[tid], 0,
+		       sizeof(peer->dp_peer->reoq_bufs[tid]));
 		spin_unlock_bh(&dp->dp_lock);
 		return ret;
 	}
diff --git a/drivers/net/wireless/ath/ath12k/dp_rx.h b/drivers/net/wireless/ath/ath12k/dp_rx.h
index a78efa1d95699..05452309d3a66 100644
--- a/drivers/net/wireless/ath/ath12k/dp_rx.h
+++ b/drivers/net/wireless/ath/ath12k/dp_rx.h
@@ -38,6 +38,16 @@ struct ath12k_dp_rx_tid {
 struct ath12k_dp_rx_tid_rxq {
 	u8 tid;
 	bool active;
+	u8 flush_tries;
+	struct ath12k_reoq_buf qbuf;
+};
+
+/* A REO queue buffer whose flush the hardware confirmed, kept until the
+ * hardware is surely done with it.
+ */
+struct ath12k_dp_rx_reoq_grave {
+	struct list_head list;
+	unsigned long ts;
 	struct ath12k_reoq_buf qbuf;
 };
 
@@ -67,6 +77,8 @@ struct ath12k_dp_rx_reo_cmd {
 
 #define ATH12K_DP_RX_REO_DESC_FREE_THRES  64
 #define ATH12K_DP_RX_REO_DESC_FREE_TIMEOUT_MS 1000
+#define ATH12K_DP_RX_REO_FLUSH_MAX_TRIES 4
+#define ATH12K_DP_RX_REO_BUF_HOLD_MS 5000
 
 enum ath12k_dp_rx_decap_type {
 	DP_RX_DECAP_TYPE_RAW,
@@ -258,6 +270,7 @@ void ath12k_dp_rx_h_ppdu(struct ath12k_pdev_dp *dp_pdev,
 			 struct hal_rx_desc_data *rx_info);
 struct sk_buff *ath12k_dp_rx_get_msdu_last_buf(struct sk_buff_head *msdu_list,
 					       struct sk_buff *first);
+void ath12k_dp_rx_reoq_free_work(struct work_struct *work);
 void ath12k_dp_reo_cmd_free(struct ath12k_dp *dp, void *ctx,
 			    enum hal_reo_cmd_status status);
 void ath12k_dp_rx_tid_del_func(struct ath12k_dp *dp, void *ctx,
diff --git a/drivers/net/wireless/ath/ath12k/wifi7/dp_rx.c b/drivers/net/wireless/ath/ath12k/wifi7/dp_rx.c
index 473887ed4bb1c..6903ea988ad53 100644
--- a/drivers/net/wireless/ath/ath12k/wifi7/dp_rx.c
+++ b/drivers/net/wireless/ath/ath12k/wifi7/dp_rx.c
@@ -127,6 +127,14 @@ void ath12k_wifi7_dp_rx_peer_tid_delete(struct ath12k_base *ab,
 
 	ath12k_dp_mark_tid_as_inactive(dp, peer->peer_id, tid);
 	ath12k_dp_rx_process_reo_cmd_update_rx_queue_list(dp);
+
+	/* The buffer now belongs to the delete and flush chain, which frees
+	 * it through its own copies. Forget the dp_peer's pointer, or a later
+	 * ath12k_wifi7_dp_rx_assign_reoq() would reuse the freed buffer.
+	 */
+	if (peer->dp_peer)
+		memset(&peer->dp_peer->reoq_bufs[tid], 0,
+		       sizeof(peer->dp_peer->reoq_bufs[tid]));
 }
 
 int ath12k_wifi7_dp_rx_link_desc_return(struct ath12k_dp *dp,

---
base-commit: 5a8133e555325daad4cb4638887a5dc55e9e7ed8
change-id: 20261204-b235-reoq-7306df063f09

Best regards,
--  
Christopher Griffin <christophergriffin05@gmail.com>

