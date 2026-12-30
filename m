From: Anh Nguyen Hoang <anhnh.4work@gmail.com>
Date: Wed, 30 Dec 2026 15:43:55 +0700
Subject: [PATCH ath-current] wifi: ath12k: Add P2P NoA attribute to probe
 responses, not data frames
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261230-kbug-l1972-v1-1-61d9dc39210f@gmail.com>
X-B4-Tracking: v=1; b=H4sIAErENGsC/yWMQQqDMBAAvyJ77oJJsUG/UnpY46rbllg2SSmIf
 2/U4zDMrBBZhSN01QrKX4myhALmUoGfKUyMMhQGW9ubsdcaX32e8G1aZ3FoPDVMxK1zUIKP8ii
 /Y3YHSjP6rMohweOUMfdP9mnfwbb9AQ6Ejb57AAAA
X-Change-ID: 20261230-kbug-l1972-d5ca5eaae977
To: Jeff Johnson <jjohnson@kernel.org>
Cc: Kang Yang <quic_kangyang@quicinc.com>, Kalle Valo <kvalo@kernel.org>, 
 linux-wireless@vger.kernel.org, ath12k@lists.infradead.org, 
 Anh Nguyen Hoang <anhnh.4work@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798620234; l=2862;
 i=anhnh.4work@gmail.com; s=20261210; h=from:subject:message-id;
 bh=gxknxtCbgP234DCNIEpA7Z65KuBJSUtM23KtHtnabXg=;
 b=HLVHMghuakdKNNg0I2gMfkI+a0Pj5CIVCLgmt9zR6GKuoZ3GZjHAFUWFc2hOvoHdWtntJa+KV
 ZtN4cQsLfqfBCsoBKWPypnCSbibOJEe0XrWQaIjFZsUH0oEA/CIx5cL
X-Developer-Key: i=anhnh.4work@gmail.com; a=ed25519;
 pk=qep3A1lIz9kbrRbJzMKJBUqwrN9O7QoQUSno6aVko3g=
X-Endpoint-Received: by B4 Relay for anhnh.4work@gmail.com/20261210 with auth_id=1820
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

ath12k_wifi7_mac_op_tx() returns after queueing a management frame, so
the probe responses of a P2P GO never get the NoA attribute. With an
active NoA schedule, the attribute is instead appended to Ethernet
frames whose destination address starts with 0x50-0x53, as is_prb_rsp is
read from the MAC address.

Add the attribute in the management branch, before the frame is queued.

Found by a static analysis tool.

Fixes: 9411eecb60cb ("wifi: ath12k: implement handling of P2P NoA event")
Signed-off-by: Anh Nguyen Hoang <anhnh.4work@gmail.com>
---
Tested in QEMU with simulated firmware, not ath12k hardware or firmware.
Please confirm firmware does not already add NoA to probe responses from
the host. As before, noa_data is not cleared on a GO restart on the same
interface, so without a new NoA event they could carry the old schedule.

This patch was drafted with AI assistance (Claude, claude-opus-5-6).

Testing:
- Compile-tested on x86_64 (allmodconfig, W=1):
  drivers/net/wireless/ath/ath12k/wifi7/hw.o; no new warnings.
- checkpatch.pl --strict: no errors or warnings.
---
 drivers/net/wireless/ath/ath12k/wifi7/hw.c | 11 ++++++-----
 1 file changed, 6 insertions(+), 5 deletions(-)

diff --git a/drivers/net/wireless/ath/ath12k/wifi7/hw.c b/drivers/net/wireless/ath/ath12k/wifi7/hw.c
index b1c17cc197df..00eac70454ea 100644
--- a/drivers/net/wireless/ath/ath12k/wifi7/hw.c
+++ b/drivers/net/wireless/ath/ath12k/wifi7/hw.c
@@ -986,7 +986,6 @@ static void ath12k_wifi7_mac_op_tx(struct ieee80211_hw *hw,
 	 * set this in the common mac op tx function.
 	 */
 	skb_cb->ar = ar;
-	is_prb_rsp = ieee80211_is_probe_resp(hdr->frame_control);
 
 	if (info_flags & IEEE80211_TX_CTL_HW_80211_ENCAP) {
 		eth = (struct ethhdr *)skb->data;
@@ -997,6 +996,12 @@ static void ath12k_wifi7_mac_op_tx(struct ieee80211_hw *hw,
 		if (sta && sta->mlo)
 			skb_cb->flags |= ATH12K_SKB_MLO_STA;
 
+		is_prb_rsp = ieee80211_is_probe_resp(hdr->frame_control);
+
+		/* This is case only for P2P_GO */
+		if (vif->type == NL80211_IFTYPE_AP && vif->p2p)
+			ath12k_mac_add_p2p_noa_ie(ar, vif, skb, is_prb_rsp);
+
 		ret = ath12k_mac_mgmt_tx(ar, skb, is_prb_rsp);
 		if (ret) {
 			ath12k_warn(ar->ab, "failed to queue management frame %d\n",
@@ -1015,10 +1020,6 @@ static void ath12k_wifi7_mac_op_tx(struct ieee80211_hw *hw,
 			arsta = rcu_dereference(ahsta->link[link_id]);
 	}
 
-	/* This is case only for P2P_GO */
-	if (vif->type == NL80211_IFTYPE_AP && vif->p2p)
-		ath12k_mac_add_p2p_noa_ie(ar, vif, skb, is_prb_rsp);
-
 	dp_pdev = ath12k_dp_to_pdev_dp(ar->ab->dp, ar->pdev_idx);
 	if (!dp_pdev) {
 		ieee80211_free_txskb(hw, skb);

---
base-commit: 08d0d57c8b4e3bb880f959d2ef94c67d4cce8a40
change-id: 20261230-kbug-l1972-d5ca5eaae977

Best regards,
--  
Anh Nguyen Hoang <anhnh.4work@gmail.com>

