From: Sebastian LUCAS <gomme600@gmail.com>
Date: Tue, 08 Dec 2026 16:41:33 +0100
Subject: [PATCH wireless-next 6/7] wifi: mwifiex: fix host MLME STA
 disconnect handling
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261208-mwifiex-host-mlme-fixes-v1-6-ed6d16639549@gmail.com>
References: <20261208-mwifiex-host-mlme-fixes-v1-0-ed6d16639549@gmail.com>
In-Reply-To: <20261208-mwifiex-host-mlme-fixes-v1-0-ed6d16639549@gmail.com>
To: Brian Norris <briannorris@chromium.org>, 
 Francesco Dolcini <francesco@dolcini.it>
Cc: David Lin <yu-hao.lin@nxp.com>, linux-wireless@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Sebastian LUCAS <sebastian.lucas@actia.fr>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796744525; l=9215;
 i=gomme600@gmail.com; s=b4web; h=from:subject:message-id;
 bh=KPHU1xxDap4d13psYDFWgFlYgVL5hh0Ak+4Zum38T/Q=;
 b=asdo0k+IF+U4xvdzCRieRiP0JUDFUBTvXumppKPJ2jTbseWaUeNEtuZGM6eUn5mLTuhXh+JwD
 H0271V2Pg6VAlyc9ROhIeWSb3oapdV5y29NQqyGWX7u6J4s2hnx/jLW
X-Developer-Key: i=gomme600@gmail.com; a=ed25519;
 pk=/HiazxZc9wDoTxBDZT9YkSdrk6MXUAFD28cKiEMk0Po=
X-Endpoint-Received: by B4 Relay for gomme600@gmail.com/b4web with auth_id=1801
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Sebastian LUCAS <sebastian.lucas@actia.fr>

With host MLME enabled, the STA side has two issues when the AP
deauthenticates or disassociates the station:

- Received auth/deauth/disassoc frames are passed to
  cfg80211_rx_mlme_mgmt() directly from the rx path, i.e. from
  mwifiex_main_process(). cfg80211 then calls back into the driver,
  which issues synchronous firmware commands (e.g. to delete the keys).
  Those commands can only be sent by mwifiex_main_process() itself, so
  they time out after 12 seconds each and the disconnection is stalled.

- On EVENT_LINK_LOST / deauth / disassoc events, the host MLME path
  only uses the adapter wide priv_link_lost / host_mlme_link_lost
  state from the host MLME work, which can be lost or applied to the
  wrong interface, and reports WLAN_REASON_DEAUTH_LEAVING instead of
  the reason code received from the firmware.

Queue the frames destined to cfg80211_rx_mlme_mgmt() on a new
host_mlme_rx_q and deliver them from the host MLME work, under the
wiphy lock. Frames for a link that has been torn down in the meantime
are dropped. AP initiated disconnections now go through
mwifiex_reset_connect_state() and are reported to cfg80211 as a deauth
frame with the received reason code, since cfg80211_disconnected() is
not handled by wpa_supplicant when the driver uses host MLME
(auth/assoc). This makes priv_link_lost and host_mlme_link_lost unused,
so remove them.

Fixes: 36995892c271 ("wifi: mwifiex: add host mlme for client mode")
Signed-off-by: Sebastian LUCAS <sebastian.lucas@actia.fr>
---
 drivers/net/wireless/marvell/mwifiex/init.c      |  3 +-
 drivers/net/wireless/marvell/mwifiex/main.c      | 39 +++++++++++++++++-------
 drivers/net/wireless/marvell/mwifiex/main.h      |  3 +-
 drivers/net/wireless/marvell/mwifiex/sta_event.c | 14 ++-------
 drivers/net/wireless/marvell/mwifiex/util.c      | 33 ++++++++++++++++----
 5 files changed, 60 insertions(+), 32 deletions(-)

diff --git a/drivers/net/wireless/marvell/mwifiex/init.c b/drivers/net/wireless/marvell/mwifiex/init.c
index e8a5f9b75..929e9e73b 100644
--- a/drivers/net/wireless/marvell/mwifiex/init.c
+++ b/drivers/net/wireless/marvell/mwifiex/init.c
@@ -225,8 +225,6 @@ static void mwifiex_init_adapter(struct mwifiex_adapter *adapter)
 	adapter->event_received = false;
 	adapter->data_received = false;
 	adapter->assoc_resp_received = false;
-	adapter->priv_link_lost = NULL;
-	adapter->host_mlme_link_lost = false;
 
 	clear_bit(MWIFIEX_SURPRISE_REMOVED, &adapter->work_flags);
 
