From: Christoph Krapp <achterin@gmail.com>
Date: Wed, 30 Dec 2026 23:01:53 +0100
Subject: [PATCH mt76] wifi: mt76: mt7915: do not count the time a band is
 stopped in the survey
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261230-mt7915-survey-v1-1-72c895f6fc66@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yWMQQ6CMBBFr0JmbQOtUsGrGBeddpCaWM0MEA3h7
 ra4fC/v/xWEOJLApVqBaYkSXymDPlTgR5fupGLIDKYxVptjo57TudetkpkX+ioabEc9YmfDCfL
 mzTTEz/53hZxauP2tzPggP5Wr0qETUsgu+bGohKHe6237AcaeTkqSAAAA
X-Change-ID: 20261230-mt7915-survey-ef68e9bb86d4
To: Felix Fietkau <nbd@nbd.name>, Lorenzo Bianconi <lorenzo@kernel.org>, 
 Ryder Lee <ryder.lee@mediatek.com>
Cc: Shayne Chen <shayne.chen@mediatek.com>, 
 Sean Wang <sean.wang@mediatek.com>, linux-wireless@vger.kernel.org, 
 linux-mediatek@lists.infradead.org, Christoph Krapp <achterin@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798668113; l=2841;
 i=achterin@gmail.com; s=20261228; h=from:subject:message-id;
 bh=OVHqLet0wVmn9LiDTnahABs3GIkQr0Y2Q0hYG8CPdo8=;
 b=IFff1tZmfDTlzRE6RgwPwRxAq1OgzAiuPBKunNrgImCcScZ+i711eAAxcB/TVrdZbqQjcrsnn
 3vRtwWwyp+pDSWBlPj+JeOK1IaPfD+rM9qXHhhEFi2ybCFPei8gpz/O
X-Developer-Key: i=achterin@gmail.com; a=ed25519;
 pk=9L4CrZCPWHcNu/C6ylT1u733Wn02NIbhnh/RsIJjeW4=
X-Endpoint-Received: by B4 Relay for achterin@gmail.com/20261228 with auth_id=2023
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

mt7915_run() normally restarts survey_time only on the first start of a
band or if no other band is running. When a band starts again while the
other one is running, the next survey update adds the time it was stopped
to the active time of the channel. This also happens after both bands were
stopped, to the band that starts last.

The channel then looks less busy than it is. hostapd uses the ratio of busy
to active time to select a channel.

Restart survey_time on every start.

Fixes: e57b7901469f ("mt76: add mac80211 driver for MT7915 PCIe-based chipsets")
Signed-off-by: Christoph Krapp <achterin@gmail.com>
---
I used an LLM (Claude) to find the bug, write the fix and run the test
below on my router. I reviewed the patch and the results.

This is the mt7915 part of the bug I reported for mt7996. mt7915 needs
both patches: [1] stops the counting in mt76_update_survey() while the band
is stopped, and this one leaves out the stopped time when the band starts
again.

Tested on a D-Link DIR-X1550 A1 (MT7621, MT7915DAN), using the mt76
driver from this tree (238127baf887) on OpenWrt's 6.18 kernel and
mac80211, with small changes to make it build there.

I stopped 5 GHz for at least 25 seconds and started it again. Between the
two survey dumps, it was running for at most 12 seconds, so the active
time of its channel must not grow by more than that. It grew by:

                            neither   only [1]   only this   both
  only 5 GHz stopped        33 s      33 s       4 s         4 s
  both bands stopped        36 s      36 s       6 s         5 s

I also read the survey every 3 seconds for 15 seconds while 5 GHz was
stopped. The active time must not grow at all here. It grew by:

                            neither   only [1]   only this   both
  5 GHz stopped             15 s      0 s        15 s        0 s

The busy time did not grow while the band was stopped.

[1] https://patch.msgid.link/20261228-mt7996-survey-v1-1-5e8710223f68@gmail.com
---
 drivers/net/wireless/mediatek/mt76/mt7915/main.c | 2 ++
 1 file changed, 2 insertions(+)

diff --git a/drivers/net/wireless/mediatek/mt76/mt7915/main.c b/drivers/net/wireless/mediatek/mt76/mt7915/main.c
index 4bb3e86c85c7..a8160036a6fd 100644
--- a/drivers/net/wireless/mediatek/mt76/mt7915/main.c
+++ b/drivers/net/wireless/mediatek/mt76/mt7915/main.c
@@ -81,6 +81,8 @@ int mt7915_run(struct ieee80211_hw *hw)
 	if (ret)
 		goto out;
 
+	/* leave out the time the band was stopped */
+	phy->mt76->survey_time = ktime_get_boottime();
 	set_bit(MT76_STATE_RUNNING, &phy->mt76->state);
 
 	if (!mt76_testmode_enabled(phy->mt76))

---
base-commit: 238127baf88779c7d6c4656baca0882affd8276d
change-id: 20261230-mt7915-survey-ef68e9bb86d4

Best regards,
--  
Christoph Krapp <achterin@gmail.com>

