From: Christopher Griffin <christophergriffin05@gmail.com>
Date: Wed, 23 Dec 2026 11:22:07 -0600
Subject: [PATCH mt76] wifi: mt76: mt7915: report lost frames of a station
 to mac80211
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261223-b4-mt7915-report-lost-frames-v1-1-22fe48c6b5d9@gmail.com>
X-B4-Tracking: v=1; b=H4sIAD4DLGsC/yXMQQrCMBCF4auUWTtgRm2MVykukjrRiG3KTFqE0
 rsbdfk/eN8KypJY4dKsILwkTXmsYXYN9A8/3hnTrTbQnlpDdMBwxKFYZ04oPGUp+MpaMIofWNF
 bE8yZHEfroBKTcEzvH99BvbVw/a86hyf35SvDtn0AHsxPvIYAAAA=
X-Change-ID: 20261223-b4-mt7915-report-lost-frames-a71b1829ef79
To: Felix Fietkau <nbd@nbd.name>, Lorenzo Bianconi <lorenzo@kernel.org>, 
 Ryder Lee <ryder.lee@mediatek.com>
Cc: Shayne Chen <shayne.chen@mediatek.com>, 
 Sean Wang <sean.wang@mediatek.com>, linux-wireless@vger.kernel.org, 
 linux-mediatek@lists.infradead.org, linux-kernel@vger.kernel.org, 
 Christopher Griffin <christophergriffin05@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798046526; l=5773;
 i=christophergriffin05@gmail.com; s=20261024; h=from:subject:message-id;
 bh=P29Hm1W3GUpW2HkY56O2//fi8DOjPryH4xljDTyTVfY=;
 b=3zCrqLGHhqfDnrbGEgp6+LUUPz9xtliHUoEEt9THwpBN9+FFtKimAiJUP6jo6xzOz8ZDiZ7gg
 Y5cQ2vSFNyxAZ0WzWuovODXSn9nG3Yacn3ONKJfemBsTpSLKrgB4CQ7
X-Developer-Key: i=christophergriffin05@gmail.com; a=ed25519;
 pk=oa9tkTNpiGoFWdGvpDHXLSobApmsh9BfrJRJrRJAvWA=
X-Endpoint-Received: by B4 Relay for christophergriffin05@gmail.com/20261024 with auth_id=1309
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A station that leaves without a deauthentication, as when it roams to an
AP of another make or walks out of range, stays associated on mt7915
until hostapd's inactivity timer ends, five minutes by default. All that
time the AP sends to it at the lowest rates, each frame with all its
retries.

