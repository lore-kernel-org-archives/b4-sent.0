From: Veltos-Core <veltoscore@proton.me>
Date: Sat, 12 Dec 2026 13:22:29 +0800
Subject: [PATCH wireless-next v2 2/2] wifi: mt7601u: add Access Point (AP)
 mode support
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261212-mt7601u-ap-mode-v2-2-32e4d22f832b@proton.me>
References: <20261212-mt7601u-ap-mode-v2-0-32e4d22f832b@proton.me>
In-Reply-To: <20261212-mt7601u-ap-mode-v2-0-32e4d22f832b@proton.me>
To: Jakub Kicinski <kuba@kernel.org>
Cc: Felix Fietkau <nbd@nbd.name>, Johannes Berg <johannes@sipsolutions.net>, 
 Kalle Valo <kvalo@kernel.org>, Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 linux-wireless@vger.kernel.org, linux-mediatek@lists.infradead.org, 
 linux-arm-kernel@lists.infradead.org, linux-kernel@vger.kernel.org, 
 Veltos-Core <veltoscore@proton.me>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797052949; l=16663;
 i=veltoscore@proton.me; s=20261208; h=from:subject:message-id;
 bh=pVx66LwENVtvbvN4n9pMYWipa7vCRucb0CHgfM+0Oe8=;
 b=ndqBDacqdpARy4fohQ5rM8fRxStPwh+JP0YIEMktWFFjWTpAjSTtqQzlaxsiYe/XVm6Wf2Xzp
 2NxW5tap+h2B5y58RwG7POP4z6+doby1Vzmps+aLA+9ofIX8RjCtpUP
X-Developer-Key: i=veltoscore@proton.me; a=ed25519;
 pk=eVwJgZqZkdElt45bqpJ//w9AtRhTrkiLwaeIzeV08QM=
X-Endpoint-Received: by B4 Relay for veltoscore@proton.me/20261208 with auth_id=1796
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Enable single-interface NL80211_IFTYPE_AP operation on MT7601U:

- Expose BIT(NL80211_IFTYPE_AP) in wiphy->interface_modes.
- Extend mt7601u_mac_config_tsf() to select free-running TSF sync mode
  (SYNC_MODE = 3) for AP interfaces and clear BEACON_TX on disable.
- Add mt7601u_mac_write_beacon() to build struct mt76_txwi (TS, NSEQ,
  wcid 0xff) and copy 4-byte-aligned beacons into MT_BEACON_BASE SRAM,
  skipping redundant USB writes when the beacon payload is unchanged.
- Add mt7601u_mac_set_beacon_enable() and mt7601u_ap_beacon_work() to
  enable/disable hardware beaconing, clear TXWI in SRAM on teardown,
  refresh TIM beacons, and flush bounded buffered broadcast/multicast
  frames while AP stations are associated.
- Track associated AP station count so ap_beacon_work does not poll
  over USB when idle, and ensure race-free work teardown in stop(),
  remove_interface(), and bss_info_changed().
- Guard mt7601u_rx_is_our_beacon() against an uninitialized zero
  ap_bssid in AP mode.

Tested on 148f:7601 (ASIC 76010001, MAC 76010500) with hostapd
WPA2-CCMP and simultaneous Android and iOS clients.

Signed-off-by: Veltos-Core <veltoscore@proton.me>
---
 drivers/net/wireless/mediatek/mt7601u/init.c    |   4 +-
 drivers/net/wireless/mediatek/mt7601u/mac.c     | 163 +++++++++++++++++++++++-
 drivers/net/wireless/mediatek/mt7601u/main.c    |  79 +++++++++++-
 drivers/net/wireless/mediatek/mt7601u/mt7601u.h |  25 +++-
 4 files changed, 260 insertions(+), 11 deletions(-)

diff --git a/drivers/net/wireless/mediatek/mt7601u/init.c b/drivers/net/wireless/mediatek/mt7601u/init.c
index ebc45ed4e..ace025c75 100644
--- a/drivers/net/wireless/mediatek/mt7601u/init.c
+++ b/drivers/net/wireless/mediatek/mt7601u/init.c
@@ -607,7 +607,8 @@ int mt7601u_register_device(struct mt7601u_dev *dev)
 	SET_IEEE80211_PERM_ADDR(hw, dev->macaddr);
 
 	wiphy->features |= NL80211_FEATURE_ACTIVE_MONITOR;
