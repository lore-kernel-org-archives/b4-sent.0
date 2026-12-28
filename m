From: Christoph Krapp <achterin@gmail.com>
Date: Mon, 28 Dec 2026 05:15:35 +0100
Subject: [PATCH mt76 1/3] wifi: mt76: mt7996: turn off the LED of a stopped
 band
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261228-b4-mt7996-leds-v1-1-7d7a60b68ab3@gmail.com>
References: <20261228-b4-mt7996-leds-v1-0-7d7a60b68ab3@gmail.com>
In-Reply-To: <20261228-b4-mt7996-leds-v1-0-7d7a60b68ab3@gmail.com>
To: Felix Fietkau <nbd@nbd.name>, Lorenzo Bianconi <lorenzo@kernel.org>, 
 Ryder Lee <ryder.lee@mediatek.com>
Cc: Shayne Chen <shayne.chen@mediatek.com>, 
 Sean Wang <sean.wang@mediatek.com>, Petr Wozniak <petr.wozniak@gmail.com>, 
 linux-wireless@vger.kernel.org, linux-mediatek@lists.infradead.org, 
 Christoph Krapp <achterin@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798431344; l=1816;
 i=achterin@gmail.com; s=20261228; h=from:subject:message-id;
 bh=5kcKPY5VPcULmPc3KbgUvcXM3mnMUBhvM4a93Yip2Cs=;
 b=XQqKAIwb7xMXeriRsG5hs6VZwn7HbG3gfirQR0w1uyX29kEue+DeiTkmerohVG2PiOMLgAX2X
 naOJY11VlYHB7i5UuHnu8aHiIKymH1irk19u74wCgvDNm5F+70opNdn
X-Developer-Key: i=achterin@gmail.com; a=ed25519;
 pk=9L4CrZCPWHcNu/C6ylT1u733Wn02NIbhnh/RsIJjeW4=
X-Endpoint-Received: by B4 Relay for achterin@gmail.com/20261228 with auth_id=2023
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

All bands of a mt7996 device share one ieee80211_hw and with it one
mac80211 throughput LED trigger. The trigger runs as long as any band is
up and sets the blink mode of the LED once per second.

The 2.4 GHz LED therefore stays lit when 2.4 GHz is disabled while another
band is still up.

Keep the LED off in the blink_set callback if its band is not running. The
trigger calls it every second, so the LED goes off shortly after the band
is stopped and comes back on after it is started.

Fixes: 69d54ce7491d ("wifi: mt76: mt7996: switch to single multi-radio wiphy")
Signed-off-by: Christoph Krapp <achterin@gmail.com>
---
 drivers/net/wireless/mediatek/mt76/mt7996/init.c | 11 +++++++++++
 1 file changed, 11 insertions(+)

diff --git a/drivers/net/wireless/mediatek/mt76/mt7996/init.c b/drivers/net/wireless/mediatek/mt76/mt7996/init.c
index 794d642e4..cb23c684f 100644
--- a/drivers/net/wireless/mediatek/mt76/mt7996/init.c
+++ b/drivers/net/wireless/mediatek/mt76/mt7996/init.c
@@ -367,11 +367,22 @@ static int mt7996_led_set_blink(struct led_classdev *led_cdev,
 				unsigned long *delay_on,
 				unsigned long *delay_off)
 {
+	struct mt76_phy *mphy = container_of(led_cdev, struct mt76_phy,
+					     leds.cdev);
 	u16 delta_on = 0, delta_off = 0;
 
 #define HW_TICK		10
 #define TO_HW_TICK(_t)	(((_t) > HW_TICK) ? ((_t) / HW_TICK) : HW_TICK)
 
+	/* The mac80211 throughput trigger is shared by all bands of the hw
+	 * and keeps blinking as long as any band is up. Keep the LED of a
+	 * band that is not running off instead of following the trigger.
+	 */
+	if (!test_bit(MT76_STATE_RUNNING, &mphy->state)) {
+		mt7996_led_set_config(led_cdev, 0, 0xff);
+		return 0;
+	}
+
 	if (*delay_on)
 		delta_on = TO_HW_TICK(*delay_on);
 	if (*delay_off)

-- 
2.56.1

