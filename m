From: Sebastian LUCAS <gomme600@gmail.com>
Date: Tue, 08 Dec 2026 16:41:30 +0100
Subject: [PATCH wireless-next 3/7] wifi: mwifiex: use the requested reason
 code when deauthenticating a station
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261208-mwifiex-host-mlme-fixes-v1-3-ed6d16639549@gmail.com>
References: <20261208-mwifiex-host-mlme-fixes-v1-0-ed6d16639549@gmail.com>
In-Reply-To: <20261208-mwifiex-host-mlme-fixes-v1-0-ed6d16639549@gmail.com>
To: Brian Norris <briannorris@chromium.org>, 
 Francesco Dolcini <francesco@dolcini.it>
Cc: David Lin <yu-hao.lin@nxp.com>, linux-wireless@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Sebastian LUCAS <sebastian.lucas@actia.fr>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796744525; l=3590;
 i=gomme600@gmail.com; s=b4web; h=from:subject:message-id;
 bh=vNq+6BsUzdBoGtMVMA+7EgIDSV/vRTNztcQKaJmsFdE=;
 b=7biV39tJQj5jvrDjGQ1AW2m7j/+6WpuPZjAke++uZ4t1JKpZAM2sV7b6Wbylvr2c1TZavi5+u
 AYpBbx8yQOhCe186F/1Hz4rXAFm9gij2UYjZGEPHJulPWUzKcgdi78o
X-Developer-Key: i=gomme600@gmail.com; a=ed25519;
 pk=/HiazxZc9wDoTxBDZT9YkSdrk6MXUAFD28cKiEMk0Po=
X-Endpoint-Received: by B4 Relay for gomme600@gmail.com/b4web with auth_id=1801
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Sebastian LUCAS <sebastian.lucas@actia.fr>

mwifiex_cfg80211_del_station() only passes the station MAC address to
HostCmd_CMD_UAP_STA_DEAUTH, and mwifiex_cmd_uap_sta_deauth() always
sends WLAN_REASON_DEAUTH_LEAVING. The reason code requested by user
space (e.g. hostapd disconnecting a station after an EAP failure or
an inactivity timeout) is lost.

Pass a struct host_cmd_ds_sta_deauth to the command preparation so that
params->reason_code is propagated to the firmware. Keep
WLAN_REASON_DEAUTH_LEAVING when no reason code is given.

Signed-off-by: Sebastian LUCAS <sebastian.lucas@actia.fr>
---
 drivers/net/wireless/marvell/mwifiex/cfg80211.c | 12 +++++++-----
 drivers/net/wireless/marvell/mwifiex/uap_cmd.c  | 11 ++++++-----
 2 files changed, 13 insertions(+), 10 deletions(-)

diff --git a/drivers/net/wireless/marvell/mwifiex/cfg80211.c b/drivers/net/wireless/marvell/mwifiex/cfg80211.c
index 19bc7ec45..0eaa92f6b 100644
--- a/drivers/net/wireless/marvell/mwifiex/cfg80211.c
+++ b/drivers/net/wireless/marvell/mwifiex/cfg80211.c
@@ -1910,7 +1910,7 @@ mwifiex_cfg80211_del_station(struct wiphy *wiphy, struct wireless_dev *wdev,
 	struct mwifiex_private *priv =
 		mwifiex_netdev_get_priv(wdev->netdev);
 	struct mwifiex_sta_node *sta_node;
-	u8 deauth_mac[ETH_ALEN];
+	struct host_cmd_ds_sta_deauth deauth;
 
 	if (!priv->bss_started && priv->wdev.links[0].cac_started) {
 		mwifiex_dbg(priv->adapter, INFO, "%s: abort CAC!\n", __func__);
@@ -1926,18 +1926,20 @@ mwifiex_cfg80211_del_station(struct wiphy *wiphy, struct wireless_dev *wdev,
 	mwifiex_dbg(priv->adapter, INFO, "%s: mac address %pM\n",
 		    __func__, params->mac);
 
-	eth_zero_addr(deauth_mac);
+	memset(&deauth, 0, sizeof(deauth));
 
 	spin_lock_bh(&priv->sta_list_spinlock);
 	sta_node = mwifiex_get_sta_entry(priv, params->mac);
 	if (sta_node)
-		ether_addr_copy(deauth_mac, params->mac);
+		ether_addr_copy(deauth.mac, params->mac);
 	spin_unlock_bh(&priv->sta_list_spinlock);
 
-	if (is_valid_ether_addr(deauth_mac)) {
+	if (is_valid_ether_addr(deauth.mac)) {
+		deauth.reason = cpu_to_le16(params->reason_code ?:
+					    WLAN_REASON_DEAUTH_LEAVING);
 		if (mwifiex_send_cmd(priv, HostCmd_CMD_UAP_STA_DEAUTH,
 				     HostCmd_ACT_GEN_SET, 0,
-				     deauth_mac, true))
+				     &deauth, true))
 			return -1;
 	}
 
diff --git a/drivers/net/wireless/marvell/mwifiex/uap_cmd.c b/drivers/net/wireless/marvell/mwifiex/uap_cmd.c
index 3ddcf0fa3..1bca4c8e5 100644
--- a/drivers/net/wireless/marvell/mwifiex/uap_cmd.c
+++ b/drivers/net/wireless/marvell/mwifiex/uap_cmd.c
@@ -769,17 +769,18 @@ static void mwifiex_cmd_uap_bss_start(struct mwifiex_private *priv,
 	cmd->size = cpu_to_le16(size);
 }
 
-/* This function prepares AP specific deauth command with mac supplied in
- * function parameter.
+/* This function prepares AP specific deauth command with the mac address
+ * and reason code supplied in function parameter.
  */
 static int mwifiex_cmd_uap_sta_deauth(struct mwifiex_private *priv,
-				      struct host_cmd_ds_command *cmd, u8 *mac)
+				      struct host_cmd_ds_command *cmd,
+				      struct host_cmd_ds_sta_deauth *param)
 {
 	struct host_cmd_ds_sta_deauth *sta_deauth = &cmd->params.sta_deauth;
 
 	cmd->command = cpu_to_le16(HostCmd_CMD_UAP_STA_DEAUTH);
-	memcpy(sta_deauth->mac, mac, ETH_ALEN);
-	sta_deauth->reason = cpu_to_le16(WLAN_REASON_DEAUTH_LEAVING);
+	memcpy(sta_deauth->mac, param->mac, ETH_ALEN);
+	sta_deauth->reason = param->reason;
 
 	cmd->size = cpu_to_le16(sizeof(struct host_cmd_ds_sta_deauth) +
 				S_DS_GEN);

-- 
2.39.5

