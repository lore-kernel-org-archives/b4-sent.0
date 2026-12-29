From: Christoph Krapp <achterin@gmail.com>
Date: Tue, 29 Dec 2026 11:26:49 +0100
Subject: [PATCH mt76] wifi: mt76: mt7996: keep the throttle state when a
 band starts
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
Message-Id: <20261229-mt7996-throttle-v1-1-10d2310fc2fc@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yWMQQ7CIBBFr9LMWqKQBsWrGBcMjIJRambQmDS9e
 6Eu38/7bwYhziRwHmZg+mbJU2mgdwOE5MudVI6NwRyM1cY49apH56yqiadan6QQUZ+s81bHEdr
 rzXTLv614gSZbuP5X+eCDQu2x7qGXdmZfQupTwbjf7GVZAUJTjJSUAAAA
X-Change-ID: 20261229-mt7996-throttle-bbb1869a61d4
To: Felix Fietkau <nbd@nbd.name>, Lorenzo Bianconi <lorenzo@kernel.org>, 
 Ryder Lee <ryder.lee@mediatek.com>
Cc: Shayne Chen <shayne.chen@mediatek.com>, 
 Sean Wang <sean.wang@mediatek.com>, linux-wireless@vger.kernel.org, 
 linux-mediatek@lists.infradead.org, Christoph Krapp <achterin@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798540010; l=2666;
 i=achterin@gmail.com; s=20261228; h=from:subject:message-id;
 bh=zsKHNazUrkFZV42RrNNn1fHryCzDVHNm18Uthn9V59s=;
 b=qosjN6BygW1b9fR4QHpc1Lj8s9cZPhB2Gyz5n0wytBzHH7Gk91JI47QDWXG75fpMjhx8+pwaJ
 O2mH2yMbkz3DBF7JOBI3U9rr0CbsDRRXytRLXnuq2KBAOihWvuL/7Bd
X-Developer-Key: i=achterin@gmail.com; a=ed25519;
 pk=9L4CrZCPWHcNu/C6ylT1u733Wn02NIbhnh/RsIJjeW4=
X-Endpoint-Received: by B4 Relay for achterin@gmail.com/20261228 with auth_id=2023
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

mt7996_run() always sets the throttling duty cycle to its maximum, but
cdev_state still holds the state set through the cooling device. After a
band was stopped and started again, or after a full chip reset, the cooling
device reports a state that is no longer in effect. Writing the same state
again does not help, because mt7996_thermal_set_cur_throttle_state()
returns early if the state did not change.

A state set while the band is stopped gets lost in the same way.

Use cdev_state to set the duty cycle when a band starts.

Fixes: 21f290884bc1 ("wifi: mt76: connac: add thermal protection support for mt7996")
Signed-off-by: Christoph Krapp <achterin@gmail.com>
---
I used an LLM (Claude) to find the bug and write the fix, reviewed it and
tested it as described below.

Tested on an ASUS RT-BE59 (MT7991AV, PCI ID 14c3:7992), using the mt76
driver from this tree (238127baf887) on OpenWrt's 6.18 kernel and mac80211,
with small changes to make it build and load there. For the test, I also
lowered the minimum for temp1_crit and temp1_max so that throttling starts
at 30 °C, and used the thermal event IDs from openwrt/mt76 commit
d60b677dde52, because throttle1 always reads 0 without them.

Duty cycle reported by the firmware and download speed on 5 GHz, with the
cooling device at state 60. Throttling in effect is 10 %, state 0 gives
25 %:

                                 without the fix    with the fix
  5 GHz stopped and started      25 %, 241 Mbit/s   10 %, 101 Mbit/s
  state set while 5 GHz stopped  25 %, 235 Mbit/s   10 %, 102 Mbit/s
  full chip reset                25 %, 234 Mbit/s   10 %, 99 Mbit/s

mt7915_run() sets the maximum in the same way, so mt7915 looks affected as
well. I left it unchanged because I have not tested it.
---
 drivers/net/wireless/mediatek/mt76/mt7996/main.c | 3 ++-
 1 file changed, 2 insertions(+), 1 deletion(-)

diff --git a/drivers/net/wireless/mediatek/mt76/mt7996/main.c b/drivers/net/wireless/mediatek/mt76/mt7996/main.c
index 27d9c3cea..57591f763 100644
--- a/drivers/net/wireless/mediatek/mt76/mt7996/main.c
+++ b/drivers/net/wireless/mediatek/mt76/mt7996/main.c
@@ -39,7 +39,8 @@ int mt7996_run(struct mt7996_phy *phy)
 	if (ret)
 		goto disable_radio;
 
-	ret = mt7996_mcu_set_thermal_throttling(phy, MT7996_THERMAL_THROTTLE_MAX);
+	ret = mt7996_mcu_set_thermal_throttling(phy, MT7996_THERMAL_THROTTLE_MAX -
+						     phy->cdev_state);
 	if (ret)
 		goto disable_radio;
 

---
base-commit: 238127baf88779c7d6c4656baca0882affd8276d
change-id: 20261229-mt7996-throttle-bbb1869a61d4

Best regards,
--  
Christoph Krapp <achterin@gmail.com>