mac80211 has a check for this: after 50 lost frames in a row, and a second
without an ACK, it tells hostapd, which drops the station ("disconnected
due to excessive missing ACKs"). On mt7915 it does not see the data
frames. The driver gets the result of each MPDU in the TX free event, but
only adds it to its own counters. mt7603 and mt7615 report it with
ieee80211_tx_status_noskb().

Do the same from the TX free event: one status for each station in the
event, with an ACK if any of its MPDUs was acknowledged. A failed
aggregate then counts as one lost frame and not as many.

mac80211 leaves sleeping stations out of the check, but it does not know
which stations sleep on mt7915: the firmware buffers for them and tells
only the driver. So do not report what a sleeping station did not
acknowledge.

With WED the driver does not see the result of the offloaded frames, so
nothing changes there.

Tested on an OpenWrt One (MT7981, WED off) with Linux 6.18 and mt76
2026-10-28 as in OpenWrt, with stations that roam to another AP without a
deauthentication. They are now dropped 5 to 16 seconds after they came,
on 2.4 GHz and on 5 GHz. Before, they stayed for five minutes. No station
that was present was dropped. No station slept while it lost frames during
the test, so the check for sleeping stations has not been exercised. On
this tree the patch is compile-tested only.

This patch and message were written with Claude, an AI coding assistant.

Fixes: e57b7901469f ("mt76: add mac80211 driver for MT7915 PCIe-based chipsets")
Signed-off-by: Christopher Griffin <christophergriffin05@gmail.com>
---
mt7996 has the same gap: its TX free handler counts the failed MPDUs and
does not report them, and the firmware's power-save state does not reach
mac80211 (https://github.com/openwrt/mt76/issues/1196). I have no such
hardware to test on, so this patch leaves it alone.
---
 drivers/net/wireless/mediatek/mt76/mt7915/mac.c | 47 ++++++++++++++++++++++---
 1 file changed, 42 insertions(+), 5 deletions(-)

diff --git a/drivers/net/wireless/mediatek/mt76/mt7915/mac.c b/drivers/net/wireless/mediatek/mt76/mt7915/mac.c
index e9b1704d12897..89c02b0f977b9 100644
--- a/drivers/net/wireless/mediatek/mt76/mt7915/mac.c
+++ b/drivers/net/wireless/mediatek/mt76/mt7915/mac.c
@@ -866,6 +866,30 @@ mt7915_mac_tx_free_done(struct mt7915_dev *dev,
 	}
 }
 
+/* mac80211 tells hostapd to drop a station that has gone away once enough
+ * frames in a row were lost. Feed it one status per station and event. It
+ * does not know which stations sleep (the firmware buffers for them), so
+ * leave out what a sleeping station did not acknowledge.
+ */
+static void
+mt7915_mac_report_ack(struct mt7915_dev *dev, struct ieee80211_sta *sta,
+		      struct mt76_wcid *wcid, bool acked)
+{
+	struct ieee80211_tx_info info = {};
+
+	if (!acked && test_bit(MT_WCID_FLAG_PS, &wcid->flags))
+		return;
+
+	info.status.rates[0].idx = -1;
+	if (acked)
+		info.flags |= IEEE80211_TX_STAT_ACK;
+
+	spin_lock_bh(&dev->mt76.rx_lock);
+	ieee80211_tx_status_noskb(mt76_phy_hw(&dev->mt76, wcid->phy_idx), sta,
+				  &info);
+	spin_unlock_bh(&dev->mt76.rx_lock);
+}
+
 static void
 mt7915_mac_tx_free(struct mt7915_dev *dev, void *data, int len)
 {
@@ -876,6 +900,7 @@ mt7915_mac_tx_free(struct mt7915_dev *dev, void *data, int len)
 	struct ieee80211_sta *sta = NULL;
 	struct mt76_wcid *wcid = NULL;
 	LIST_HEAD(free_list);
+	bool acked = false, lost = false;
 	void *end = data + len;
 	bool v3, wake = false;
 	u16 total, count = 0;
@@ -903,6 +928,11 @@ mt7915_mac_tx_free(struct mt7915_dev *dev, void *data, int len)
 			struct mt7915_sta *msta;
 			u16 idx;
 
+			if (sta && (acked || lost))
+				mt7915_mac_report_ack(dev, sta, wcid, acked);
+			acked = false;
+			lost = false;
+
 			idx = FIELD_GET(MT_TX_FREE_WLAN_ID, info);
 			wcid = mt76_wcid_ptr(dev, idx);
 			sta = wcid_to_sta(wcid);
@@ -915,18 +945,22 @@ mt7915_mac_tx_free(struct mt7915_dev *dev, void *data, int len)
 		}
 
 		if (!mtk_wed_device_active(&mdev->mmio.wed) && wcid) {
-			u32 tx_retries = 0, tx_failed = 0, count;
+			u32 tx_retries = 0, tx_failed = 0, count, stat;
 
 			if (v3 && (info & MT_TX_FREE_MPDU_HEADER_V3)) {
 				count = FIELD_GET(MT_TX_FREE_COUNT_V3, info);
+				stat = FIELD_GET(MT_TX_FREE_STAT_V3, info);
 				tx_retries = count ? count - 1 : 0;
-				tx_failed = tx_retries +
-					!!FIELD_GET(MT_TX_FREE_STAT_V3, info);
+				tx_failed = tx_retries + !!stat;
+				acked |= !stat;
+				lost |= !!stat;
 			} else if (!v3 && (info & MT_TX_FREE_MPDU_HEADER)) {
 				count = FIELD_GET(MT_TX_FREE_COUNT, info);
+				stat = FIELD_GET(MT_TX_FREE_STAT, info);
 				tx_retries = count ? count - 1 : 0;
-				tx_failed = tx_retries +
-					!!FIELD_GET(MT_TX_FREE_STAT, info);
+				tx_failed = tx_retries + !!stat;
+				acked |= !stat;
+				lost |= !!stat;
 			}
 			wcid->stats.tx_retries += tx_retries;
 			wcid->stats.tx_failed += tx_failed;
@@ -952,6 +986,9 @@ mt7915_mac_tx_free(struct mt7915_dev *dev, void *data, int len)
 		}
 	}
 
+	if (sta && (acked || lost))
+		mt7915_mac_report_ack(dev, sta, wcid, acked);
+
 	mt7915_mac_tx_free_done(dev, &free_list, wake);
 }
 

---
base-commit: 73726e7bf8e67ff0c71e4034a23d16afb6412304
change-id: 20261223-b4-mt7915-report-lost-frames-a71b1829ef79

Best regards,
--  
Christopher Griffin <christophergriffin05@gmail.com>

