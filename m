From: Christopher Griffin <christophergriffin05@gmail.com>
Date: Wed, 23 Dec 2026 10:11:10 -0600
Subject: [PATCH ath-next 2/2] wifi: ath12k: count frames that were given up
 as TX failed
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261223-b4-ath12k-tx-retry-failed-counters-v1-2-62da6b1a6dfe@gmail.com>
References: <20261223-b4-ath12k-tx-retry-failed-counters-v1-0-62da6b1a6dfe@gmail.com>
In-Reply-To: <20261223-b4-ath12k-tx-retry-failed-counters-v1-0-62da6b1a6dfe@gmail.com>
To: Jeff Johnson <jjohnson@kernel.org>
Cc: Sarika Sharma <sarika.sharma@oss.qualcomm.com>, 
 Baochen Qiang <baochen.qiang@oss.qualcomm.com>, 
 Vasanthakumar Thiagarajan <vasanthakumar.thiagarajan@oss.qualcomm.com>, 
 Jeff Johnson <jeff.johnson@oss.qualcomm.com>, 
 linux-wireless@vger.kernel.org, ath12k@lists.infradead.org, 
 linux-kernel@vger.kernel.org, 
 Christopher Griffin <christophergriffin05@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798042268; l=4267;
 i=christophergriffin05@gmail.com; s=20261024; h=from:subject:message-id;
 bh=+yEcinPz0bWKMFQgTEtOHhHmCYiweuZY8p0ndVqHM1I=;
 b=6rTsbvbLVPJHvt7W5nKLYGvlhhnFTglzL9SHi+3fkt1Yjhu1rbCxvEi3q/yNxgAE5cDwmlAww
 bQsh+bPU0fvBSiELERnL7mkCAlw8AfsuDv/VQMghUwKAjgjoSks4Mhv
X-Developer-Key: i=christophergriffin05@gmail.com; a=ed25519;
 pk=oa9tkTNpiGoFWdGvpDHXLSobApmsh9BfrJRJrRJAvWA=
X-Endpoint-Received: by B4 Relay for christophergriffin05@gmail.com/20261024 with auth_id=1309
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

mac80211 counts a frame as failed when the driver reports its TX status
without an ACK. ath12k does not report the status of frames that the
hardware or firmware removed from the queue, it only frees them. When a
station has left, those are nearly all of its frames, so its "tx failed"
stays near zero.

Count the frames that were released without an ACK in the driver, for
each link peer, and report that as TX failed. Frames sent with the no
ACK policy are left out.

A station left a QCN9274 AP without a deauthentication, and the AP kept
sending it pings. Before this series "tx failed" rose by 8 while about
130 frames were queued to it. Now it rose by 149 while about 120 were
queued, the rest being queued already. In downloads to a station in
range it stayed at zero.

The change and this message were written with Claude, an AI coding
assistant.

Tested-on: QCN9274 hw2.0 PCI WLAN.WBE.1.6-01243-QCAHKSWPL_SILICONZ-1

Fixes: a0b963e1da5b ("wifi: ath12k: fetch tx_retry and tx_failed from htt_ppdu_stats_user_cmpltn_common_tlv")
Signed-off-by: Christopher Griffin <christophergriffin05@gmail.com>
---
 drivers/net/wireless/ath/ath12k/dp_peer.h     |  1 +
 drivers/net/wireless/ath/ath12k/mac.c         |  4 ++++
 drivers/net/wireless/ath/ath12k/wifi7/dp_tx.c | 17 +++++++++++++++++
 3 files changed, 22 insertions(+)

diff --git a/drivers/net/wireless/ath/ath12k/dp_peer.h b/drivers/net/wireless/ath/ath12k/dp_peer.h
index 68648304b5dae..09115734996f7 100644
--- a/drivers/net/wireless/ath/ath12k/dp_peer.h
+++ b/drivers/net/wireless/ath/ath12k/dp_peer.h
@@ -115,6 +115,7 @@ struct ath12k_dp_link_peer {
 	struct ewma_avg_rssi avg_rssi;
 	struct ath12k_dp_peer_stats peer_stats;
 	u32 tx_retries;
+	u32 tx_failed;
 };
 
 void ath12k_dp_link_peer_unmap_event(struct ath12k_base *ab, u16 peer_id);
