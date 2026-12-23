From: Veltos-Core <veltoscore@proton.me>
Date: Thu, 24 Dec 2026 00:02:57 +0800
Subject: [PATCH wireless-next v3 2/2] wifi: mt7601u: add Access Point (AP)
 mode support
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261224-mt7601u-ap-mode-v3-2-85e71a813470@proton.me>
References: <20261224-mt7601u-ap-mode-v3-0-85e71a813470@proton.me>
In-Reply-To: <20261224-mt7601u-ap-mode-v3-0-85e71a813470@proton.me>
To: Jakub Kicinski <kuba@kernel.org>
Cc: Felix Fietkau <nbd@nbd.name>, Johannes Berg <johannes@sipsolutions.net>, 
 Kalle Valo <kvalo@kernel.org>, Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 linux-wireless@vger.kernel.org, linux-mediatek@lists.infradead.org, 
 linux-arm-kernel@lists.infradead.org, linux-kernel@vger.kernel.org, 
 Veltos-Core <veltoscore@proton.me>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798041777; l=21995;
 i=veltoscore@proton.me; s=20261208; h=from:subject:message-id;
 bh=cENSyllDu7RqthZaf2utHpsjSQXjXDog/OfcSunR+Lw=;
 b=F1L3YO2eySiaNHWNStNbiFyVYMkAKU+fdIdVEQ0kRWpcaMF/wPIonJXQJcjpHgdftC9+6GbcW
 EaWNKfFB+nnDuijafEwSEWHf5Q4x0DqP5k6z+5KzPp1aKjy/uhNeunb
X-Developer-Key: i=veltoscore@proton.me; a=ed25519;
 pk=eVwJgZqZkdElt45bqpJ//w9AtRhTrkiLwaeIzeV08QM=
X-Endpoint-Received: by B4 Relay for veltoscore@proton.me/20261208 with auth_id=1796
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Enable single-interface NL80211_IFTYPE_AP operation on MT7601U:

- Expose BIT(NL80211_IFTYPE_AP) in wiphy->interface_modes. Intentionally
  omit IEEE80211_HW_HOST_BROADCAST_PS_BUFFERING because USB has no
  hardware TBTT/beacondone interrupt to release buffered bc/mc frames
  deterministically after a DTIM beacon.
- Extend mt7601u_mac_config_tsf() to select free-running TSF sync mode
  (SYNC_MODE = 3) for AP interfaces and clear BEACON_TX on disable.
- Program MT_MAC_BSSID_DW0/DW1 for AP interfaces on add/enable and clear
  on removal, and zero dev->ap_bssid so STA beacon monitoring cannot
  match in AP mode.
- Add mt7601u_burst_write_raw() to transfer raw little-endian TXWI and
  802.11 beacon bytes without big-endian word swapping while propagating
  allocation and USB/MCU errors.
- Add mt7601u_mac_write_beacon() using ieee80211_beacon_get_template()
  so dtim_count stays stable, skip redundant USB writes when unchanged,
  update the cache only after successful SRAM writes, and avoid enabling
  MT_BEACON_TIME_CFG_BEACON_TX if beacon upload or register reads fail.
- Implement .set_tim via a one-shot ap_beacon_work item with race-free
  teardown in stop(), remove_interface(), and bss_info_changed(), and
  clear the beacon TXWI in SRAM on disable.
- Set MT_TXWI_FLAGS_TS on outgoing Probe Response and Beacon frames in
  mt7601u_push_txwi(), zero-allocate dev->mon_wcid, and route protected
  software-encrypted frames (such as AP_VLAN group traffic) through
  dev->mon_wcid to avoid hardware double encryption.

Tested on 148f:7601 (ASIC 76010001, MAC 76010500) with hostapd
WPA2-CCMP and simultaneous Android and iOS clients.

Signed-off-by: Veltos-Core <veltoscore@proton.me>
---
 drivers/net/wireless/mediatek/mt7601u/init.c    |  12 +-
 drivers/net/wireless/mediatek/mt7601u/mac.c     | 162 +++++++++++++++++++++++-
 drivers/net/wireless/mediatek/mt7601u/main.c    |  80 ++++++++++--
 drivers/net/wireless/mediatek/mt7601u/mcu.c     |  38 ++++++
 drivers/net/wireless/mediatek/mt7601u/mt7601u.h |  23 +++-
 drivers/net/wireless/mediatek/mt7601u/tx.c      |  19 ++-
 6 files changed, 317 insertions(+), 17 deletions(-)

