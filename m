From: Craig Keller <crgklr@pm.me>
Date: Wed, 23 Dec 2026 15:56:22 -0500
Subject: [PATCH mt76] wifi: mt76: mt7925: use the link's CQM RSSI threshold
 on an MLD
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261223-mt7925-cqm-rssi-v1-1-40c022315317@pm.me>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/x2MSQqAMAwAvyI5G6gR16+Ih1qj5uDWiAjFv1s8D
 sxMAGUvrNAmATzforJvEbI0AbfYbWaUMTKQoTIjynG9qoYKdOeKXlXQmdoWbNjRUEOsDs+TPP+
 xgyiX0L/vB2fwILRnAAAA
X-Change-ID: 20261223-mt7925-cqm-rssi-c08a5e0ec2b8
To: Felix Fietkau <nbd@nbd.name>, Lorenzo Bianconi <lorenzo@kernel.org>, 
 Ryder Lee <ryder.lee@mediatek.com>
Cc: Shayne Chen <shayne.chen@mediatek.com>, 
 Sean Wang <sean.wang@mediatek.com>, Jack Kao <jack.kao@mediatek.com>, 
 Ming Yen Hsieh <mingyen.hsieh@mediatek.com>, linux-wireless@vger.kernel.org, 
 stable@vger.kernel.org, Craig Keller <crgklr@pm.me>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798059394; l=5716;
 i=crgklr@pm.me; s=20261223; h=from:subject:message-id;
 bh=n7PpqhzKa/A+++eyys+yvxM/jNNMwxKindtY8u9z6EA=;
 b=MK8La8AuRsvqf/kSsmG6jnym9vB79ua5IlKljj+f+8SNqOC/EI5OvimrjNC99b+L+T2e+nGq5
 hpCUQlam1NcCBqV48TMnUIDiiQVoZT6S0z64QAYMXpuU3ciimE4gSny
X-Developer-Key: i=crgklr@pm.me; a=ed25519;
 pk=BxFNU3+5fxzSp12d2FNDAaMmLya2PRRnu3hVkUXC7qk=
X-Endpoint-Received: by B4 Relay for crgklr@pm.me/20261223 with auth_id=1983
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

mac80211 stores the CQM RSSI threshold and hysteresis in the bss_conf of
each link. mt7925 reads them from vif->bss_conf, which stays 0 for an MLD
connection. The firmware is then told to watch for 0 dBm, and each event
is compared with 0 dBm, so it is reported as "below the threshold"
whatever the signal is.

wpa_supplicant's bgscan takes that for a weak signal and keeps to its
short scan interval. With the bgscan settings NetworkManager uses, a
station with a good signal scans for 7 s, waits 30 s and scans again for
as long as it is connected, and traffic stalls during each scan.

Pass the link's bss_conf to mt7925_mcu_set_rssimonitor(), and compare an
event with the threshold of an active link; mac80211 sets the same one in
each. Leave the monitor off while no threshold is set.

Tested on an MT7925 PCIe card with a single-link MLD connection to a 6 GHz
AP at -51 dBm, pinging the gateway every 100 ms for 74 s, twice with each
driver:

                         before          after
  scans                  2, 2            0, 0
  average (ms)           10.5, 10.3      5.2, 5.4
  99th percentile (ms)   107, 101        8.7, 8.8
  replies over 50 ms     42, 40          0, 0

Fixes: 2a035ae2062f ("wifi: mt76: mt7925: cqm rssi low/high event notify")
Cc: stable@vger.kernel.org
Assisted-by: Claude:claude-opus-5-6
Signed-off-by: Craig Keller <crgklr@pm.me>
---
Tested on v7.3.10 with only this patch applied. Connections with more than
one active link and non-MLD connections were not tested.
---
 drivers/net/wireless/mediatek/mt76/mt7925/main.c   |  2 +-
 drivers/net/wireless/mediatek/mt76/mt7925/mcu.c    | 29 +++++++++++++++++-----
 drivers/net/wireless/mediatek/mt76/mt7925/mt7925.h |  3 ++-
 3 files changed, 26 insertions(+), 8 deletions(-)

diff --git a/drivers/net/wireless/mediatek/mt76/mt7925/main.c b/drivers/net/wireless/mediatek/mt76/mt7925/main.c
index 8d591f26..12ad213a 100644
--- a/drivers/net/wireless/mediatek/mt76/mt7925/main.c
+++ b/drivers/net/wireless/mediatek/mt76/mt7925/main.c
@@ -2236,7 +2236,7 @@ static void mt7925_link_info_changed(struct ieee80211_hw *hw,
 	}
 
 	if (changed & BSS_CHANGED_CQM)
-		mt7925_mcu_set_rssimonitor(dev, vif);
+		mt7925_mcu_set_rssimonitor(dev, info);
 
 	mt792x_mutex_release(dev);
 }