-	wiphy->interface_modes = BIT(NL80211_IFTYPE_STATION);
+	wiphy->interface_modes = BIT(NL80211_IFTYPE_STATION) |
+				 BIT(NL80211_IFTYPE_AP);
 	wiphy->flags |= WIPHY_FLAG_SUPPORTS_TDLS;
 
 	wiphy_ext_feature_set(wiphy, NL80211_EXT_FEATURE_CQM_RSSI_LIST);
@@ -618,6 +619,7 @@ int mt7601u_register_device(struct mt7601u_dev *dev)
 
 	INIT_DELAYED_WORK(&dev->mac_work, mt7601u_mac_work);
 	INIT_DELAYED_WORK(&dev->stat_work, mt7601u_tx_stat);
+	INIT_DELAYED_WORK(&dev->ap_beacon_work, mt7601u_ap_beacon_work);
 
 	ret = ieee80211_register_hw(hw);
 	if (ret)
diff --git a/drivers/net/wireless/mediatek/mt7601u/mac.c b/drivers/net/wireless/mediatek/mt7601u/mac.c
index e88980024..dbaf8cb98 100644
--- a/drivers/net/wireless/mediatek/mt7601u/mac.c
+++ b/drivers/net/wireless/mediatek/mt7601u/mac.c
@@ -5,6 +5,7 @@
  */
 
 #include "mt7601u.h"
+#include "mac.h"
 #include "trace.h"
 #include <linux/etherdevice.h>
 
@@ -264,7 +265,8 @@ void mt7601u_mac_set_short_preamble(struct mt7601u_dev *dev, bool short_preamb)
 		mt76_clear(dev, MT_AUTO_RSP_CFG, MT_AUTO_RSP_PREAMB_SHORT);
 }
 
-void mt7601u_mac_config_tsf(struct mt7601u_dev *dev, bool enable, int interval)
+void mt7601u_mac_config_tsf(struct mt7601u_dev *dev, bool enable, bool ap,
+			    int interval)
 {
 	u32 val = mt7601u_rr(dev, MT_BEACON_TIME_CFG);
 
@@ -273,6 +275,7 @@ void mt7601u_mac_config_tsf(struct mt7601u_dev *dev, bool enable, int interval)
 		 MT_BEACON_TIME_CFG_TBTT_EN);
 
 	if (!enable) {
+		val &= ~MT_BEACON_TIME_CFG_BEACON_TX;
 		mt7601u_wr(dev, MT_BEACON_TIME_CFG, val);
 		return;
 	}
@@ -280,12 +283,165 @@ void mt7601u_mac_config_tsf(struct mt7601u_dev *dev, bool enable, int interval)
 	val &= ~MT_BEACON_TIME_CFG_INTVAL;
 	val |= FIELD_PREP(MT_BEACON_TIME_CFG_INTVAL, interval << 4) |
 		MT_BEACON_TIME_CFG_TIMER_EN |
-		FIELD_PREP(MT_BEACON_TIME_CFG_SYNC_MODE, 1) |
 		MT_BEACON_TIME_CFG_TBTT_EN;
+	if (ap)
+		val |= MT_BEACON_TIME_CFG_SYNC_MODE;
+	else
+		val |= FIELD_PREP(MT_BEACON_TIME_CFG_SYNC_MODE, 1);
 
 	mt7601u_wr(dev, MT_BEACON_TIME_CFG, val);
 }
 