diff --git a/drivers/net/wireless/mediatek/mt7601u/init.c b/drivers/net/wireless/mediatek/mt7601u/init.c
index ebc45ed4e..6422f574a 100644
--- a/drivers/net/wireless/mediatek/mt7601u/init.c
+++ b/drivers/net/wireless/mediatek/mt7601u/init.c
@@ -581,8 +581,8 @@ int mt7601u_register_device(struct mt7601u_dev *dev)
 	 */
 	dev->wcid_mask[0] |= 1;
 
-	/* init fake wcid for monitor interfaces */
-	dev->mon_wcid = devm_kmalloc_obj(dev->dev, *dev->mon_wcid);
+	/* init fake wcid for monitor and sw-encrypted frames */
+	dev->mon_wcid = devm_kzalloc_obj(dev->dev, *dev->mon_wcid);
 	if (!dev->mon_wcid)
 		return -ENOMEM;
 	dev->mon_wcid->idx = 0xff;
@@ -607,7 +607,12 @@ int mt7601u_register_device(struct mt7601u_dev *dev)
 	SET_IEEE80211_PERM_ADDR(hw, dev->macaddr);
 
 	wiphy->features |= NL80211_FEATURE_ACTIVE_MONITOR;
-	wiphy->interface_modes = BIT(NL80211_IFTYPE_STATION);
+	/* Do not set IEEE80211_HW_HOST_BROADCAST_PS_BUFFERING: USB has no
+	 * hardware TBTT/beacondone interrupt to release buffered bc/mc frames
+	 * deterministically after a DTIM beacon.
+	 */
+	wiphy->interface_modes = BIT(NL80211_IFTYPE_STATION) |
+				 BIT(NL80211_IFTYPE_AP);
 	wiphy->flags |= WIPHY_FLAG_SUPPORTS_TDLS;
 
 	wiphy_ext_feature_set(wiphy, NL80211_EXT_FEATURE_CQM_RSSI_LIST);
@@ -618,6 +623,7 @@ int mt7601u_register_device(struct mt7601u_dev *dev)
 
 	INIT_DELAYED_WORK(&dev->mac_work, mt7601u_mac_work);
 	INIT_DELAYED_WORK(&dev->stat_work, mt7601u_tx_stat);
+	INIT_WORK(&dev->ap_beacon_work, mt7601u_ap_beacon_work);
 
 	ret = ieee80211_register_hw(hw);
 	if (ret)
diff --git a/drivers/net/wireless/mediatek/mt7601u/mac.c b/drivers/net/wireless/mediatek/mt7601u/mac.c
index 319c96446..2cd5ceb57 100644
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
 	u32 val;
 
@@ -280,6 +282,7 @@ void mt7601u_mac_config_tsf(struct mt7601u_dev *dev, bool enable, int interval)
 		 MT_BEACON_TIME_CFG_TBTT_EN);
 
 	if (!enable) {
+		val &= ~MT_BEACON_TIME_CFG_BEACON_TX;
 		mt7601u_wr(dev, MT_BEACON_TIME_CFG, val);
 		return;
 	}
@@ -290,12 +293,164 @@ void mt7601u_mac_config_tsf(struct mt7601u_dev *dev, bool enable, int interval)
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
 
