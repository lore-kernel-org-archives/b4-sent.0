From: Zichao-xu <xvzichao2333@gmail.com>
Date: Wed, 02 Dec 2026 16:52:36 +0900
Subject: [PATCH RFC 3/3] wifi: mt76: mt7996: wake a link that an MLO peer
 left with frames queued
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261202-rfc-v1-3-eff86f0bf9e6@gmail.com>
References: <20261202-rfc-v1-0-eff86f0bf9e6@gmail.com>
In-Reply-To: <20261202-rfc-v1-0-eff86f0bf9e6@gmail.com>
To: linux-wireless@vger.kernel.org
Cc: Felix Fietkau <nbd@nbd.name>, Lorenzo Bianconi <lorenzo@kernel.org>, 
 Ryder Lee <ryder.lee@mediatek.com>, Shayne Chen <shayne.chen@mediatek.com>, 
 Sean Wang <sean.wang@mediatek.com>, linux-mediatek@lists.infradead.org, 
 Zichao-xu <xvzichao2333@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796197954; l=4539;
 i=xvzichao2333@gmail.com; s=20261202; h=from:subject:message-id;
 bh=RwMZ4SEVls7VG19lSjz06TMco9rax7pcoizv1pblfYE=;
 b=HC3+t8yicaBmrOKnBUU4/A/AdKjogSCAQHMgGE9NzeU8VEry+Ssj0nj/JLnQKOI6Edhm4I4jf
 AOyFykvwQJGBkRpctC+1pwFXJu7LiqAyXBTmLlSzdWVnbaFlZWhtiG/
X-Developer-Key: i=xvzichao2333@gmail.com; a=ed25519;
 pk=4y2PCqVVaZTmU/wzky/gd6WColWnjFznkFN8fXd+GMI=
X-Endpoint-Received: by B4 Relay for xvzichao2333@gmail.com/20261202 with auth_id=1717
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

An MLO peer that moves to another link can leave frames in the LMAC queue
of the link it left, and the firmware holds them for as long as it
considers the peer dozing there. They count against the non-AQL limit
shared by all links of the peer, so the peer stops being served on every
link, including the one it is active on.

Seen on MT7996 with the previous patch applied: the peer was active on
5 GHz (unicast RX 70 ms before) and all of its TXQs pointed at the 5 GHz
wcid, but 36 frames were left in the AC3 PLE queue of its 2.4 GHz wcid
(head fid unchanged over 2 s, no RX on 2.4 GHz for 25 s). 37 non-AQL
frames were pending, so nothing was sent to the peer on 5 GHz either, and
the backlog in mac80211 grew until the station was disconnected.

From mac_work, look for MLO peer links that are in PS while the peer was
recently active on another link and at least MT_MAX_NON_AQL_PKT / 2
non-AQL frames are pending, and send STA_REC_PS_LEAVE for such a link, at
most once per second per link, so that the firmware sends or drops the
frames held there. mt7996_mcu_ps_leave() is already used to work around a
missed PS exit of 4-address peers.

Signed-off-by: Zichao-xu <xvzichao2333@gmail.com>
---
 drivers/net/wireless/mediatek/mt76/mt7996/mac.c    | 63 ++++++++++++++++++++++
 drivers/net/wireless/mediatek/mt76/mt7996/mt7996.h |  1 +
 2 files changed, 64 insertions(+)

diff --git a/drivers/net/wireless/mediatek/mt76/mt7996/mac.c b/drivers/net/wireless/mediatek/mt76/mt7996/mac.c
index d046fed..cad6430 100644
--- a/drivers/net/wireless/mediatek/mt76/mt7996/mac.c
+++ b/drivers/net/wireless/mediatek/mt76/mt7996/mac.c
@@ -3179,6 +3179,68 @@ void mt7996_mac_sta_rc_work(struct work_struct *work)
 	mutex_unlock(&dev->mt76.mutex);
 }
 
+/*
+ * An MLO peer that moves to another link can leave frames in the LMAC queue
+ * of the link it left, and the firmware holds them for as long as it
+ * considers the peer dozing there. They count against the non-AQL limit
+ * shared by all links of the peer, so the peer stops being served on every
+ * link. Ask the firmware to wake the left link, so those frames are sent or
+ * fail.
+ */
+static void
+mt7996_mac_mlo_ps_leave_check(struct mt7996_phy *phy)
+{
+	struct mt7996_dev *dev = phy->dev;
+	int i;
+
+	lockdep_assert_held(&dev->mt76.mutex);
+
+	for (i = 0; i < mt7996_wtbl_size(dev); i++) {
+		struct mt7996_sta_link *msta_link;
+		struct mt7996_vif_link *link;
+		struct ieee80211_sta *sta;
+		struct mt7996_sta *msta;
+		struct mt76_wcid *wcid;
+		u8 link_id, rx_id;
+
+		wcid = mt76_dereference(dev->mt76.wcid[i], &dev->mt76);
+		if (!wcid || wcid->phy_idx != phy->mt76->band_idx ||
+		    !test_bit(MT_WCID_FLAG_PS, &wcid->flags))
+			continue;
+
+		sta = wcid_to_sta(wcid);
+		if (!sta || !sta->mlo)
+			continue;
+
+		msta_link = container_of(wcid, struct mt7996_sta_link, wcid);
+		msta = msta_link->sta;
+		link_id = wcid->link_id;
+		if (!msta || !msta->vif ||
+		    link_id >= IEEE80211_MLD_MAX_NUM_LINKS)
+			continue;
+
+		rx_id = mt7996_sta_active_link(msta);
+		if (rx_id == IEEE80211_LINK_UNSPECIFIED || rx_id == link_id)
+			continue;
+
+		if (atomic_read(&mt76_wcid_primary(wcid)->non_aql_packets) <
+		    MT_MAX_NON_AQL_PKT / 2)
+			continue;
+
+		if (time_before(jiffies, msta->ps_leave_jiffies[link_id] + HZ))
+			continue;
+
+		link = (struct mt7996_vif_link *)
+			mt76_dereference(msta->vif->mt76.link[link_id],
+					 &dev->mt76);
+		if (!link)
+			continue;
+
+		msta->ps_leave_jiffies[link_id] = jiffies;
+		mt7996_mcu_ps_leave(dev, link, msta_link);
+	}
+}
+
 void mt7996_mac_work(struct work_struct *work)
 {
 	struct mt7996_phy *phy;
@@ -3191,6 +3253,7 @@ void mt7996_mac_work(struct work_struct *work)
 	mutex_lock(&mphy->dev->mutex);
 
 	mt76_update_survey(mphy);
+	mt7996_mac_mlo_ps_leave_check(phy);
 	if (++mphy->mac_work_count == 5) {
 		mphy->mac_work_count = 0;
 
diff --git a/drivers/net/wireless/mediatek/mt76/mt7996/mt7996.h b/drivers/net/wireless/mediatek/mt76/mt7996/mt7996.h
index e7d8c3c..48fa58d 100644
--- a/drivers/net/wireless/mediatek/mt76/mt7996/mt7996.h
+++ b/drivers/net/wireless/mediatek/mt76/mt7996/mt7996.h
@@ -329,6 +329,7 @@ struct mt7996_sta {
 	/* link and time of the last unicast frame received from the peer */
 	u8 last_rx_link;
 	unsigned long last_rx_jiffies;
+	unsigned long ps_leave_jiffies[IEEE80211_MLD_MAX_NUM_LINKS];
 	u8 conn_state;
 	u16 peer_mld_links;
 	u16 fw_mld_idx;

-- 
Git-157)

