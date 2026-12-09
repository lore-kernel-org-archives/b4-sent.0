From: Suyuan Wang <shyckless@gmail.com>
Date: Wed, 09 Dec 2026 12:36:34 +0000
Subject: [PATCH v4 4/5] ASoC: arizona-jack: Put the micd-pol GPIO only
 after the component is gone
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261209-arizona-jack-remove-v4-4-a4873503303d@gmail.com>
References: <20261209-arizona-jack-remove-v4-0-a4873503303d@gmail.com>
In-Reply-To: <20261209-arizona-jack-remove-v4-0-a4873503303d@gmail.com>
To: broonie@kernel.org, hansg@kernel.org, lgirdwood@gmail.com
Cc: linux-kernel@vger.kernel.org, perex@perex.cz, 
 patches@opensource.cirrus.com, linux-sound@vger.kernel.org, 
 peter.ujfalusi@linux.intel.com, tiwai@suse.com, 
 kai.vehmanen@linux.intel.com, yung-chuan.liao@linux.intel.com, 
 pierre-louis.bossart@linux.dev, ckeepax@opensource.cirrus.com, 
 cezary.rojewski@intel.com
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796819791; l=7022;
 i=shyckless@gmail.com; s=default; h=from:subject:message-id;
 bh=20Xo9YF9/iP8BxvJpihSFbOlhidiqrNbGhvaoHslHfM=;
 b=CzQoQ9uQDdHlooervk/KqFGDoOa69XpwSnyhezkV28ypH76zwEmaFG5hKWJelK0Kw59FOm0pv
 Oivo/U2q/CaDkoi+pmXc/jxhp64ZNxvWUgv00lruhqfUNDKqKInieoX
X-Developer-Key: i=shyckless@gmail.com; a=ed25519;
 pk=pMtccVGiWES3bV+7YBFuBclkvq2n2HBHQ5azaBrK2lY=
X-Endpoint-Received: by B4 Relay for shyckless@gmail.com/default with auth_id=1498
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Suyuan Wang <stevewong@hust.edu.cn>

The wm5102, wm5110, wm8997 and wm8998 codec drivers register their
component with devm, but put the micd-pol GPIO in their platform remove
callback through arizona_jack_codec_dev_remove(). On codec unbind the
remove callback runs first, and the component is only unregistered
afterwards by devres. Unregistering the component unbinds the card,
which is where the machine driver disables jack detection again. Until
then the jack interrupts and works are still active, and
arizona_extcon_set_mode() can use the GPIO that was already put.

Put the GPIO through a devres action on the codec device instead,
registered in arizona_jack_codec_dev_probe(). That runs before the
component is registered, so devres puts the GPIO after the component is
gone. arizona_jack_codec_dev_remove() has nothing left to do, so remove
it.

Sashiko pointed this out while reviewing v1.

Fixes: ffcc84b9e814 ("ASoC: arizona-jack: convert into a helper library for codec drivers")
Cc: stable@vger.kernel.org
Reviewed-by: Charles Keepax <ckeepax@opensource.cirrus.com>
Co-developed-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Suyuan Wang <stevewong@hust.edu.cn>
---
 sound/soc/codecs/arizona-jack.c | 26 ++++++++++++++------------
 sound/soc/codecs/arizona.h      |  1 -
 sound/soc/codecs/wm5102.c       |  3 ---
 sound/soc/codecs/wm5110.c       |  3 ---
 sound/soc/codecs/wm8997.c       |  3 ---
 sound/soc/codecs/wm8998.c       |  3 ---
 6 files changed, 14 insertions(+), 25 deletions(-)

diff --git a/sound/soc/codecs/arizona-jack.c b/sound/soc/codecs/arizona-jack.c
index ef235edc4d20..166be4f12f54 100644
--- a/sound/soc/codecs/arizona-jack.c
+++ b/sound/soc/codecs/arizona-jack.c
@@ -1077,6 +1077,11 @@ static int arizona_extcon_device_get_pdata(struct device *dev,
 	return 0;
 }
 
+static void arizona_jack_put_gpio(void *data)
+{
+	gpiod_put(data);
+}
+
 int arizona_jack_codec_dev_probe(struct arizona_priv *info, struct device *dev)
 {
 	struct arizona *arizona = info->arizona;
@@ -1149,10 +1154,13 @@ int arizona_jack_codec_dev_probe(struct arizona_priv *info, struct device *dev)
 	else
 		mode = GPIOD_OUT_LOW;
 
-	/* We can't use devm here because we need to do the get
-	 * against the MFD device, as that is where the of_node
-	 * will reside, but if we devm against that the GPIO
-	 * will not be freed if the extcon driver is unloaded.
+	/*
+	 * The GPIO has to be looked up on the MFD device, as that is where
+	 * the of_node resides, so devm_gpiod_get_optional() can't be used.
+	 * Put it through devres of the codec device instead. The codec
+	 * registers its component with devm after this, so on unbind the
+	 * component is unregistered, and jack detection is stopped, before
+	 * the GPIO is put.
 	 */
 	info->micd_pol_gpio = gpiod_get_optional(arizona->dev, "wlf,micd-pol", mode);
 	if (IS_ERR(info->micd_pol_gpio)) {
@@ -1161,17 +1169,11 @@ int arizona_jack_codec_dev_probe(struct arizona_priv *info, struct device *dev)
 		return ret;
 	}
 
-	return 0;
+	return devm_add_action_or_reset(dev, arizona_jack_put_gpio,
+					info->micd_pol_gpio);
 }
 EXPORT_SYMBOL_GPL(arizona_jack_codec_dev_probe);
 