+int mt7601u_mac_write_beacon(struct mt7601u_dev *dev,
+			     struct ieee80211_vif *vif)
+{
+	struct mt76_vif *mvif = (struct mt76_vif *)vif->drv_priv;
+	struct ieee80211_tx_info *info;
+	struct mt76_txwi txwi = {};
+	struct sk_buff *skb;
+	u32 orig_reg, bcn_addr;
+	u16 rate_ctl;
+	int total_len, ret;
+	u8 nss;
+
+	skb = ieee80211_beacon_get_template(dev->hw, vif, NULL, 0);
+	if (!skb)
+		return -ENOENT;
+
+	total_len = round_up(sizeof(txwi) + skb->len, 4);
+	if (total_len > MT7601U_BCN_SLOT_SIZE) {
+		dev_warn_once(dev->dev, "Beacon frame too large (%d bytes)\n",
+			      total_len);
+		dev_kfree_skb_any(skb);
+		return -E2BIG;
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
+		return 0;
+	}
+
+	dev->last_beacon_len = 0;
+	memcpy(dev->last_beacon, &txwi, sizeof(txwi));
+	memcpy(dev->last_beacon + sizeof(txwi), skb->data, skb->len);
+	memset(dev->last_beacon + sizeof(txwi) + skb->len, 0,
+	       total_len - sizeof(txwi) - skb->len);
+	dev_kfree_skb_any(skb);
+
+	if (test_bit(MT7601U_STATE_REMOVED, &dev->state))
+		return -ENODEV;
+
+	bcn_addr = dev->beacon_offsets[mvif->idx];
+	orig_reg = mt7601u_rr(dev, MT_BEACON_TIME_CFG);
+	if (orig_reg == ~0U)
+		return -EIO;
+
+	if (orig_reg & MT_BEACON_TIME_CFG_BEACON_TX)
+		mt7601u_wr(dev, MT_BEACON_TIME_CFG,
+			   orig_reg & ~MT_BEACON_TIME_CFG_BEACON_TX);
+
+	ret = mt7601u_burst_write_raw(dev, bcn_addr, dev->last_beacon,
+				      total_len);
+	if (ret)
+		return ret;
+
+	if ((orig_reg & MT_BEACON_TIME_CFG_BEACON_TX) ||
+	    dev->ap_beacon_enabled)
+		mt7601u_wr(dev, MT_BEACON_TIME_CFG,
+			   orig_reg | MT_BEACON_TIME_CFG_BEACON_TX);
+
+	dev->last_beacon_len = total_len;
+	return 0;
+}
+
+static void mt7601u_mac_clear_beacon(struct mt7601u_dev *dev,
+				     struct ieee80211_vif *vif)
+{
+	struct mt76_vif *mvif = (struct mt76_vif *)vif->drv_priv;
+	static const u8 zero_txwi[sizeof(struct mt76_txwi)] = {};
+
+	mt7601u_burst_write_raw(dev, dev->beacon_offsets[mvif->idx], zero_txwi,
+				sizeof(zero_txwi));
+}
+
+void mt7601u_mac_set_beacon_enable(struct mt7601u_dev *dev,
+				   struct ieee80211_vif *vif, bool enable)
+{
+	int interval = vif->bss_conf.beacon_int ?: 100;
+	const u8 *bssid;
+	u32 val;
+
+	if (enable) {
+		bssid = (vif->bss_conf.bssid &&
+			 !is_zero_ether_addr(vif->bss_conf.bssid)) ?
+			vif->bss_conf.bssid : vif->addr;
+		mt7601u_addr_wr(dev, MT_MAC_BSSID_DW0, bssid);
+
+		interval = clamp_t(int, interval, 1,
+				   FIELD_MAX(MT_BEACON_TIME_CFG_INTVAL) >> 4);
+
+		dev->last_beacon_len = 0;
+		if (mt7601u_mac_write_beacon(dev, vif))
+			return;
+
+		val = mt7601u_rr(dev, MT_BEACON_TIME_CFG);
+		if (val == ~0U)
+			return;
+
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
+		dev->ap_vif = vif;
+		WRITE_ONCE(dev->ap_beacon_enabled, true);
+	} else {
+		WRITE_ONCE(dev->ap_beacon_enabled, false);
+		if (dev->ap_vif == vif)
+			dev->ap_vif = NULL;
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
+					       ap_beacon_work);
+
+	mutex_lock(&dev->mutex);
+	if (dev->ap_beacon_enabled && dev->ap_vif &&
+	    !test_bit(MT7601U_STATE_REMOVED, &dev->state))
+		mt7601u_mac_write_beacon(dev, dev->ap_vif);
+	mutex_unlock(&dev->mutex);
+}
+
 static void mt7601u_check_mac_err(struct mt7601u_dev *dev)
 {
 	u32 val = mt7601u_rr(dev, 0x10f4);
@@ -465,7 +620,8 @@ mt7601u_rx_is_our_beacon(struct mt7601u_dev *dev, u8 *data)
 {
 	struct ieee80211_hdr *hdr = (struct ieee80211_hdr *)data;
 
-	return ieee80211_is_beacon(hdr->frame_control) &&
+	return !is_zero_ether_addr(dev->ap_bssid) &&
+		ieee80211_is_beacon(hdr->frame_control) &&
 		ether_addr_equal(hdr->addr2, dev->ap_bssid);
 }
 
diff --git a/drivers/net/wireless/mediatek/mt7601u/main.c b/drivers/net/wireless/mediatek/mt7601u/main.c
index 9e471f0a1..cc03d26ba 100644
--- a/drivers/net/wireless/mediatek/mt7601u/main.c
+++ b/drivers/net/wireless/mediatek/mt7601u/main.c
@@ -32,6 +32,14 @@ static void mt7601u_stop(struct ieee80211_hw *hw, bool suspend)
 {
 	struct mt7601u_dev *dev = hw->priv;
 
+	mutex_lock(&dev->mutex);
+	WRITE_ONCE(dev->ap_beacon_enabled, false);
+	dev->ap_vif = NULL;
+	dev->last_beacon_len = 0;
+	mutex_unlock(&dev->mutex);
+
+	cancel_work_sync(&dev->ap_beacon_work);
+
 	mutex_lock(&dev->mutex);
 
 	cancel_delayed_work_sync(&dev->cal_work);
@@ -65,6 +73,13 @@ static int mt7601u_add_interface(struct ieee80211_hw *hw,
 	mvif->group_wcid.idx = wcid;
 	mvif->group_wcid.hw_key_idx = -1;
 
+	if (vif->type == NL80211_IFTYPE_AP) {
+		spin_lock_bh(&dev->con_mon_lock);
+		eth_zero_addr(dev->ap_bssid);
+		spin_unlock_bh(&dev->con_mon_lock);
+		mt7601u_addr_wr(dev, MT_MAC_BSSID_DW0, vif->addr);
+	}
+
 	return 0;
 }
 
@@ -75,6 +90,18 @@ static void mt7601u_remove_interface(struct ieee80211_hw *hw,
 	struct mt76_vif *mvif = (struct mt76_vif *) vif->drv_priv;
 	unsigned int wcid = mvif->group_wcid.idx;
 
+	if (vif->type == NL80211_IFTYPE_AP) {
+		static const u8 zero_bssid[ETH_ALEN] = {};
+
+		mutex_lock(&dev->mutex);
+		mt7601u_mac_set_beacon_enable(dev, vif, false);
+		if (!test_bit(MT7601U_STATE_REMOVED, &dev->state))
+			mt7601u_addr_wr(dev, MT_MAC_BSSID_DW0, zero_bssid);
+		mutex_unlock(&dev->mutex);
+
+		cancel_work_sync(&dev->ap_beacon_work);
+	}
+
 	dev->wcid_mask[wcid / BITS_PER_LONG] &= ~BIT(wcid % BITS_PER_LONG);
 }
 
@@ -135,10 +162,11 @@ mt7601u_bss_info_changed(struct ieee80211_hw *hw, struct ieee80211_vif *vif,
 			 struct ieee80211_bss_conf *info, u64 changed)
 {
 	struct mt7601u_dev *dev = hw->priv;
+	bool stop_ap_work = false;
 
 	mutex_lock(&dev->mutex);
 
-	if (changed & BSS_CHANGED_ASSOC)
+	if (changed & BSS_CHANGED_ASSOC && vif->type != NL80211_IFTYPE_AP)
 		mt7601u_phy_con_cal_onoff(dev, info);
 
 	if (changed & BSS_CHANGED_BSSID) {
@@ -148,8 +176,9 @@ mt7601u_bss_info_changed(struct ieee80211_hw *hw, struct ieee80211_vif *vif,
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
@@ -160,10 +189,29 @@ mt7601u_bss_info_changed(struct ieee80211_hw *hw, struct ieee80211_vif *vif,
 		mt7601u_wr(dev, MT_LG_FBK_CFG1, 0x00002100);
 	}
 
-	if (changed & BSS_CHANGED_BEACON_INT &&
-	    info->bssid && !is_zero_ether_addr(info->bssid) &&
-	    info->beacon_int > 0)
-		mt7601u_mac_config_tsf(dev, true, info->beacon_int);
+	if (changed & BSS_CHANGED_BEACON_INT && info->beacon_int > 0) {
+		if (vif->type == NL80211_IFTYPE_AP) {
+			if (!(changed & BSS_CHANGED_BEACON_ENABLED) &&
+			    dev->ap_beacon_enabled)
+				mt7601u_mac_config_tsf(dev, true, true,
+						       info->beacon_int);
+		} else if (info->bssid && !is_zero_ether_addr(info->bssid)) {
+			mt7601u_mac_config_tsf(dev, true, false,
+					       info->beacon_int);
+		}
+	}
+
+	if (vif->type == NL80211_IFTYPE_AP) {
+		if (changed & BSS_CHANGED_BEACON_ENABLED) {
+			mt7601u_mac_set_beacon_enable(dev, vif,
+						      info->enable_beacon);
+			if (!info->enable_beacon)
+				stop_ap_work = true;
+		} else if (changed & BSS_CHANGED_BEACON &&
+			   dev->ap_beacon_enabled) {
+			mt7601u_mac_write_beacon(dev, vif);
+		}
+	}
 
 	if (changed & BSS_CHANGED_HT || changed & BSS_CHANGED_ERP_CTS_PROT)
 		mt7601u_mac_set_protection(dev, info->use_cts_prot,
@@ -179,10 +227,13 @@ mt7601u_bss_info_changed(struct ieee80211_hw *hw, struct ieee80211_vif *vif,
 			       MT_BKOFF_SLOT_CFG_SLOTTIME, slottime);
 	}
 
-	if (changed & BSS_CHANGED_ASSOC)
+	if (changed & BSS_CHANGED_ASSOC && vif->type != NL80211_IFTYPE_AP)
 		mt7601u_phy_recalibrate_after_assoc(dev);
 
 	mutex_unlock(&dev->mutex);
+
+	if (stop_ap_work)
+		cancel_work_sync(&dev->ap_beacon_work);
 }
 
 static int
@@ -257,6 +308,18 @@ mt7601u_sta_remove(struct ieee80211_hw *hw, struct ieee80211_vif *vif,
 	return 0;
 }
 
+static int
+mt7601u_set_tim(struct ieee80211_hw *hw, struct ieee80211_sta *sta, bool set)
+{
+	struct mt7601u_dev *dev = hw->priv;
+
+	if (READ_ONCE(dev->ap_beacon_enabled) &&
+	    !test_bit(MT7601U_STATE_REMOVED, &dev->state))
+		ieee80211_queue_work(dev->hw, &dev->ap_beacon_work);
+
+	return 0;
+}
+
 static void
 mt7601u_sta_notify(struct ieee80211_hw *hw, struct ieee80211_vif *vif,
 		   enum sta_notify_cmd cmd, struct ieee80211_sta *sta)
@@ -424,6 +487,7 @@ const struct ieee80211_ops mt7601u_ops = {
 	.sta_add = mt7601u_sta_add,
 	.sta_remove = mt7601u_sta_remove,
 	.sta_notify = mt7601u_sta_notify,
+	.set_tim = mt7601u_set_tim,
 	.set_key = mt7601u_set_key,
 	.conf_tx = mt7601u_conf_tx,
 	.sw_scan_start = mt7601u_sw_scan,
diff --git a/drivers/net/wireless/mediatek/mt7601u/mcu.c b/drivers/net/wireless/mediatek/mt7601u/mcu.c
index bad6ca821..519ae7f5b 100644
--- a/drivers/net/wireless/mediatek/mt7601u/mcu.c
+++ b/drivers/net/wireless/mediatek/mt7601u/mcu.c
@@ -265,6 +265,44 @@ int mt7601u_burst_write_regs(struct mt7601u_dev *dev, u32 offset,
 					data + cnt, n - cnt);
 }
 
+int mt7601u_burst_write_raw(struct mt7601u_dev *dev, u32 offset,
+			    const void *data, int len)
+{
+	const int max_bytes_per_cmd = INBAND_PACKET_MAX_LEN - 4;
+	const u8 *buf = data;
+	struct sk_buff *skb;
+	int cnt, ret;
+
+	if (WARN_ON_ONCE((offset & 3) || (len & 3) || len < 0))
+		return -EINVAL;
+
+	while (len > 0) {
+		if (test_bit(MT7601U_STATE_REMOVED, &dev->state))
+			return -ENODEV;
+
+		cnt = min(max_bytes_per_cmd, len);
+
+		skb = alloc_skb(MT_DMA_HDR_LEN + 4 + cnt + 4, GFP_KERNEL);
+		if (!skb)
+			return -ENOMEM;
+		skb_reserve(skb, MT_DMA_HDR_LEN);
+
+		skb_put_le32(skb, MT_MCU_MEMMAP_WLAN + offset);
+		skb_put_data(skb, buf, cnt);
+
+		ret = mt7601u_mcu_msg_send(dev, skb, CMD_BURST_WRITE,
+					   cnt == len);
+		if (ret)
+			return ret;
+
+		offset += cnt;
+		buf += cnt;
+		len -= cnt;
+	}
+
+	return 0;
+}
+
 struct mt76_fw_header {
 	__le32 ilm_len;
 	__le32 dlm_len;
diff --git a/drivers/net/wireless/mediatek/mt7601u/mt7601u.h b/drivers/net/wireless/mediatek/mt7601u/mt7601u.h
index 118d43707..512529873 100644
--- a/drivers/net/wireless/mediatek/mt7601u/mt7601u.h
+++ b/drivers/net/wireless/mediatek/mt7601u/mt7601u.h
@@ -31,6 +31,7 @@
 #define MT_USB_AGGR_TIMEOUT		0x80 /* * 33ns */
 #define MT_RX_ORDER			3
 #define MT_RX_URB_SIZE			(PAGE_SIZE << MT_RX_ORDER)
+#define MT7601U_BCN_SLOT_SIZE		512
 
 struct mt7601u_dma_buf {
 	struct urb *urb;
@@ -148,6 +149,12 @@ DECLARE_EWMA(rssi, 10, 4);
  *			(accesses to RF and BBP).
  * @hw_atomic_mutex:	ensures exclusive access to HW during critical
  *			operations (power management, channel switch).
+ * @ap_beacon_work:	work item for event-driven AP TIM beacon updates.
+ * @ap_vif:		active AP interface, protected by @mutex.
+ * @ap_beacon_enabled:	whether hardware AP beaconing is currently active.
+ * @last_beacon:	cached TXWI and beacon payload for duplicate
+ *			suppression.
+ * @last_beacon_len:	byte length of @last_beacon, or 0 when invalid.
  */
 struct mt7601u_dev {
 	struct ieee80211_hw *hw;
@@ -166,6 +173,12 @@ struct mt7601u_dev {
 
 	struct delayed_work cal_work;
 	struct delayed_work mac_work;
+	struct work_struct ap_beacon_work;
+
+	struct ieee80211_vif *ap_vif;
+	bool ap_beacon_enabled;
+	u8 last_beacon[MT7601U_BCN_SLOT_SIZE] __aligned(4);
+	u16 last_beacon_len;
 
 	struct workqueue_struct *stat_wq;
 	struct delayed_work stat_work;
@@ -327,6 +340,8 @@ int mt7601u_write_reg_pairs(struct mt7601u_dev *dev, u32 base,
 			    const struct mt76_reg_pair *data, int len);
 int mt7601u_burst_write_regs(struct mt7601u_dev *dev, u32 offset,
 			     const u32 *data, int n);
+int mt7601u_burst_write_raw(struct mt7601u_dev *dev, u32 offset,
+			    const void *data, int len);
 void mt7601u_addr_wr(struct mt7601u_dev *dev, const u32 offset, const u8 *addr);
 
 /* Init */
@@ -359,7 +374,13 @@ void mt7601u_mac_work(struct work_struct *work);
 void mt7601u_mac_set_protection(struct mt7601u_dev *dev, bool legacy_prot,
 				int ht_mode);
 void mt7601u_mac_set_short_preamble(struct mt7601u_dev *dev, bool short_preamb);
-void mt7601u_mac_config_tsf(struct mt7601u_dev *dev, bool enable, int interval);
+void mt7601u_mac_config_tsf(struct mt7601u_dev *dev, bool enable, bool ap,
+			    int interval);
+int mt7601u_mac_write_beacon(struct mt7601u_dev *dev,
+			     struct ieee80211_vif *vif);
+void mt7601u_mac_set_beacon_enable(struct mt7601u_dev *dev,
+				   struct ieee80211_vif *vif, bool enable);
+void mt7601u_ap_beacon_work(struct work_struct *work);
 void
 mt7601u_mac_wcid_setup(struct mt7601u_dev *dev, u8 idx, u8 vif_idx, u8 *mac);
 void mt7601u_mac_set_ampdu_factor(struct mt7601u_dev *dev);
diff --git a/drivers/net/wireless/mediatek/mt7601u/tx.c b/drivers/net/wireless/mediatek/mt7601u/tx.c
index 5aeeac0dd..7aa8917bf 100644
--- a/drivers/net/wireless/mediatek/mt7601u/tx.c
+++ b/drivers/net/wireless/mediatek/mt7601u/tx.c
@@ -133,13 +133,17 @@ mt7601u_push_txwi(struct mt7601u_dev *dev, struct sk_buff *skb,
 {
 	struct ieee80211_tx_info *info = IEEE80211_SKB_CB(skb);
 	struct ieee80211_tx_rate *rate = &info->control.rates[0];
+	struct ieee80211_hdr *hdr = (struct ieee80211_hdr *)skb->data;
 	struct mt76_txwi *txwi;
 	unsigned long flags;
-	bool is_probe;
+	bool is_probe, is_ts;
 	u32 pkt_id;
 	u16 rate_ctl;
 	u8 nss;
 
+	is_ts = ieee80211_is_probe_resp(hdr->frame_control) ||
+		ieee80211_is_beacon(hdr->frame_control);
+
 	txwi = skb_push(skb, sizeof(struct mt76_txwi));
 	memset(txwi, 0, sizeof(*txwi));
 
@@ -160,7 +164,8 @@ mt7601u_push_txwi(struct mt7601u_dev *dev, struct sk_buff *skb,
 	if (info->flags & IEEE80211_TX_CTL_ASSIGN_SEQ)
 		txwi->ack_ctl |= MT_TXWI_ACK_CTL_NSEQ;
 
-	if ((info->flags & IEEE80211_TX_CTL_AMPDU) && sta) {
+	if ((info->flags & IEEE80211_TX_CTL_AMPDU) && sta &&
+	    wcid->idx != 0xff) {
 		u8 ba_size = IEEE80211_MIN_AMPDU_BUF;
 
 		ba_size <<= sta->deflink.ht_cap.ampdu_factor;
@@ -177,6 +182,9 @@ mt7601u_push_txwi(struct mt7601u_dev *dev, struct sk_buff *skb,
 			txwi->flags = 0;
 	}
 
+	if (is_ts)
+		txwi->flags |= cpu_to_le16(MT_TXWI_FLAGS_TS);
+
 	txwi->wcid = wcid->idx;
 
 	is_probe = !!(info->flags & IEEE80211_TX_CTL_RATE_CTRL_PROBE);
@@ -194,6 +202,7 @@ void mt7601u_tx(struct ieee80211_hw *hw, struct ieee80211_tx_control *control,
 	struct mt7601u_dev *dev = hw->priv;
 	struct ieee80211_vif *vif = info->control.vif;
 	struct ieee80211_sta *sta = control->sta;
+	struct ieee80211_hdr *hdr;
 	struct mt76_sta *msta = NULL;
 	struct mt76_wcid *wcid = dev->mon_wcid;
 	struct mt76_txwi *txwi;
@@ -217,6 +226,12 @@ void mt7601u_tx(struct ieee80211_hw *hw, struct ieee80211_tx_control *control,
 		wcid = &mvif->group_wcid;
 	}
 
+	hdr = (struct ieee80211_hdr *)skb->data;
+	if (!info->control.hw_key &&
+	    (!sta || wcid->hw_key_idx != 0xff) &&
+	    ieee80211_has_protected(hdr->frame_control))
+		wcid = dev->mon_wcid;
+
 	txwi = mt7601u_push_txwi(dev, skb, sta, wcid, pkt_len);
 
 	if (mt7601u_dma_enqueue_tx(dev, skb, wcid, hw_q))

-- 
2.56.1