@@ -446,6 +444,7 @@ int mwifiex_init_lock_list(struct mwifiex_adapter *adapter)
 
 	skb_queue_head_init(&adapter->rx_data_q);
 	skb_queue_head_init(&adapter->tx_data_q);
+	skb_queue_head_init(&adapter->host_mlme_rx_q);
 
 	for (i = 0; i < adapter->priv_num; ++i) {
 		INIT_LIST_HEAD(&adapter->bss_prio_tbl[i].bss_prio_head);
diff --git a/drivers/net/wireless/marvell/mwifiex/main.c b/drivers/net/wireless/marvell/mwifiex/main.c
index 9de2a59d9..4be36fb22 100644
--- a/drivers/net/wireless/marvell/mwifiex/main.c
+++ b/drivers/net/wireless/marvell/mwifiex/main.c
@@ -550,6 +550,8 @@ static void mwifiex_terminate_workqueue(struct mwifiex_adapter *adapter)
 
 	if (host_mlme_workqueue)
 		destroy_workqueue(host_mlme_workqueue);
+
+	skb_queue_purge(&adapter->host_mlme_rx_q);
 }
 
 /*
@@ -1400,26 +1402,41 @@ static void mwifiex_host_mlme_work_queue(struct work_struct *work)
 {
 	struct mwifiex_adapter *adapter =
 		container_of(work, struct mwifiex_adapter, host_mlme_work);
+	struct mwifiex_private *priv;
+	struct ieee80211_mgmt *mgmt;
+	struct mwifiex_rxinfo *rx_info;
+	struct sk_buff *skb;
 
 	if (test_bit(MWIFIEX_SURPRISE_REMOVED, &adapter->work_flags))
 		return;
 
-	/* Check for host mlme disconnection */
-	if (adapter->host_mlme_link_lost) {
-		if (adapter->priv_link_lost) {
-			mwifiex_reset_connect_state(adapter->priv_link_lost,
-						    WLAN_REASON_DEAUTH_LEAVING,
-						    true);
-			adapter->priv_link_lost = NULL;
-		}
-		adapter->host_mlme_link_lost = false;
-	}
-
 	/* Check for host mlme Assoc Resp */
 	if (adapter->assoc_resp_received) {
 		mwifiex_process_assoc_resp(adapter);
 		adapter->assoc_resp_received = false;
 	}
