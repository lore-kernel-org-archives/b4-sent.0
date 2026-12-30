From: Christoph Krapp <achterin@gmail.com>
Date: Wed, 30 Dec 2026 17:20:43 +0100
Subject: [PATCH mt76] wifi: mt76: mt7915: keep the throttle state when a
 band starts
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
Message-Id: <20261230-mt7915-throttle-v1-1-a82a202520f6@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yWMyw6CMBBFf4XM2kY6BAR/xbjoY7Q1WsxMNSaEf
 6fF5Tk59y4gxJEEzs0CTN8ocU4F9KEBF0y6k4q+MGCLg8auVa98mnSvcuA55ycpg76bxlGj1wb
 K6s10i7/98QIlHuD6t/KxD3K5ntXOGiFl2SQXqkrWH/d6XTcg4P0YlAAAAA==
X-Change-ID: 20261230-mt7915-throttle-a2d398812d1a
To: Felix Fietkau <nbd@nbd.name>, Lorenzo Bianconi <lorenzo@kernel.org>, 
 Ryder Lee <ryder.lee@mediatek.com>
Cc: Shayne Chen <shayne.chen@mediatek.com>, 
 Sean Wang <sean.wang@mediatek.com>, linux-wireless@vger.kernel.org, 
 linux-mediatek@lists.infradead.org, Christoph Krapp <achterin@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798647644; l=2703;
 i=achterin@gmail.com; s=20261228; h=from:subject:message-id;
 bh=KrnrrOPAr/XCxq6tfzVHB/yQDTf6A7Pi0Q1KZtZ14P4=;
 b=g2yZKeOl+lRkr9NQ1OPA0+1V6QZbp4bUD3wgsetQEx0OsZo5VxrwaQFJRmDjvY7GYghszW9e0
 UeLyWb/HjGyBoMqk2UUFLgI6HM5V7wVRYS5avFeabFnxmPluukD2/pP
X-Developer-Key: i=achterin@gmail.com; a=ed25519;
 pk=9L4CrZCPWHcNu/C6ylT1u733Wn02NIbhnh/RsIJjeW4=
X-Endpoint-Received: by B4 Relay for achterin@gmail.com/20261228 with auth_id=2023
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

mt7915_run() always sets the throttling duty cycle to its maximum, but
cdev_state still holds the state set through the cooling device. After a
band was stopped and started again, or after a full chip reset, the
cooling device reports a state that is no longer in effect. Writing the
same state again does not help, because
mt7915_thermal_set_cur_throttle_state() returns early if the state did
not change.

A state set while the band is stopped gets lost in the same way.

Use cdev_state to set the duty cycle when a band starts.

Fixes: 7d12b38ab6f6 ("wifi: mt76: mt7915: call mt7915_mcu_set_thermal_throttling() only after init_work")
Signed-off-by: Christoph Krapp <achterin@gmail.com>
---
I used an LLM (Claude) to find the bug, write the fix and run the test
below on my router. I reviewed the patch and the results.

This is the same bug as in mt7996:
https://patch.msgid.link/20261229-mt7996-throttle-v1-1-10d2310fc2fc@gmail.com

Tested on a D-Link DIR-X1550 A1 (MT7621, MT7915DAN), using the mt76
driver from this tree (238127baf887) on OpenWrt's 6.18 kernel and
mac80211, with small changes to make it build there. For the test, I also
lowered the minimum for temp1_crit and temp1_max to 20 °C so that
throttling starts right away, and logged the thermal events.

Duty cycle reported by the firmware when throttling starts, with the
cooling device at state 60. State 60 in effect gives 20 %, state 0 gives
50 %. The values were the same on 2.4 GHz and 5 GHz:

                                   without the fix    with the fix
  both bands stopped and started   50 %               20 %
  state set while they are stopped 50 %               20 %
  full chip reset                  50 %               20 %

The driver with the fix also contained the patch "wifi: mt76: mt7915: keep
the bitrate mask over a full chip reset", which I am sending separately.
---
 drivers/net/wireless/mediatek/mt76/mt7915/main.c | 3 ++-
 1 file changed, 2 insertions(+), 1 deletion(-)

diff --git a/drivers/net/wireless/mediatek/mt76/mt7915/main.c b/drivers/net/wireless/mediatek/mt76/mt7915/main.c
index 4bb3e86c85c7..81a821fb679c 100644
--- a/drivers/net/wireless/mediatek/mt76/mt7915/main.c
+++ b/drivers/net/wireless/mediatek/mt76/mt7915/main.c
@@ -58,7 +58,8 @@ int mt7915_run(struct ieee80211_hw *hw)
 	}
 
 	ret = mt7915_mcu_set_thermal_throttling(phy,
-						MT7915_THERMAL_THROTTLE_MAX);
+						MT7915_THERMAL_THROTTLE_MAX -
+						phy->cdev_state);
 
 	if (ret)
 		goto out;

---
base-commit: 238127baf88779c7d6c4656baca0882affd8276d
change-id: 20261230-mt7915-throttle-a2d398812d1a

Best regards,
--  
Christoph Krapp <achterin@gmail.com>

