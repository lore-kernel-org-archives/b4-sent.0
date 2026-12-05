From: Maoyi Xie <maoyixie.tju@gmail.com>
Date: Sun, 06 Dec 2026 01:47:25 +0800
Subject: [PATCH mt76] wifi: mt76: mt7915: drop a first fragment without a
 station
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261206-mt7915-frag0-sta-v1-1-06f16f98e5b1@gmail.com>
X-B4-Tracking: v=1; b=H4sIACxOFGsC/2WMwQ7CIBBEf6XZs5sAiaD+ivGw4NJiIhqWGpOm/
 y7YY48z8+YtIFwSC1yGBQp/kqRXbkEfBggT5ZEx3VsGo4zVRll8VnfWR4yFRoVSCdmRdSYEMqc
 I7fYuHNP3r7xCoy3ctlZm/+BQu61znoTRF8ph6tXO23dY1x+9/taOogAAAA==
X-Change-ID: 20261206-mt7915-frag0-sta-e7a672cca28f
To: Lorenzo Bianconi <lorenzo@kernel.org>, 
 Ryder Lee <ryder.lee@mediatek.com>, Felix Fietkau <nbd@nbd.name>
Cc: Maoyi Xie <maoyixie.tju@gmail.com>, 
 linux-arm-kernel@lists.infradead.org, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 Matthias Brugger <matthias.bgg@gmail.com>, linux-wireless@vger.kernel.org, 
 linux-mediatek@lists.infradead.org, Shayne Chen <shayne.chen@mediatek.com>, 
 Sean Wang <sean.wang@mediatek.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796492845; l=1933;
 i=maoyixie.tju@gmail.com; s=20261205; h=from:subject:message-id;
 bh=/XpUvsxOpMPJbCIFDqMU3ByKZW5Su++M4iUUDWHwk+k=;
 b=mranRmoDKHgXeRePZE9ehahW+BWVj+Cf1axc1f+mn+yuba4er8Nc9UTzF0cjijEHVSOKOPwPH
 MQlMc3CQcbyAMH6hS+67hmayFMFT4KiRSswZZlfO91HW9IofCo2K83d
X-Developer-Key: i=maoyixie.tju@gmail.com; a=ed25519;
 pk=ydzJ0f1uQvj5L6EhJ06HNQgqdJc9AbK3VpVFt+TW8R8=
X-Endpoint-Received: by B4 Relay for maoyixie.tju@gmail.com/20261205 with auth_id=1755
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

For a unicast frame, mt7915_rx_get_wcid() returns the wcid of WLAN_IDX
unchecked. WLAN_IDX 0 is the global wcid, which mt7915_mac_fill_rx()
takes as a struct mt7915_sta. In the first fragment path, msta->vif
reads dev->mt76.wcid[0], which is not NULL.
mt76_connac2_reverse_frag0_hdr_trans() then fills addr1 and addr2 of the
802.11 header from other fields of struct mt76_dev. Without DS bits it
also copies the BSSID through a pointer read from that struct.

Require a station behind the wcid, as mt7921_mac_fill_rx() does.

Noticed during an LLM-assisted review of the first fragment path.
Reproduced in a userspace harness with WLAN_IDX 0. Not tested on
hardware.

Fixes: dc5399a50b45 ("mt76: reverse the first fragmented frame to 802.11")
Cc: stable@vger.kernel.org
Co-developed-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Maoyi Xie <maoyixie.tju@gmail.com>
---
I do not know whether the hardware ever reports WLAN_IDX 0 for a unicast
frame.

I used an LLM to help write the harness and this patch.
---
 drivers/net/wireless/mediatek/mt76/mt7915/mac.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/drivers/net/wireless/mediatek/mt76/mt7915/mac.c b/drivers/net/wireless/mediatek/mt76/mt7915/mac.c
index 2265f9adb336..20b2c6f98e9e 100644
--- a/drivers/net/wireless/mediatek/mt76/mt7915/mac.c
+++ b/drivers/net/wireless/mediatek/mt76/mt7915/mac.c
@@ -478,7 +478,7 @@ mt7915_mac_fill_rx(struct mt7915_dev *dev, struct sk_buff *skb,
 		struct ieee80211_vif *vif;
 		int err;
 
-		if (!msta || !msta->vif)
+		if (!msta || !msta->vif || !status->wcid->sta)
 			return -EINVAL;
 
 		vif = container_of((void *)msta->vif, struct ieee80211_vif,

---
base-commit: 58b6c16c5470af35b5342485b52d9dfd23e801a3
change-id: 20261206-mt7915-frag0-sta-e7a672cca28f

Best regards,
-- 
Maoyi Xie <maoyixie.tju@gmail.com>