+void mt7601u_mac_write_beacon(struct mt7601u_dev *dev,
+			      struct ieee80211_vif *vif)
+{
+	struct mt76_vif *mvif = (struct mt76_vif *)vif->drv_priv;
+	struct ieee80211_tx_info *info;
+	struct mt76_txwi txwi = {};
+	struct sk_buff *skb;
+	u32 orig_reg, bcn_addr;
+	u16 rate_ctl;
+	int total_len;
+	u8 nss;
+
+	skb = ieee80211_beacon_get(dev->hw, vif, 0);
+	if (!skb)
+		return;
+
+	total_len = round_up(sizeof(txwi) + skb->len, 4);
+	if (total_len > MT7601U_BCN_SLOT_SIZE) {
+		dev_warn_once(dev->dev, "Beacon frame too large (%d bytes)\n",
+			      total_len);
+		dev_kfree_skb_any(skb);
+		return;
+	}
+
+	info = IEEE80211_SKB_CB(skb);
+	ieee80211_get_tx_rates(vif, NULL, skb, info->control.rates, 1);
+	if (info->control.rates[0].idx < 0 || !info->control.rates[0].count)
+		rate_ctl = 0;
+	else
+		rate_ctl = mt76_mac_tx_rate_val(dev, &info->control.rates[0],
+						&nss);
+
+	txwi.flags = cpu_to_le16(MT_TXWI_FLAGS_TS);
+	txwi.rate_ctl = cpu_to_le16(rate_ctl);
+	txwi.ack_ctl = MT_TXWI_ACK_CTL_NSEQ;
+	txwi.wcid = 0xff;
+	txwi.len_ctl = cpu_to_le16(FIELD_PREP(MT_TXWI_LEN_BYTE_CNT, skb->len));
+
+	if (total_len == dev->last_beacon_len &&
+	    !memcmp(&txwi, dev->last_beacon, sizeof(txwi)) &&
+	    !memcmp(skb->data, dev->last_beacon + sizeof(txwi), skb->len)) {
+		dev_kfree_skb_any(skb);
+		return;
+	}
+
+	memcpy(dev->last_beacon, &txwi, sizeof(txwi));
+	memcpy(dev->last_beacon + sizeof(txwi), skb->data, skb->len);
+	memset(dev->last_beacon + sizeof(txwi) + skb->len, 0,
+	       total_len - sizeof(txwi) - skb->len);
+	dev->last_beacon_len = total_len;
+	dev_kfree_skb_any(skb);
+
+	bcn_addr = dev->beacon_offsets[mvif->idx];
+	orig_reg = mt7601u_rr(dev, MT_BEACON_TIME_CFG);
+	if (orig_reg & MT_BEACON_TIME_CFG_BEACON_TX)
+		mt7601u_wr(dev, MT_BEACON_TIME_CFG,
+			   orig_reg & ~MT_BEACON_TIME_CFG_BEACON_TX);
+
+	mt7601u_wr_copy(dev, bcn_addr, dev->last_beacon, total_len);
+
+	if (orig_reg & MT_BEACON_TIME_CFG_BEACON_TX)
+		mt7601u_wr(dev, MT_BEACON_TIME_CFG, orig_reg);
+}
+
+static void mt7601u_mac_clear_beacon(struct mt7601u_dev *dev,
+				     struct ieee80211_vif *vif)
+{
+	struct mt76_vif *mvif = (struct mt76_vif *)vif->drv_priv;
+	u32 zero_txwi[sizeof(struct mt76_txwi) / sizeof(u32)] = {};
+
+	mt7601u_wr_copy(dev, dev->beacon_offsets[mvif->idx], zero_txwi,
+			sizeof(zero_txwi));
+}
+
+void mt7601u_mac_set_beacon_enable(struct mt7601u_dev *dev,
+				   struct ieee80211_vif *vif, bool enable)
+{
+	int interval = vif->bss_conf.beacon_int ?: 100;
+	u32 val;
+
+	if (enable) {
+		dev->ap_vif = vif;
+		dev->last_beacon_len = 0;
+		mt7601u_mac_write_beacon(dev, vif);
+
+		val = mt7601u_rr(dev, MT_BEACON_TIME_CFG);
+		val &= ~(MT_BEACON_TIME_CFG_INTVAL |
+			 MT_BEACON_TIME_CFG_TIMER_EN |
+			 MT_BEACON_TIME_CFG_SYNC_MODE |
+			 MT_BEACON_TIME_CFG_TBTT_EN |
+			 MT_BEACON_TIME_CFG_BEACON_TX);
+		val |= FIELD_PREP(MT_BEACON_TIME_CFG_INTVAL, interval << 4) |
+		       MT_BEACON_TIME_CFG_TIMER_EN |
+		       MT_BEACON_TIME_CFG_SYNC_MODE |
+		       MT_BEACON_TIME_CFG_TBTT_EN |
+		       MT_BEACON_TIME_CFG_BEACON_TX;
+		mt7601u_wr(dev, MT_BEACON_TIME_CFG, val);
+
+		dev->ap_beacon_enabled = true;
+		if (dev->ap_sta_count) {
+			unsigned long delay = msecs_to_jiffies(interval);
+
+			ieee80211_queue_delayed_work(dev->hw,
+						     &dev->ap_beacon_work,
+						     delay);
+		}
+	} else {
+		dev->ap_beacon_enabled = false;
+		dev->last_beacon_len = 0;
+		mt7601u_mac_config_tsf(dev, false, true, 0);
+		if (!test_bit(MT7601U_STATE_REMOVED, &dev->state))
+			mt7601u_mac_clear_beacon(dev, vif);
+	}
+}
+
+void mt7601u_ap_beacon_work(struct work_struct *work)
+{
+	struct mt7601u_dev *dev = container_of(work, struct mt7601u_dev,
+					       ap_beacon_work.work);
+	struct ieee80211_tx_control control = {};
+	struct sk_buff *skb;
+	int interval, nframes = 0;
+
+	mutex_lock(&dev->mutex);
+	if (!dev->ap_beacon_enabled || !dev->ap_vif ||
+	    test_bit(MT7601U_STATE_REMOVED, &dev->state)) {
+		mutex_unlock(&dev->mutex);
+		return;
+	}
+
+	mt7601u_mac_write_beacon(dev, dev->ap_vif);
+
+	while (nframes < MT7601U_MAX_BC_FRAMES &&
+	       (skb = ieee80211_get_buffered_bc(dev->hw, dev->ap_vif))) {
+		struct ieee80211_tx_info *info = IEEE80211_SKB_CB(skb);
+
+		info->control.vif = dev->ap_vif;
+		info->flags |= IEEE80211_TX_CTL_ASSIGN_SEQ;
+		mt7601u_tx(dev->hw, &control, skb);
+		nframes++;
+	}
+
+	if (dev->ap_sta_count || nframes == MT7601U_MAX_BC_FRAMES) {
+		interval = dev->ap_vif->bss_conf.beacon_int ?: 100;
+		ieee80211_queue_delayed_work(dev->hw, &dev->ap_beacon_work,
+					     msecs_to_jiffies(interval));
+	}
+	mutex_unlock(&dev->mutex);
+}
+
 static void mt7601u_check_mac_err(struct mt7601u_dev *dev)
 {
 	u32 val = mt7601u_rr(dev, 0x10f4);
@@ -455,7 +611,8 @@ mt7601u_rx_is_our_beacon(struct mt7601u_dev *dev, u8 *data)
 {
 	struct ieee80211_hdr *hdr = (struct ieee80211_hdr *)data;
 
-	return ieee80211_is_beacon(hdr->frame_control) &&
+	return !is_zero_ether_addr(dev->ap_bssid) &&
+		ieee80211_is_beacon(hdr->frame_control) &&
 		ether_addr_equal(hdr->addr2, dev->ap_bssid);
 }
 
diff --git a/drivers/net/wireless/mediatek/mt7601u/main.c b/drivers/net/wireless/mediatek/mt7601u/main.c
index 05ba43e19..a79a6c818 100644
--- a/drivers/net/wireless/mediatek/mt7601u/main.c
+++ b/drivers/net/wireless/mediatek/mt7601u/main.c
@@ -33,7 +33,15 @@ static void mt7601u_stop(struct ieee80211_hw *hw, bool suspend)
 	struct mt7601u_dev *dev = hw->priv;
 
 	mutex_lock(&dev->mutex);
+	dev->ap_beacon_enabled = false;
+	mutex_unlock(&dev->mutex);
 
+	cancel_delayed_work_sync(&dev->ap_beacon_work);
+
+	mutex_lock(&dev->mutex);
+
+	dev->ap_vif = NULL;
+	dev->ap_sta_count = 0;
 	cancel_delayed_work_sync(&dev->cal_work);
 	cancel_delayed_work_sync(&dev->mac_work);
 	mt7601u_mac_stop(dev);
@@ -75,6 +83,21 @@ static void mt7601u_remove_interface(struct ieee80211_hw *hw,
 	struct mt76_vif *mvif = (struct mt76_vif *) vif->drv_priv;
 	unsigned int wcid = mvif->group_wcid.idx;
 
+	if (vif->type == NL80211_IFTYPE_AP) {
+		mutex_lock(&dev->mutex);
+		mt7601u_mac_set_beacon_enable(dev, vif, false);
+		mutex_unlock(&dev->mutex);
+
+		cancel_delayed_work_sync(&dev->ap_beacon_work);
+
+		mutex_lock(&dev->mutex);
+		if (dev->ap_vif == vif) {
+			dev->ap_vif = NULL;
+			dev->ap_sta_count = 0;
+		}
+		mutex_unlock(&dev->mutex);
+	}
+
 	dev->wcid_mask[wcid / BITS_PER_LONG] &= ~BIT(wcid % BITS_PER_LONG);
 }
 
@@ -135,10 +158,11 @@ mt7601u_bss_info_changed(struct ieee80211_hw *hw, struct ieee80211_vif *vif,
 			 struct ieee80211_bss_conf *info, u64 changed)
 {
 	struct mt7601u_dev *dev = hw->priv;
+	bool stop_ap_work = false;
 
 	mutex_lock(&dev->mutex);
 
-	if (changed & BSS_CHANGED_ASSOC)
+	if (changed & BSS_CHANGED_ASSOC && vif->type != NL80211_IFTYPE_AP)
 		mt7601u_phy_con_cal_onoff(dev, info);
 
 	if (changed & BSS_CHANGED_BSSID) {
@@ -148,8 +172,9 @@ mt7601u_bss_info_changed(struct ieee80211_hw *hw, struct ieee80211_vif *vif,
 		 *	 on leave nor is any more appropriate event generated.
 		 *	 rt2x00 doesn't seem to be bothered though.
 		 */
-		if (is_zero_ether_addr(info->bssid))
-			mt7601u_mac_config_tsf(dev, false, 0);
+		if (vif->type != NL80211_IFTYPE_AP &&
+		    is_zero_ether_addr(info->bssid))
+			mt7601u_mac_config_tsf(dev, false, false, 0);
 	}
 
 	if (changed & BSS_CHANGED_BASIC_RATES) {
@@ -160,8 +185,23 @@ mt7601u_bss_info_changed(struct ieee80211_hw *hw, struct ieee80211_vif *vif,
 		mt7601u_wr(dev, MT_LG_FBK_CFG1, 0x00002100);
 	}
 
-	if (changed & BSS_CHANGED_BEACON_INT)
-		mt7601u_mac_config_tsf(dev, true, info->beacon_int);
+	if (changed & BSS_CHANGED_BEACON_INT &&
+	    !(vif->type == NL80211_IFTYPE_AP &&
+	      (changed & BSS_CHANGED_BEACON_ENABLED)))
+		mt7601u_mac_config_tsf(dev, true,
+				       vif->type == NL80211_IFTYPE_AP,
+				       info->beacon_int);
+
+	if (vif->type == NL80211_IFTYPE_AP) {
+		if (changed & BSS_CHANGED_BEACON_ENABLED) {
+			mt7601u_mac_set_beacon_enable(dev, vif,
+						      info->enable_beacon);
+			if (!info->enable_beacon)
+				stop_ap_work = true;
+		} else if (changed & BSS_CHANGED_BEACON) {
+			mt7601u_mac_write_beacon(dev, vif);
+		}
+	}
 
 	if (changed & BSS_CHANGED_HT || changed & BSS_CHANGED_ERP_CTS_PROT)
 		mt7601u_mac_set_protection(dev, info->use_cts_prot,
@@ -177,10 +217,19 @@ mt7601u_bss_info_changed(struct ieee80211_hw *hw, struct ieee80211_vif *vif,
 			       MT_BKOFF_SLOT_CFG_SLOTTIME, slottime);
 	}
 
-	if (changed & BSS_CHANGED_ASSOC)
+	if (changed & BSS_CHANGED_ASSOC && vif->type != NL80211_IFTYPE_AP)
 		mt7601u_phy_recalibrate_after_assoc(dev);
 
 	mutex_unlock(&dev->mutex);
+
+	if (stop_ap_work) {
+		cancel_delayed_work_sync(&dev->ap_beacon_work);
+
+		mutex_lock(&dev->mutex);
+		if (!dev->ap_beacon_enabled && dev->ap_vif == vif)
+			dev->ap_vif = NULL;
+		mutex_unlock(&dev->mutex);
+	}
 }
 
 static int
@@ -230,6 +279,18 @@ mt7601u_sta_add(struct ieee80211_hw *hw, struct ieee80211_vif *vif,
 	rcu_assign_pointer(dev->wcid[idx], &msta->wcid);
 	mt7601u_mac_set_ampdu_factor(dev);
 
+	if (vif->type == NL80211_IFTYPE_AP) {
+		dev->ap_sta_count++;
+		if (dev->ap_sta_count == 1 && dev->ap_beacon_enabled) {
+			int interval = vif->bss_conf.beacon_int ?: 100;
+			unsigned long delay = msecs_to_jiffies(interval);
+
+			ieee80211_queue_delayed_work(dev->hw,
+						     &dev->ap_beacon_work,
+						     delay);
+		}
+	}
+
 out:
 	mutex_unlock(&dev->mutex);
 
@@ -250,6 +311,12 @@ mt7601u_sta_remove(struct ieee80211_hw *hw, struct ieee80211_vif *vif,
 	dev->wcid_mask[idx / BITS_PER_LONG] &= ~BIT(idx % BITS_PER_LONG);
 	mt7601u_mac_wcid_setup(dev, idx, 0, NULL);
 	mt7601u_mac_set_ampdu_factor(dev);
+
+	if (vif->type == NL80211_IFTYPE_AP && dev->ap_sta_count) {
+		dev->ap_sta_count--;
+		if (!dev->ap_sta_count && dev->ap_beacon_enabled)
+			mt7601u_mac_write_beacon(dev, vif);
+	}
 	mutex_unlock(&dev->mutex);
 
 	return 0;
diff --git a/drivers/net/wireless/mediatek/mt7601u/mt7601u.h b/drivers/net/wireless/mediatek/mt7601u/mt7601u.h
index 118d43707..293075979 100644
--- a/drivers/net/wireless/mediatek/mt7601u/mt7601u.h
+++ b/drivers/net/wireless/mediatek/mt7601u/mt7601u.h
@@ -31,6 +31,8 @@
 #define MT_USB_AGGR_TIMEOUT		0x80 /* * 33ns */
 #define MT_RX_ORDER			3
 #define MT_RX_URB_SIZE			(PAGE_SIZE << MT_RX_ORDER)
+#define MT7601U_BCN_SLOT_SIZE		512
+#define MT7601U_MAX_BC_FRAMES		8
 
 struct mt7601u_dma_buf {
 	struct urb *urb;
@@ -148,6 +150,14 @@ DECLARE_EWMA(rssi, 10, 4);
  *			(accesses to RF and BBP).
  * @hw_atomic_mutex:	ensures exclusive access to HW during critical
  *			operations (power management, channel switch).
+ * @ap_beacon_work:	delayed work for AP TIM updates and buffered multicast
+ *			frame transmission.
+ * @ap_vif:		active AP interface, protected by @mutex.
+ * @ap_beacon_enabled:	whether hardware AP beaconing is currently active.
+ * @ap_sta_count:	number of associated stations on @ap_vif.
+ * @last_beacon:	cached TXWI and beacon payload for duplicate
+ *			suppression.
+ * @last_beacon_len:	byte length of @last_beacon, or 0 when invalid.
  */
 struct mt7601u_dev {
 	struct ieee80211_hw *hw;
@@ -166,6 +176,13 @@ struct mt7601u_dev {
 
 	struct delayed_work cal_work;
 	struct delayed_work mac_work;
+	struct delayed_work ap_beacon_work;
+
+	struct ieee80211_vif *ap_vif;
+	bool ap_beacon_enabled;
+	unsigned int ap_sta_count;
+	u8 last_beacon[MT7601U_BCN_SLOT_SIZE] __aligned(4);
+	u16 last_beacon_len;
 
 	struct workqueue_struct *stat_wq;
 	struct delayed_work stat_work;
@@ -359,7 +376,13 @@ void mt7601u_mac_work(struct work_struct *work);
 void mt7601u_mac_set_protection(struct mt7601u_dev *dev, bool legacy_prot,
 				int ht_mode);
 void mt7601u_mac_set_short_preamble(struct mt7601u_dev *dev, bool short_preamb);
-void mt7601u_mac_config_tsf(struct mt7601u_dev *dev, bool enable, int interval);
+void mt7601u_mac_config_tsf(struct mt7601u_dev *dev, bool enable, bool ap,
+			    int interval);
+void mt7601u_mac_write_beacon(struct mt7601u_dev *dev,
+			      struct ieee80211_vif *vif);
+void mt7601u_mac_set_beacon_enable(struct mt7601u_dev *dev,
+				   struct ieee80211_vif *vif, bool enable);
+void mt7601u_ap_beacon_work(struct work_struct *work);
 void
 mt7601u_mac_wcid_setup(struct mt7601u_dev *dev, u8 idx, u8 vif_idx, u8 *mac);
 void mt7601u_mac_set_ampdu_factor(struct mt7601u_dev *dev);

-- 
2.56.1

