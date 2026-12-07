From: Suyuan Wang <shyckless@gmail.com>
Date: Mon, 07 Dec 2026 13:54:29 +0000
Subject: [PATCH v2 2/2] ASoC: arizona: Disable jack detection when the
 component is removed
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261207-arizona-jack-remove-v2-2-1b6e02205b07@gmail.com>
References: <20261207-arizona-jack-remove-v2-0-1b6e02205b07@gmail.com>
In-Reply-To: <20261207-arizona-jack-remove-v2-0-1b6e02205b07@gmail.com>
To: lgirdwood@gmail.com, broonie@kernel.org
Cc: ckeepax@opensource.cirrus.com, perex@perex.cz, 
 patches@opensource.cirrus.com, linux-kernel@vger.kernel.org, 
 linux-sound@vger.kernel.org, hansg@kernel.org, tiwai@suse.com
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796651668; l=8012;
 i=shyckless@gmail.com; s=default; h=from:subject:message-id;
 bh=G7uMSFBlETrR7kH0JzUlKXQ5B3rdTuTkigAqAfb08GY=;
 b=UtCFC/dZJxpqItpTb/PScx/ftwFIp041MQDNMNsCjZX37cTGwrWKkSy5w8FRr/4ceTTyZ8C+W
 rCq3ztECtpWCxg7PH+Z3yG1SyPkGzMsV9sRuVU6XaUjFLz13obYlSZk
X-Developer-Key: i=shyckless@gmail.com; a=ed25519;
 pk=pMtccVGiWES3bV+7YBFuBclkvq2n2HBHQ5azaBrK2lY=
X-Endpoint-Received: by B4 Relay for shyckless@gmail.com/default with auth_id=1498
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Suyuan Wang <stevewong@hust.edu.cn>

The wm5102, wm5110, wm8997 and wm8998 codecs start jack detection when
the machine driver calls snd_soc_component_set_jack().
arizona_jack_enable_jack_detect() then requests the jack, MICDET and
HPDET interrupts of the arizona MFD with the codec's struct arizona_priv
as the cookie, and keeps the snd_soc_jack pointer in info->jack. Only
set_jack(NULL) frees these interrupts and cancels the detection works.

Nothing calls set_jack(NULL) on teardown. The component_remove
callbacks don't, and neither does bytcr_wm5102, the only machine driver
that sets a jack on these codecs. The interrupts belong to the MFD, so
they stay registered after the card or the codec goes away:

- When the card is unbound, the snd_soc_jack in the machine driver's
  private data is freed, but jack detection stays active and can still
  report events to it.
- When the codec is unbound, its private data, which contains struct
  arizona_priv, is freed while the interrupts still use it as cookie.

A later headphone plug or unplug can then run the handlers, or the
works they queue, on freed memory.

