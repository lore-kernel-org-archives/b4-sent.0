From: Veltos-Core <veltoscore@proton.me>
Date: Thu, 24 Dec 2026 00:02:56 +0800
Subject: [PATCH wireless-next v3 1/2] wifi: mt7601u: write
 MT_BEACON_TIME_CFG on TSF enable
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261224-mt7601u-ap-mode-v3-1-85e71a813470@proton.me>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798041777; l=3094;
 i=veltoscore@proton.me; s=20261208; h=from:subject:message-id;
 bh=HmXGkRAiMZcSbbNqoLVphIoSlGnISlM5y8X4/I/1kIU=;
 b=AG3oXhPEE/hGq+Sqf0Vn72HrrB7vLhiaA/umz9XrNYPk0LWju6Oy+egqMmjVB88bZfqcwwS5W
 K0EKDA4HbBpCLoK9RUQXnrXp48rZMn5vjGiu62DdawNo8ppW5lITa5v
X-Developer-Key: i=veltoscore@proton.me; a=ed25519;
 pk=eVwJgZqZkdElt45bqpJ//w9AtRhTrkiLwaeIzeV08QM=
X-Endpoint-Received: by B4 Relay for veltoscore@proton.me/20261208 with auth_id=1796
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When enabling the TSF timer in mt7601u_mac_config_tsf(), the updated
MT_BEACON_TIME_CFG value is computed in a local variable and never
written back to hardware.

Write the configured value to MT_BEACON_TIME_CFG and select STA
infrastructure sync mode (SYNC_MODE = 1) rather than free-running
AP mode (SYNC_MODE = 3) for the existing STA path.

Now that hardware writes actually take effect:
- Guard BSS_CHANGED_BEACON_INT on a non-zero BSSID and positive beacon
  interval so suspend/resume reconfiguration does not re-enable TSF on
  an unassociated STA interface immediately after BSS_CHANGED_BSSID
  disables it.
- Reject interval <= 0 on enable, clamp interval to the 16-bit 1/16 TU
  field limit (4095 TU) to avoid wraparound to zero, and skip writes on
  a failed (~0U) USB register read.

Fixes: c869f77d6abb ("add mt7601u driver")
Signed-off-by: Veltos-Core <veltoscore@proton.me>
---
 drivers/net/wireless/mediatek/mt7601u/mac.c  | 16 ++++++++++++++--
 drivers/net/wireless/mediatek/mt7601u/main.c |  4 +++-
 2 files changed, 17 insertions(+), 3 deletions(-)

diff --git a/drivers/net/wireless/mediatek/mt7601u/mac.c b/drivers/net/wireless/mediatek/mt7601u/mac.c
index ca9cf628e..319c96446 100644
--- a/drivers/net/wireless/mediatek/mt7601u/mac.c
+++ b/drivers/net/wireless/mediatek/mt7601u/mac.c
@@ -266,7 +266,14 @@ void mt7601u_mac_set_short_preamble(struct mt7601u_dev *dev, bool short_preamb)
 
 void mt7601u_mac_config_tsf(struct mt7601u_dev *dev, bool enable, int interval)
 {
-	u32 val = mt7601u_rr(dev, MT_BEACON_TIME_CFG);
+	u32 val;
+
+	if (enable && interval <= 0)
+		return;
+
+	val = mt7601u_rr(dev, MT_BEACON_TIME_CFG);
+	if (val == ~0U)
+		return;
 
 	val &= ~(MT_BEACON_TIME_CFG_TIMER_EN |
 		 MT_BEACON_TIME_CFG_SYNC_MODE |
@@ -277,11 +284,16 @@ void mt7601u_mac_config_tsf(struct mt7601u_dev *dev, bool enable, int interval)
 		return;
 	}
 
+	interval = min_t(int, interval,
+			 FIELD_MAX(MT_BEACON_TIME_CFG_INTVAL) >> 4);
+
 	val &= ~MT_BEACON_TIME_CFG_INTVAL;
 	val |= FIELD_PREP(MT_BEACON_TIME_CFG_INTVAL, interval << 4) |
 		MT_BEACON_TIME_CFG_TIMER_EN |
-		MT_BEACON_TIME_CFG_SYNC_MODE |
+		FIELD_PREP(MT_BEACON_TIME_CFG_SYNC_MODE, 1) |
 		MT_BEACON_TIME_CFG_TBTT_EN;
+
+	mt7601u_wr(dev, MT_BEACON_TIME_CFG, val);
 }
 
 static void mt7601u_check_mac_err(struct mt7601u_dev *dev)
diff --git a/drivers/net/wireless/mediatek/mt7601u/main.c b/drivers/net/wireless/mediatek/mt7601u/main.c
index 05ba43e19..9e471f0a1 100644
--- a/drivers/net/wireless/mediatek/mt7601u/main.c
+++ b/drivers/net/wireless/mediatek/mt7601u/main.c
@@ -160,7 +160,9 @@ mt7601u_bss_info_changed(struct ieee80211_hw *hw, struct ieee80211_vif *vif,
 		mt7601u_wr(dev, MT_LG_FBK_CFG1, 0x00002100);
 	}
 
-	if (changed & BSS_CHANGED_BEACON_INT)
+	if (changed & BSS_CHANGED_BEACON_INT &&
+	    info->bssid && !is_zero_ether_addr(info->bssid) &&
+	    info->beacon_int > 0)
 		mt7601u_mac_config_tsf(dev, true, info->beacon_int);
 
 	if (changed & BSS_CHANGED_HT || changed & BSS_CHANGED_ERP_CTS_PROT)

-- 
2.56.1

