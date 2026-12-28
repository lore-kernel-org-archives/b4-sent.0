From: Christoph Krapp <achterin@gmail.com>
Date: Mon, 28 Dec 2026 05:15:36 +0100
Subject: [PATCH mt76 2/3] wifi: mt76: register the LEDs of all bands
 sharing a wiphy together
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261228-b4-mt7996-leds-v1-2-7d7a60b68ab3@gmail.com>
References: <20261228-b4-mt7996-leds-v1-0-7d7a60b68ab3@gmail.com>
In-Reply-To: <20261228-b4-mt7996-leds-v1-0-7d7a60b68ab3@gmail.com>
To: Felix Fietkau <nbd@nbd.name>, Lorenzo Bianconi <lorenzo@kernel.org>, 
 Ryder Lee <ryder.lee@mediatek.com>
Cc: Shayne Chen <shayne.chen@mediatek.com>, 
 Sean Wang <sean.wang@mediatek.com>, Petr Wozniak <petr.wozniak@gmail.com>, 
 linux-wireless@vger.kernel.org, linux-mediatek@lists.infradead.org, 
 Christoph Krapp <achterin@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798431344; l=5232;
 i=achterin@gmail.com; s=20261228; h=from:subject:message-id;
 bh=m06uN8xRaF4p1j+9uJVG8GxugkA+9EXFyREgFP4453E=;
 b=xXc3+nwbKn1DZ4gZrdKz0S/DHOqMDZKFh7SO9497ozPwJa3ijGfbKjCmzWKQrsvCLRlQYI/zF
 o3oKJFC5erlCjDKrZvRVf7s/pbiP+dFg9ORd6Vq1Fr38Gx1WE/dIzXl
X-Developer-Key: i=achterin@gmail.com; a=ed25519;
 pk=9L4CrZCPWHcNu/C6ylT1u733Wn02NIbhnh/RsIJjeW4=
X-Endpoint-Received: by B4 Relay for achterin@gmail.com/20261228 with auth_id=2023
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

mt76_register_phy() registers an LED for every phy with LED callbacks. This
does not work for the additional phys of a device whose bands share one
ieee80211_hw, such as mt7996:

- mac80211 supports only one throughput trigger per hw and warns when it
  is created again.
- All LEDs get the same name. As these phys are registered before the
  primary one, the LED of the first band is the one that gets renamed.
- led-active-low is only applied to the primary phy.
- Nothing unregisters these LEDs before their memory is freed, neither when
  the driver is unloaded nor when the probe fails.

This currently has no effect, because mt7996 sets the LED callbacks of the
primary phy only.

Register the LEDs of all phys sharing the hw in mt76_register_device(),
starting with the primary one, and unregister them together. Let them share
the trigger and led-active-low, and add the band index to the names of the
additional LEDs, e.g. mt76-phy0.1. Phys with their own hw are handled as
before.

Signed-off-by: Christoph Krapp <achterin@gmail.com>
---
 drivers/net/wireless/mediatek/mt76/mac80211.c | 73 +++++++++++++++++++++------
 1 file changed, 57 insertions(+), 16 deletions(-)

diff --git a/drivers/net/wireless/mediatek/mt76/mac80211.c b/drivers/net/wireless/mediatek/mt76/mac80211.c
index 3fe055cae..c34b24cae 100644
--- a/drivers/net/wireless/mediatek/mt76/mac80211.c
+++ b/drivers/net/wireless/mediatek/mt76/mac80211.c
@@ -201,6 +201,14 @@ static bool mt76_led_has_ops(struct mt76_phy *phy)
 	       cdev->blink_set;
 }
 
+static const char *mt76_led_create_trigger(struct ieee80211_hw *hw)
+{
+	return ieee80211_create_tpt_led_trigger(hw,
+						IEEE80211_TPT_LEDTRIG_FL_RADIO,
+						mt76_tpt_blink,
+						ARRAY_SIZE(mt76_tpt_blink));
+}
+
 static int mt76_led_init(struct mt76_phy *phy)
 {
 	struct mt76_dev *dev = phy->dev;
@@ -232,15 +240,20 @@ static int mt76_led_init(struct mt76_phy *phy)
 		of_node_put(np);
 	}
 