Before commit 37dbabf14ff6 ("ASoC: arizona: Make the wm5102, wm5110,
wm8997 and wm8998 drivers use the new jack library"), jack detection
was done by the extcon-arizona driver, which freed these interrupts and
cancelled the works in its own remove callback.

Disable jack detection in the component_remove callbacks. The component
is removed both when the card and when the codec is unbound, and
disabling does nothing if no jack is set. When the card is bound again,
the machine driver sets the jack again.

The codecs register their component with devm, so on codec unbind
their platform remove callback runs before the component is removed,
and puts the micd-pol GPIO that the jack handlers still use. Register
the component explicitly instead, and unregister it first in the
platform remove callback. Card and codec unbind then both stop jack
detection through component_remove, serialized by the ASoC core, before
the codec releases anything else.

Found with a static analysis tool and checked by hand.

Fixes: 37dbabf14ff6 ("ASoC: arizona: Make the wm5102, wm5110, wm8997 and wm8998 drivers use the new jack library")
Cc: stable@vger.kernel.org
Co-developed-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Suyuan Wang <stevewong@hust.edu.cn>
---
Compile tested on x86_64 (W=1, no new warnings). I don't have hardware
with these codecs.
---
 sound/soc/codecs/wm5102.c | 12 ++++++++----
 sound/soc/codecs/wm5110.c | 12 ++++++++----
 sound/soc/codecs/wm8997.c | 12 ++++++++----
 sound/soc/codecs/wm8998.c | 12 ++++++++----
 4 files changed, 32 insertions(+), 16 deletions(-)

diff --git a/sound/soc/codecs/wm5102.c b/sound/soc/codecs/wm5102.c
index b52f1d30c3c0..38156a511f38 100644
--- a/sound/soc/codecs/wm5102.c
+++ b/sound/soc/codecs/wm5102.c
@@ -1982,6 +1982,8 @@ static void wm5102_component_remove(struct snd_soc_component *component)
 {
 	struct wm5102_priv *priv = snd_soc_component_get_drvdata(component);
 
+	arizona_jack_set_jack(component, NULL, NULL);
+
 	wm_adsp2_component_remove(&priv->core.adsp[0], component);
 
 	priv->core.arizona->dapm = NULL;
@@ -2117,10 +2119,10 @@ static int wm5102_probe(struct platform_device *pdev)
 	if (ret < 0)
 		goto err_dsp_irq;
 
-	ret = devm_snd_soc_register_component(&pdev->dev,
-					      &soc_component_dev_wm5102,
-					      wm5102_dai,
-					      ARRAY_SIZE(wm5102_dai));
+	ret = snd_soc_register_component(&pdev->dev,
+					 &soc_component_dev_wm5102,
+					 wm5102_dai,
+					 ARRAY_SIZE(wm5102_dai));
 	if (ret < 0) {
 		dev_err(&pdev->dev, "Failed to register component: %d\n", ret);
 		goto err_spk_irqs;
@@ -2145,6 +2147,8 @@ static void wm5102_remove(struct platform_device *pdev)
 	struct wm5102_priv *wm5102 = platform_get_drvdata(pdev);
 	struct arizona *arizona = wm5102->core.arizona;
 
+	snd_soc_unregister_component(&pdev->dev);
+
 	pm_runtime_disable(&pdev->dev);
 
 	wm_adsp2_remove(&wm5102->core.adsp[0]);
diff --git a/sound/soc/codecs/wm5110.c b/sound/soc/codecs/wm5110.c
index 34a6ef555530..55f887eb33e5 100644
--- a/sound/soc/codecs/wm5110.c
+++ b/sound/soc/codecs/wm5110.c
@@ -2340,6 +2340,8 @@ static void wm5110_component_remove(struct snd_soc_component *component)
 	struct wm5110_priv *priv = snd_soc_component_get_drvdata(component);
 	int i;
 
+	arizona_jack_set_jack(component, NULL, NULL);
+
 	for (i = 0; i < WM5110_NUM_ADSP; ++i)
 		wm_adsp2_component_remove(&priv->core.adsp[i], component);
 
@@ -2480,10 +2482,10 @@ static int wm5110_probe(struct platform_device *pdev)
 	if (ret < 0)
 		goto err_dsp_irq;
 
-	ret = devm_snd_soc_register_component(&pdev->dev,
-					      &soc_component_dev_wm5110,
-					      wm5110_dai,
-					      ARRAY_SIZE(wm5110_dai));
+	ret = snd_soc_register_component(&pdev->dev,
+					 &soc_component_dev_wm5110,
+					 wm5110_dai,
+					 ARRAY_SIZE(wm5110_dai));
 	if (ret < 0) {
 		dev_err(&pdev->dev, "Failed to register component: %d\n", ret);
 		goto err_spk_irqs;
@@ -2509,6 +2511,8 @@ static void wm5110_remove(struct platform_device *pdev)
 	struct arizona *arizona = wm5110->core.arizona;
 	int i;
 
+	snd_soc_unregister_component(&pdev->dev);
+
 	pm_runtime_disable(&pdev->dev);
 
 	for (i = 0; i < WM5110_NUM_ADSP; i++)
diff --git a/sound/soc/codecs/wm8997.c b/sound/soc/codecs/wm8997.c
index f4608c1f16bb..f497011c86cd 100644
--- a/sound/soc/codecs/wm8997.c
+++ b/sound/soc/codecs/wm8997.c
@@ -1077,6 +1077,8 @@ static void wm8997_component_remove(struct snd_soc_component *component)
 {
 	struct wm8997_priv *priv = snd_soc_component_get_drvdata(component);
 
+	arizona_jack_set_jack(component, NULL, NULL);
+
 	priv->core.arizona->dapm = NULL;
 }
 
@@ -1166,10 +1168,10 @@ static int wm8997_probe(struct platform_device *pdev)
 	if (ret < 0)
 		goto err_jack_codec_dev;
 
-	ret = devm_snd_soc_register_component(&pdev->dev,
-					      &soc_component_dev_wm8997,
-					      wm8997_dai,
-					      ARRAY_SIZE(wm8997_dai));
+	ret = snd_soc_register_component(&pdev->dev,
+					 &soc_component_dev_wm8997,
+					 wm8997_dai,
+					 ARRAY_SIZE(wm8997_dai));
 	if (ret < 0) {
 		dev_err(&pdev->dev, "Failed to register component: %d\n", ret);
 		goto err_spk_irqs;
@@ -1191,6 +1193,8 @@ static void wm8997_remove(struct platform_device *pdev)
 	struct wm8997_priv *wm8997 = platform_get_drvdata(pdev);
 	struct arizona *arizona = wm8997->core.arizona;
 
+	snd_soc_unregister_component(&pdev->dev);
+
 	pm_runtime_disable(&pdev->dev);
 
 	arizona_free_spk_irqs(arizona);
diff --git a/sound/soc/codecs/wm8998.c b/sound/soc/codecs/wm8998.c
index 9eb82d46346c..758f50ae145c 100644
--- a/sound/soc/codecs/wm8998.c
+++ b/sound/soc/codecs/wm8998.c
@@ -1301,6 +1301,8 @@ static void wm8998_component_remove(struct snd_soc_component *component)
 {
 	struct wm8998_priv *priv = snd_soc_component_get_drvdata(component);
 
+	arizona_jack_set_jack(component, NULL, NULL);
+
 	priv->core.arizona->dapm = NULL;
 }
 
@@ -1382,10 +1384,10 @@ static int wm8998_probe(struct platform_device *pdev)
 	if (ret < 0)
 		goto err_pm_disable;
 
-	ret = devm_snd_soc_register_component(&pdev->dev,
-					      &soc_component_dev_wm8998,
-					      wm8998_dai,
-					      ARRAY_SIZE(wm8998_dai));
+	ret = snd_soc_register_component(&pdev->dev,
+					 &soc_component_dev_wm8998,
+					 wm8998_dai,
+					 ARRAY_SIZE(wm8998_dai));
 	if (ret < 0) {
 		dev_err(&pdev->dev, "Failed to register component: %d\n", ret);
 		goto err_spk_irqs;
@@ -1407,6 +1409,8 @@ static void wm8998_remove(struct platform_device *pdev)
 	struct wm8998_priv *wm8998 = platform_get_drvdata(pdev);
 	struct arizona *arizona = wm8998->core.arizona;
 
+	snd_soc_unregister_component(&pdev->dev);
+
 	pm_runtime_disable(&pdev->dev);
 
 	arizona_free_spk_irqs(arizona);

-- 
2.34.1

