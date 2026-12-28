From: Christoph Krapp <achterin@gmail.com>
Date: Mon, 28 Dec 2026 03:44:06 +0100
Subject: [PATCH mt76] wifi: mt76: mt7996: do not upload beacons before the
 BSS is set up again
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261228-b4-mt7996-beacon-restart-v1-1-0c2ec1f23cbb@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yWMQQ7CIBBFr9LM2omFCG29inHBwGgxkRoGjUnTu
 wt1+V/e+ysI58gC526FzJ8ocUl1qEMHfnbpzhhD3aB7bZXWI9IJn2WYJovEzi8JM0txueDIyvW
 kB2NMgJq/Mt/id7++QE0sXP9U3vRgX9pr88gJI2WX/NxQonDc7W37AW37w8adAAAA
X-Change-ID: 20261228-b4-mt7996-beacon-restart-8e1a0b27555d
To: Felix Fietkau <nbd@nbd.name>, Lorenzo Bianconi <lorenzo@kernel.org>, 
 Ryder Lee <ryder.lee@mediatek.com>
Cc: Shayne Chen <shayne.chen@mediatek.com>, 
 Sean Wang <sean.wang@mediatek.com>, linux-wireless@vger.kernel.org, 
 linux-mediatek@lists.infradead.org, Christoph Krapp <achterin@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798425864; l=2919;
 i=achterin@gmail.com; s=20261228; h=from:subject:message-id;
 bh=N4MeLBBr3hySuSzRUcr3/mHVLExSEdLrT+qzL08KExI=;
 b=/ZzExKaXd93oLGZ0mcMmaw8vanrvBpjVFzyE49qZWy037TmDFGsNxYjEBUy1Xcm7V0HH7K+GJ
 x9O8hUeEmUZCZhCIE+CxPfKxN1tVhG41jaWaP7/X05zq3fw14b6B9bd
X-Developer-Key: i=achterin@gmail.com; a=ed25519;
 pk=9L4CrZCPWHcNu/C6ylT1u733Wn02NIbhnh/RsIJjeW4=
X-Endpoint-Received: by B4 Relay for achterin@gmail.com/20261228 with auth_id=2023
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

After a full chip reset, the firmware does not know the BSS until mac80211
has set it up again. A color change or channel switch that is requested
during the reset waits for the mt76 mutex and then uploads a beacon with a
countdown before mac80211 calls mt7996_start(). The firmware accepts it,
but never reports the end of the countdown, not even after the BSS is set
up and the beacon is uploaded again.

The color change or channel switch then does not end until the next full
reset. The AP stays on the old channel, or hostapd can no longer update the
beacon ("Cannot set beacons during CCA period").

Skip beacon uploads while MT76_RESTART is set. mt7996_start() clears it,
and mac80211 uploads the beacon when it sets up the BSS.

Fixes: 27015b6fbcca ("wifi: mt76: mt7996: enable full system reset support")
Signed-off-by: Christoph Krapp <achterin@gmail.com>
---
I used an LLM (Claude) to find the cause and write the fix, reviewed it
and tested it as described below.

Tested on an ASUS RT-BE59 (MT7991AV, PCI ID 14c3:7992) on 5 GHz, using the
mt76 driver from this tree (238127baf887) on OpenWrt's 6.18 kernel and
mac80211, with small changes to make it build and load there, debug prints
and my patch "wifi: mt76: mt7996: do not queue mac_work on a stopped phy"
[1]. Each request was made one second after the start of a full reset:

                      without the fix    with the fix
  color change        0 of 5 finished    5 of 5 finished
  channel switch      0 of 5 finished    5 of 5 finished

I also connected a phone after such a color change. Without the fix, it
kept disconnecting and reconnecting. With the fix, it stayed connected.

[1] https://patch.msgid.link/20261228-b4-mt7996-mac-work-v1-1-7debf1cbb924@gmail.com
---
 drivers/net/wireless/mediatek/mt76/mt7996/main.c | 7 +++++--
 1 file changed, 5 insertions(+), 2 deletions(-)

diff --git a/drivers/net/wireless/mediatek/mt76/mt7996/main.c b/drivers/net/wireless/mediatek/mt76/mt7996/main.c
index 27d9c3cea..2ce31d170 100644
--- a/drivers/net/wireless/mediatek/mt76/mt7996/main.c
+++ b/drivers/net/wireless/mediatek/mt76/mt7996/main.c
@@ -1246,8 +1246,11 @@ mt7996_link_info_changed(struct ieee80211_hw *hw, struct ieee80211_vif *vif,
 						    &info->he_bss_color);
 	}
 
-	if (changed & (BSS_CHANGED_BEACON |
-		       BSS_CHANGED_BEACON_ENABLED)) {
+	/* After a full reset, the firmware does not know the BSS until mac80211
+	 * has set it up again, which also uploads the beacon.
+	 */
+	if ((changed & (BSS_CHANGED_BEACON | BSS_CHANGED_BEACON_ENABLED)) &&
+	    !test_bit(MT76_RESTART, &dev->mphy.state)) {
 		link->mt76.beacon_rates_idx =
 			mt7996_get_rates_table(phy, info, true, false);
 

---
base-commit: 238127baf88779c7d6c4656baca0882affd8276d
change-id: 20261228-b4-mt7996-beacon-restart-8e1a0b27555d

Best regards,
--  
Christoph Krapp <achterin@gmail.com>