-int arizona_jack_codec_dev_remove(struct arizona_priv *info)
-{
-	gpiod_put(info->micd_pol_gpio);
-	return 0;
-}
-EXPORT_SYMBOL_GPL(arizona_jack_codec_dev_remove);
-
 static int arizona_jack_enable_jack_detect(struct arizona_priv *info,
 					   struct snd_soc_jack *jack)
 {
diff --git a/sound/soc/codecs/arizona.h b/sound/soc/codecs/arizona.h
index 766a29a23893..2e283748a1e0 100644
--- a/sound/soc/codecs/arizona.h
+++ b/sound/soc/codecs/arizona.h
@@ -385,7 +385,6 @@ static inline int arizona_unregister_notifier(struct snd_soc_component *componen
 void arizona_get_audio_pdata(struct arizona *arizona);
 
 int arizona_jack_codec_dev_probe(struct arizona_priv *info, struct device *dev);
-int arizona_jack_codec_dev_remove(struct arizona_priv *info);
 
 int arizona_jack_set_jack(struct snd_soc_component *component,
 			  struct snd_soc_jack *jack, void *data);
diff --git a/sound/soc/codecs/wm5102.c b/sound/soc/codecs/wm5102.c
index b52f1d30c3c0..e19d1c219d93 100644
--- a/sound/soc/codecs/wm5102.c
+++ b/sound/soc/codecs/wm5102.c
@@ -2135,7 +2135,6 @@ static int wm5102_probe(struct platform_device *pdev)
 	arizona_free_irq(arizona, ARIZONA_IRQ_DSP_IRQ1, wm5102);
 err_jack_codec_dev:
 	pm_runtime_disable(&pdev->dev);
-	arizona_jack_codec_dev_remove(&wm5102->core);
 
 	return ret;
 }
@@ -2153,8 +2152,6 @@ static void wm5102_remove(struct platform_device *pdev)
 
 	arizona_set_irq_wake(arizona, ARIZONA_IRQ_DSP_IRQ1, 0);
 	arizona_free_irq(arizona, ARIZONA_IRQ_DSP_IRQ1, wm5102);
-
-	arizona_jack_codec_dev_remove(&wm5102->core);
 }
 
 static struct platform_driver wm5102_codec_driver = {
diff --git a/sound/soc/codecs/wm5110.c b/sound/soc/codecs/wm5110.c
index 34a6ef555530..0767411f7e86 100644
--- a/sound/soc/codecs/wm5110.c
+++ b/sound/soc/codecs/wm5110.c
@@ -2498,7 +2498,6 @@ static int wm5110_probe(struct platform_device *pdev)
 	arizona_free_irq(arizona, ARIZONA_IRQ_DSP_IRQ1, wm5110);
 err_jack_codec_dev:
 	pm_runtime_disable(&pdev->dev);
-	arizona_jack_codec_dev_remove(&wm5110->core);
 
 	return ret;
 }
@@ -2518,8 +2517,6 @@ static void wm5110_remove(struct platform_device *pdev)
 
 	arizona_set_irq_wake(arizona, ARIZONA_IRQ_DSP_IRQ1, 0);
 	arizona_free_irq(arizona, ARIZONA_IRQ_DSP_IRQ1, wm5110);
-
-	arizona_jack_codec_dev_remove(&wm5110->core);
 }
 
 static struct platform_driver wm5110_codec_driver = {
diff --git a/sound/soc/codecs/wm8997.c b/sound/soc/codecs/wm8997.c
index f4608c1f16bb..0bfd167c61d3 100644
--- a/sound/soc/codecs/wm8997.c
+++ b/sound/soc/codecs/wm8997.c
@@ -1181,7 +1181,6 @@ static int wm8997_probe(struct platform_device *pdev)
 	arizona_free_spk_irqs(arizona);
 err_jack_codec_dev:
 	pm_runtime_disable(&pdev->dev);
-	arizona_jack_codec_dev_remove(&wm8997->core);
 
 	return ret;
 }
@@ -1194,8 +1193,6 @@ static void wm8997_remove(struct platform_device *pdev)
 	pm_runtime_disable(&pdev->dev);
 
 	arizona_free_spk_irqs(arizona);
-
-	arizona_jack_codec_dev_remove(&wm8997->core);
 }
 
 static struct platform_driver wm8997_codec_driver = {
diff --git a/sound/soc/codecs/wm8998.c b/sound/soc/codecs/wm8998.c
index 9eb82d46346c..68c49e465fd5 100644
--- a/sound/soc/codecs/wm8998.c
+++ b/sound/soc/codecs/wm8998.c
@@ -1397,7 +1397,6 @@ static int wm8998_probe(struct platform_device *pdev)
 	arizona_free_spk_irqs(arizona);
 err_pm_disable:
 	pm_runtime_disable(&pdev->dev);
-	arizona_jack_codec_dev_remove(&wm8998->core);
 
 	return ret;
 }
@@ -1410,8 +1409,6 @@ static void wm8998_remove(struct platform_device *pdev)
 	pm_runtime_disable(&pdev->dev);
 
 	arizona_free_spk_irqs(arizona);
-
-	arizona_jack_codec_dev_remove(&wm8998->core);
 }
 
 static struct platform_driver wm8998_codec_driver = {

-- 
2.34.1