diff --git a/drivers/net/wireless/ath/ath12k/mac.c b/drivers/net/wireless/ath/ath12k/mac.c
index c8936507193da..f754dc9232e46 100644
--- a/drivers/net/wireless/ath/ath12k/mac.c
+++ b/drivers/net/wireless/ath/ath12k/mac.c
@@ -14059,7 +14059,9 @@ void ath12k_mac_op_sta_statistics(struct ieee80211_hw *hw,
 	}
 
 	sinfo->tx_retries = peer->tx_retries;
+	sinfo->tx_failed = peer->tx_failed;
 	sinfo->filled |= BIT_ULL(NL80211_STA_INFO_TX_RETRIES);
+	sinfo->filled |= BIT_ULL(NL80211_STA_INFO_TX_FAILED);
 
 	spin_unlock_bh(&dp->dp_lock);
 }
@@ -14132,7 +14134,9 @@ void ath12k_mac_op_link_sta_statistics(struct ieee80211_hw *hw,
 	link_sinfo->filled |= BIT_ULL(NL80211_STA_INFO_SIGNAL_AVG);
 
 	link_sinfo->tx_retries = peer->tx_retries;
+	link_sinfo->tx_failed = peer->tx_failed;
 	link_sinfo->filled |= BIT_ULL(NL80211_STA_INFO_TX_RETRIES);
+	link_sinfo->filled |= BIT_ULL(NL80211_STA_INFO_TX_FAILED);
 
 	/* TODO: Use real NF instead of default one. */
 	signal = peer->rssi_comb;
diff --git a/drivers/net/wireless/ath/ath12k/wifi7/dp_tx.c b/drivers/net/wireless/ath/ath12k/wifi7/dp_tx.c
index 26435d7afd397..32c65997381b8 100644
--- a/drivers/net/wireless/ath/ath12k/wifi7/dp_tx.c
+++ b/drivers/net/wireless/ath/ath12k/wifi7/dp_tx.c
@@ -743,6 +743,19 @@ static void ath12k_wifi7_dp_tx_update_txcompl(struct ath12k_pdev_dp *dp_pdev,
 	spin_unlock_bh(&dp->dp_lock);
 }
 
+static void ath12k_wifi7_dp_tx_count_failed(struct ath12k_pdev_dp *dp_pdev,
+					    u16 peer_id)
+{
+	struct ath12k_dp *dp = dp_pdev->dp;
+	struct ath12k_dp_link_peer *peer;
+
+	spin_lock_bh(&dp->dp_lock);
+	peer = ath12k_dp_link_peer_find_by_peerid(dp_pdev, peer_id);
+	if (peer)
+		peer->tx_failed++;
+	spin_unlock_bh(&dp->dp_lock);
+}
+
 static void ath12k_wifi7_dp_tx_complete_msdu(struct ath12k_pdev_dp *dp_pdev,
 					     struct ath12k_tx_desc_params *desc_params,
 					     struct hal_tx_status *ts,
@@ -807,6 +820,10 @@ static void ath12k_wifi7_dp_tx_complete_msdu(struct ath12k_pdev_dp *dp_pdev,
 	/* skip tx rate update from ieee80211_status*/
 	info->status.rates[0].idx = -1;
 
+	if (ts->status != HAL_WBM_TQM_REL_REASON_FRAME_ACKED &&
+	    !(info->flags & IEEE80211_TX_CTL_NO_ACK))
+		ath12k_wifi7_dp_tx_count_failed(dp_pdev, ts->peer_id);
+
 	switch (ts->status) {
 	case HAL_WBM_TQM_REL_REASON_FRAME_ACKED:
 		if (!(info->flags & IEEE80211_TX_CTL_NO_ACK)) {

-- 
2.43.0