diff --git a/drivers/net/wireless/mediatek/mt76/mt7925/mcu.c b/drivers/net/wireless/mediatek/mt76/mt7925/mcu.c
index 0644cc4b..7dd7594d 100644
--- a/drivers/net/wireless/mediatek/mt76/mt7925/mcu.c
+++ b/drivers/net/wireless/mediatek/mt76/mt7925/mcu.c
@@ -524,6 +524,7 @@ mt7925_mcu_rssi_monitor_iter(void *priv, u8 *mac,
 			     struct ieee80211_vif *vif)
 {
 	struct mt7925_uni_rssi_monitor_event *event = priv;
+	struct ieee80211_bss_conf *link_conf = &vif->bss_conf;
 	enum nl80211_cqm_rssi_threshold_event nl_event;
 	s32 rssi = le32_to_cpu(event->rssi);
 
@@ -533,7 +534,22 @@ mt7925_mcu_rssi_monitor_iter(void *priv, u8 *mac,
 	if (!(vif->driver_flags & IEEE80211_VIF_SUPPORTS_CQM_RSSI))
 		return;
 
-	if (rssi > vif->bss_conf.cqm_rssi_thold)
+	/* mac80211 keeps an MLD's threshold in its links, the same in each,
+	 * and leaves vif->bss_conf at 0
+	 */
+	if (ieee80211_vif_is_mld(vif)) {
+		u16 active_links = READ_ONCE(vif->active_links);
+
+		if (!active_links)
+			return;
+
+		link_conf = rcu_dereference(vif->link_conf[__ffs(active_links)]);
+	}
+
+	if (!link_conf || !link_conf->cqm_rssi_thold)
+		return;
+
+	if (rssi > link_conf->cqm_rssi_thold)
 		nl_event = NL80211_CQM_RSSI_THRESHOLD_EVENT_HIGH;
 	else
 		nl_event = NL80211_CQM_RSSI_THRESHOLD_EVENT_LOW;
@@ -4180,9 +4196,10 @@ int mt7925_mcu_set_rxfilter(struct mt792x_dev *dev, u32 fif,
 				 &req, sizeof(req), true);
 }
 
-int mt7925_mcu_set_rssimonitor(struct mt792x_dev *dev, struct ieee80211_vif *vif)
+int mt7925_mcu_set_rssimonitor(struct mt792x_dev *dev,
+			       struct ieee80211_bss_conf *link_conf)
 {
-	struct mt792x_bss_conf *mconf = mt792x_link_conf_to_mconf(&vif->bss_conf);
+	struct mt792x_bss_conf *mconf = mt792x_link_conf_to_mconf(link_conf);
 	struct {
 		struct {
 			u8 bss_idx;
@@ -4200,9 +4217,9 @@ int mt7925_mcu_set_rssimonitor(struct mt792x_dev *dev, struct ieee80211_vif *vif
 		},
 		.tag = cpu_to_le16(UNI_CMD_RSSI_MONITOR_SET),
 		.len = cpu_to_le16(sizeof(req) - 4),
-		.enable = vif->cfg.assoc,
-		.cqm_rssi_high = (s8)(vif->bss_conf.cqm_rssi_thold + vif->bss_conf.cqm_rssi_hyst),
-		.cqm_rssi_low = (s8)(vif->bss_conf.cqm_rssi_thold - vif->bss_conf.cqm_rssi_hyst),
+		.enable = link_conf->vif->cfg.assoc && link_conf->cqm_rssi_thold,
+		.cqm_rssi_high = (s8)(link_conf->cqm_rssi_thold + link_conf->cqm_rssi_hyst),
+		.cqm_rssi_low = (s8)(link_conf->cqm_rssi_thold - link_conf->cqm_rssi_hyst),
 	};
 
 	return mt76_mcu_send_msg(&dev->mt76, MCU_UNI_CMD(RSSI_MONITOR), &req,
diff --git a/drivers/net/wireless/mediatek/mt76/mt7925/mt7925.h b/drivers/net/wireless/mediatek/mt76/mt7925/mt7925.h
index 636efe03..bc89f0ba 100644
--- a/drivers/net/wireless/mediatek/mt76/mt7925/mt7925.h
+++ b/drivers/net/wireless/mediatek/mt76/mt7925/mt7925.h
@@ -421,5 +421,6 @@ int mt7925_testmode_cmd(struct ieee80211_hw *hw, struct ieee80211_vif *vif,
 int mt7925_testmode_dump(struct ieee80211_hw *hw, struct sk_buff *msg,
 			 struct netlink_callback *cb, void *data, int len);
 
-int mt7925_mcu_set_rssimonitor(struct mt792x_dev *dev, struct ieee80211_vif *vif);
+int mt7925_mcu_set_rssimonitor(struct mt792x_dev *dev,
+			       struct ieee80211_bss_conf *link_conf);
 #endif

---
base-commit: 7ec7ce74c41551aa39e0c1d6a69c4a2c66377c32
change-id: 20261223-mt7925-cqm-rssi-c08a5e0ec2b8

Best regards,
-- 
Craig Keller <crgklr@pm.me>