-	snprintf(phy->leds.name, sizeof(phy->leds.name), "mt76-%s",
-		 wiphy_name(hw->wiphy));
+	if ((void *)phy != hw->priv) {
+		/* mac80211 supports only one throughput trigger per hw */
+		snprintf(phy->leds.name, sizeof(phy->leds.name), "mt76-%s.%u",
+			 wiphy_name(hw->wiphy), phy->band_idx);
+		phy->leds.cdev.default_trigger =
+			dev->phy.leds.cdev.default_trigger;
+		phy->leds.al = dev->phy.leds.al;
+	} else {
+		snprintf(phy->leds.name, sizeof(phy->leds.name), "mt76-%s",
+			 wiphy_name(hw->wiphy));
+		phy->leds.cdev.default_trigger = mt76_led_create_trigger(hw);
+	}
 
 	phy->leds.cdev.name = phy->leds.name;
-	phy->leds.cdev.default_trigger =
-		ieee80211_create_tpt_led_trigger(hw,
-					IEEE80211_TPT_LEDTRIG_FL_RADIO,
-					mt76_tpt_blink,
-					ARRAY_SIZE(mt76_tpt_blink));
 
 	dev_info(dev->dev,
 		"registering led '%s'\n", phy->leds.name);
@@ -256,6 +269,34 @@ static void mt76_led_cleanup(struct mt76_phy *phy)
 	led_classdev_unregister(&phy->leds.cdev);
 }
 
+static void mt76_led_cleanup_device(struct mt76_dev *dev)
+{
+	int i;
+
+	for (i = 0; i < ARRAY_SIZE(dev->phys); i++)
+		if (dev->phys[i] && dev->phys[i]->hw == dev->hw)
+			mt76_led_cleanup(dev->phys[i]);
+}
+
+/* Register the LEDs of all phys that share the hw of the primary phy */
+static int mt76_led_init_device(struct mt76_dev *dev)
+{
+	int i, ret;
+
+	for (i = 0; i < ARRAY_SIZE(dev->phys); i++) {
+		if (!dev->phys[i] || dev->phys[i]->hw != dev->hw)
+			continue;
+
+		ret = mt76_led_init(dev->phys[i]);
+		if (ret) {
+			mt76_led_cleanup_device(dev);
+			return ret;
+		}
+	}
+
+	return 0;
+}
+
 static void mt76_init_stream_cap(struct mt76_phy *phy,
 				 struct ieee80211_supported_band *sband,
 				 bool vht)
@@ -583,18 +624,18 @@ int mt76_register_phy(struct mt76_phy *phy, bool vht,
 			return ret;
 	}
 
-	if (IS_ENABLED(CONFIG_MT76_LEDS)) {
-		ret = mt76_led_init(phy);
-		if (ret)
-			return ret;
-	}
-
 	wiphy_read_of_freq_limits(phy->hw->wiphy);
 	mt76_check_sband(phy, &phy->sband_2g, NL80211_BAND_2GHZ);
 	mt76_check_sband(phy, &phy->sband_5g, NL80211_BAND_5GHZ);
 	mt76_check_sband(phy, &phy->sband_6g, NL80211_BAND_6GHZ);
 
 	if ((void *)phy == phy->hw->priv) {
+		if (IS_ENABLED(CONFIG_MT76_LEDS)) {
+			ret = mt76_led_init(phy);
+			if (ret)
+				return ret;
+		}
+
 		ret = ieee80211_register_hw(phy->hw);
 		if (ret) {
 			if (IS_ENABLED(CONFIG_MT76_LEDS))
@@ -851,7 +892,7 @@ int mt76_register_device(struct mt76_dev *dev, bool vht,
 	}
 
 	if (IS_ENABLED(CONFIG_MT76_LEDS)) {
-		ret = mt76_led_init(phy);
+		ret = mt76_led_init_device(dev);
 		if (ret)
 			return ret;
 	}
@@ -859,7 +900,7 @@ int mt76_register_device(struct mt76_dev *dev, bool vht,
 	ret = ieee80211_register_hw(hw);
 	if (ret) {
 		if (IS_ENABLED(CONFIG_MT76_LEDS))
-			mt76_led_cleanup(phy);
+			mt76_led_cleanup_device(dev);
 		return ret;
 	}
 
@@ -879,7 +920,7 @@ void mt76_unregister_device(struct mt76_dev *dev)
 		return;
 
 	if (IS_ENABLED(CONFIG_MT76_LEDS))
-		mt76_led_cleanup(&dev->phy);
+		mt76_led_cleanup_device(dev);
 	mt76_tx_status_check(dev, true);
 	mt76_wcid_cleanup(dev, &dev->global_wcid);
 	ieee80211_unregister_hw(hw);

-- 
2.56.1