+
+	skb = skb_dequeue(&adapter->host_mlme_rx_q);
+	while (skb) {
+		rx_info = MWIFIEX_SKB_RXCB(skb);
+		priv = mwifiex_get_priv_by_id(adapter, rx_info->bss_num,
+					      rx_info->bss_type);
+		mgmt = (struct ieee80211_mgmt *)skb->data;
+		if (priv && priv->netdev) {
+			wiphy_lock(priv->wdev.wiphy);
+			/* The link may have been torn down since rx */
+			if (ieee80211_is_auth(mgmt->frame_control) ||
+			    (priv->wdev.connected &&
+			     ether_addr_equal(priv->wdev.u.client.connected_addr,
+					      mgmt->bssid))) {
+				cfg80211_rx_mlme_mgmt(priv->netdev, skb->data,
+						      skb->len);
+			}
+			wiphy_unlock(priv->wdev.wiphy);
+		}
+		dev_kfree_skb_any(skb);
+		skb = skb_dequeue(&adapter->host_mlme_rx_q);
+	}
 }
 
 /*
diff --git a/drivers/net/wireless/marvell/mwifiex/main.h b/drivers/net/wireless/marvell/mwifiex/main.h
index 451439f41..a42552534 100644
--- a/drivers/net/wireless/marvell/mwifiex/main.h
+++ b/drivers/net/wireless/marvell/mwifiex/main.h
@@ -877,6 +877,7 @@ struct mwifiex_adapter {
 	struct work_struct rx_work;
 	struct workqueue_struct *host_mlme_workqueue;
 	struct work_struct host_mlme_work;
+	struct sk_buff_head host_mlme_rx_q;
 	bool rx_work_enabled;
 	bool rx_processing;
 	bool delay_main_work;
@@ -909,8 +910,6 @@ struct mwifiex_adapter {
 	u8 event_received;
 	u8 data_received;
 	u8 assoc_resp_received;
-	struct mwifiex_private *priv_link_lost;
-	u8 host_mlme_link_lost;
 	u16 seq_num;
 	struct cmd_ctrl_node *cmd_pool;
 	struct cmd_ctrl_node *curr_cmd;
diff --git a/drivers/net/wireless/marvell/mwifiex/sta_event.c b/drivers/net/wireless/marvell/mwifiex/sta_event.c
index 0c311688a..ab9f5a97d 100644
--- a/drivers/net/wireless/marvell/mwifiex/sta_event.c
+++ b/drivers/net/wireless/marvell/mwifiex/sta_event.c
@@ -222,9 +222,8 @@ void mwifiex_reset_connect_state(struct mwifiex_private *priv, u16 reason_code,
 		    priv->cfg_bssid, reason_code);
 	if (priv->bss_mode == NL80211_IFTYPE_STATION ||
 	    priv->bss_mode == NL80211_IFTYPE_P2P_CLIENT) {
-		if (adapter->host_mlme_enabled && adapter->host_mlme_link_lost)
-			mwifiex_host_mlme_disconnect(adapter->priv_link_lost,
-						     reason_code, NULL);
+		if (adapter->host_mlme_enabled && from_ap)
+			mwifiex_host_mlme_disconnect(priv, reason_code, NULL);
 		else
 			cfg80211_disconnected(priv->netdev, reason_code, NULL,
 					      0, !from_ap, GFP_KERNEL);
@@ -750,14 +749,7 @@ int mwifiex_process_sta_event(struct mwifiex_private *priv)
 		if (priv->media_connected) {
 			reason_code =
 				get_unaligned_le16(adapter->event_body);
-			if (adapter->host_mlme_enabled) {
-				adapter->priv_link_lost = priv;
-				adapter->host_mlme_link_lost = true;
-				mwifiex_queue_host_mlme_work(adapter);
-			} else {
-				mwifiex_reset_connect_state(priv, reason_code,
-							    true);
-			}
+			mwifiex_reset_connect_state(priv, reason_code, true);
 		}
 		break;
 
diff --git a/drivers/net/wireless/marvell/mwifiex/util.c b/drivers/net/wireless/marvell/mwifiex/util.c
index 71305efb7..b3258c281 100644
--- a/drivers/net/wireless/marvell/mwifiex/util.c
+++ b/drivers/net/wireless/marvell/mwifiex/util.c
@@ -359,6 +359,31 @@ mwifiex_parse_mgmt_packet(struct mwifiex_private *priv, u8 *payload, u16 len,
 	return 0;
 }
 
+/*
+ * cfg80211 handles auth/deauth/disassoc frames by issuing synchronous
+ * firmware commands (e.g. key deletion), which only mwifiex_main_process()
+ * can send. Hand STA frames over to the host mlme work instead.
+ */
+static void mwifiex_queue_host_mlme_rx(struct mwifiex_private *priv,
+				       const u8 *buf, u16 len)
+{
+	struct mwifiex_rxinfo *rx_info;
+	struct sk_buff *skb;
+
+	skb = dev_alloc_skb(len);
+	if (!skb)
+		return;
+
+	skb_put_data(skb, buf, len);
+	rx_info = MWIFIEX_SKB_RXCB(skb);
+	memset(rx_info, 0, sizeof(*rx_info));
+	rx_info->bss_num = priv->bss_num;
+	rx_info->bss_type = priv->bss_type;
+
+	skb_queue_tail(&priv->adapter->host_mlme_rx_q, skb);
+	mwifiex_queue_host_mlme_work(priv->adapter);
+}
+
 /* This function sends deauth packet to the kernel. */
 void mwifiex_host_mlme_disconnect(struct mwifiex_private *priv,
 				  u16 reason_code, u8 *sa)
@@ -387,9 +412,7 @@ void mwifiex_host_mlme_disconnect(struct mwifiex_private *priv,
 	}
 
 	if (GET_BSS_ROLE(priv) != MWIFIEX_BSS_ROLE_UAP) {
-		wiphy_lock(priv->wdev.wiphy);
-		cfg80211_rx_mlme_mgmt(priv->netdev, frame_buf, 26);
-		wiphy_unlock(priv->wdev.wiphy);
+		mwifiex_queue_host_mlme_rx(priv, frame_buf, 26);
 	} else {
 		cfg80211_rx_mgmt(&priv->wdev,
 				 priv->bss_chandef.chan->center_freq,
@@ -484,9 +507,7 @@ mwifiex_process_mgmt_packet(struct mwifiex_private *priv,
 			}
 		}
 
-		wiphy_lock(priv->wdev.wiphy);
-		cfg80211_rx_mlme_mgmt(priv->netdev, skb->data, pkt_len);
-		wiphy_unlock(priv->wdev.wiphy);
+		mwifiex_queue_host_mlme_rx(priv, skb->data, pkt_len);
 	}
 
 	if (priv->adapter->host_mlme_enabled &&

-- 
2.39.5

