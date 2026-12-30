From: Christoph Krapp <achterin@gmail.com>
Date: Wed, 30 Dec 2026 17:20:11 +0100
Subject: [PATCH mt76] wifi: mt76: mt7915: keep the bitrate mask over a full
 chip reset
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261230-mt7915-bitrate-v1-1-7ce49dbcdc5e@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yWMQQrCMBBFr1Jm7WATa0SvUlxkkqkdwSiZKELp3
 U3q8j3e/wsoZ2GFS7dA5o+oPFMFs+sgzD7dGCVWBttbZ+yhx0c5nc0RSUr2hTGwjYaGyXk7QB2
 9Mk/y3Q5HqK2D69/qm+4cSvtqHXllpOxTmJtKFPdbva4/AoAF+pMAAAA=
X-Change-ID: 20261230-mt7915-bitrate-ce2d1b4f6a24
To: Felix Fietkau <nbd@nbd.name>, Lorenzo Bianconi <lorenzo@kernel.org>, 
 Ryder Lee <ryder.lee@mediatek.com>
Cc: Shayne Chen <shayne.chen@mediatek.com>, 
 Sean Wang <sean.wang@mediatek.com>, linux-wireless@vger.kernel.org, 
 linux-mediatek@lists.infradead.org, Christoph Krapp <achterin@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798647613; l=3309;
 i=achterin@gmail.com; s=20261228; h=from:subject:message-id;
 bh=DodpMLdejpBKSOIBstDjeYJoYdFRZUhn6sLfnXdybeM=;
 b=WtUN/3rXsZkiWuD5TfvOO2BOIVgrAdAwpTnW9Mrc2rqptZ6y3buuHcfhi3CoG8d7346ux0NVT
 7Zq3PNJ0PEZBG0fykOUHyR341jLHwLlvIdOu/AhpiGkEkbr/BsPbQC9
X-Developer-Key: i=achterin@gmail.com; a=ed25519;
 pk=9L4CrZCPWHcNu/C6ylT1u733Wn02NIbhnh/RsIJjeW4=
X-Endpoint-Received: by B4 Relay for achterin@gmail.com/20261228 with auth_id=2023
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

After a full chip reset, mac80211 adds the interfaces again, but does not
call set_bitrate_mask() again. The driver still has the mask, but
mt7915_add_interface() overwrites it with the default. Rates set with
"iw dev <interface> set bitrates" are lost, and nothing reports it.

Set the default mask only when a new interface is added. mac80211 clears
the driver data when it removes an interface, but not when it restarts
the hardware, so mvif->phy is only unset for a new interface.

Fixes: 8a55712d124f ("wifi: mt76: mt7915: enable full system reset support")
Signed-off-by: Christoph Krapp <achterin@gmail.com>
---
I used an LLM (Claude) to find the bug, write the fix and run the test
below on my router. I reviewed the patch and the results.

This is the same bug as in mt7996:
https://patch.msgid.link/20261229-mt7996-bitrate-v1-1-2337ddb13625@gmail.com

Tested on a D-Link DIR-X1550 A1 (MT7621, MT7915DAN), using the mt76
driver from this tree (238127baf887) on OpenWrt's 6.18 kernel and
mac80211, with small changes to make it build there. The driver with the
fix also contained the patch "wifi: mt76: mt7915: keep the throttle state
when a band starts", which I am sending separately. Both drivers had
changes to the thermal code for testing that patch.

HE TX rate in Mbit/s to a client on 5 GHz (80 MHz), limited with
"iw dev <interface> set bitrates he-mcs-5 1:3", read once a second. 136 is
HE-MCS 3 with one stream, the limit. Without a limit, the rate varied:

                       readings   without the fix   with the fix
  no limit             5          817-1134          817-1134
  limit set            5          136               136
  client reconnected   5          136               136
  full chip reset      25 / 24    544-613           136
  limit removed        5          408-817           272-907
  limit set again      5          136               136

With the fix, a new interface still starts without a limit after Wi-Fi was
stopped and started.
---
 drivers/net/wireless/mediatek/mt76/mt7915/main.c | 7 ++++++-
 1 file changed, 6 insertions(+), 1 deletion(-)

diff --git a/drivers/net/wireless/mediatek/mt76/mt7915/main.c b/drivers/net/wireless/mediatek/mt76/mt7915/main.c
index 4bb3e86c85c7..4c00d3eabf4b 100644
--- a/drivers/net/wireless/mediatek/mt76/mt7915/main.c
+++ b/drivers/net/wireless/mediatek/mt76/mt7915/main.c
@@ -233,6 +233,12 @@ static int mt7915_add_interface(struct ieee80211_hw *hw,
 		goto out;
 	}
 	mvif->mt76.omac_idx = idx;
+
+	/* a hardware restart adds the interface again without a remove, and
+	 * mac80211 does not set the bitrate mask again
+	 */
+	if (!mvif->phy)
+		mt7915_init_bitrate_mask(vif);
 	mvif->phy = phy;
 	mvif->mt76.band_idx = phy->mt76->band_idx;
 	mvif->mt76.wcid = &mvif->sta.wcid;
@@ -274,7 +280,6 @@ static int mt7915_add_interface(struct ieee80211_hw *hw,
 		vif->offload_flags = 0;
 	vif->offload_flags |= IEEE80211_OFFLOAD_ENCAP_4ADDR;
 
-	mt7915_init_bitrate_mask(vif);
 	memset(&mvif->cap, -1, sizeof(mvif->cap));
 
 	rcu_assign_pointer(dev->mt76.wcid[idx], &mvif->sta.wcid);

---
base-commit: 238127baf88779c7d6c4656baca0882affd8276d
change-id: 20261230-mt7915-bitrate-ce2d1b4f6a24

Best regards,
--  
Christoph Krapp <achterin@gmail.com>

