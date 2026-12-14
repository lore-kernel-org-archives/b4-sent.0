From: Bryam Vargas <hexlabsecurity@proton.me>
Date: Mon, 14 Dec 2026 11:57:52 -0500
Subject: [PATCH mt76 1/4] wifi: mt76: unregister the LED when
 ieee80211_register_hw() fails
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261214-b4-disp-5716648d-v1-1-1a1f97cb997e@proton.me>
References: <20261214-b4-disp-5716648d-v1-0-1a1f97cb997e@proton.me>
In-Reply-To: <20261214-b4-disp-5716648d-v1-0-1a1f97cb997e@proton.me>
To: Lorenzo Bianconi <lorenzo@kernel.org>, 
 Ryder Lee <ryder.lee@mediatek.com>, Felix Fietkau <nbd@nbd.name>
Cc: linux-arm-kernel@lists.infradead.org, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 linux-kernel@vger.kernel.org, Rosen Penev <rosenp@gmail.com>, 
 linux-mediatek@lists.infradead.org, linux-wireless@vger.kernel.org, 
 Shayne Chen <shayne.chen@mediatek.com>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 Sean Wang <sean.wang@mediatek.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797267471; l=2943;
 i=hexlabsecurity@proton.me; s=default; h=from:subject:message-id;
 bh=VXzNsHQMzDqrbiv7/GpNW3lFKtOciCay1CaUbjmo284=;
 b=AIXPuYnlSXQNORX9A4n9RN0iaYeN1e6fLq8zUKJO7TtQqj6dVF/ZunUilykJwZXMXTXKaX6nY
 0w4gHUWG4LxBZrh5KqWWzK4D0nAWh9okyvmbjv4pW3wCYrJtZz8ljc/
X-Developer-Key: i=hexlabsecurity@proton.me; a=ed25519;
 pk=xw1AhCtQdvuoQc+bOQIYy9o8G++cp4/VniI2G/tc3G8=
X-Endpoint-Received: by B4 Relay for hexlabsecurity@proton.me/default with auth_id=893
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

mt76_register_device() and mt76_register_phy() register the LED class
device before they call ieee80211_register_hw(). When that call fails,
nothing unregisters the LED. The callers free the device without
calling mt76_unregister_device(). If a later USB disconnect calls it,
it returns early because MT76_STATE_REGISTERED is clear. The
led_classdev lives in the phy, so it is still registered when the phy
is freed. A later read of its sysfs files then uses the freed memory.

Unregister the LED on that error path.

Fixes: 36f7e2b2bb1d ("mt76: do not use devm API for led classdev")
Fixes: 9e81c2c7b9af ("wifi: mt76: mt7915: enable per-phy led support")
Cc: stable@vger.kernel.org
Signed-off-by: Bryam Vargas <hexlabsecurity@proton.me>
---
Test setup as in the cover letter. mt7921u sets no LED callback, so
the test build sets an empty brightness_set() in mt7921u_probe(), and
mt76_led_init() then registers "mt76-phy0". failslab makes one
allocation below ieee80211_register_hw() fail in the init work.

  before:  "register device failed", no wlan interface, and the LED is
           still in /sys/class/leds, even after the driver is unbound.
           A read of its brightness file then gives a KASAN
           slab-use-after-free report in mutex_lock(), called from
           brightness_show()
  after:   no mt76 LED is left, no KASAN report, no warning

Same result before and after, as expected: a probe with no fault (one
LED while bound, none after the unbind), the same fault with no LED
callback set, and a fault in led_classdev_register_ext() itself.

A test build with the new call taken out of mt76_register_device()
gives the "before" result again.

mt76_register_phy() has the same order and gets the same lines. No
driver that the model can stand in for uses it, so that half was
checked by reading only.
---
 drivers/net/wireless/mediatek/mt76/mac80211.c | 10 ++++++++--
 1 file changed, 8 insertions(+), 2 deletions(-)

diff --git a/drivers/net/wireless/mediatek/mt76/mac80211.c b/drivers/net/wireless/mediatek/mt76/mac80211.c
index 33eb003eccc9..02dc9eddc157 100644
--- a/drivers/net/wireless/mediatek/mt76/mac80211.c
+++ b/drivers/net/wireless/mediatek/mt76/mac80211.c
@@ -597,8 +597,11 @@ int mt76_register_phy(struct mt76_phy *phy, bool vht,
 
 	if ((void *)phy == phy->hw->priv) {
 		ret = ieee80211_register_hw(phy->hw);
-		if (ret)
+		if (ret) {
+			if (IS_ENABLED(CONFIG_MT76_LEDS))
+				mt76_led_cleanup(phy);
 			return ret;
+		}
 	}
 
 	set_bit(MT76_STATE_REGISTERED, &phy->state);
@@ -855,8 +858,11 @@ int mt76_register_device(struct mt76_dev *dev, bool vht,
 	}
 
 	ret = ieee80211_register_hw(hw);
-	if (ret)
+	if (ret) {
+		if (IS_ENABLED(CONFIG_MT76_LEDS))
+			mt76_led_cleanup(phy);
 		return ret;
+	}
 
 	WARN_ON(mt76_worker_setup(hw, &dev->tx_worker, NULL, "tx"));
 	set_bit(MT76_STATE_REGISTERED, &phy->state);

-- 
2.56.1

