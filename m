From: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
Date: Tue, 01 Dec 2026 23:11:57 +0400
Subject: [PATCH 1/4] ASoC: adau7002: Allocate private data in platform
 probe
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261201-s2p-asoc-bind-v1-1-2f9fb8031225@mbzuai.ac.ae>
References: <20261201-s2p-asoc-bind-v1-0-2f9fb8031225@mbzuai.ac.ae>
In-Reply-To: <20261201-s2p-asoc-bind-v1-0-2f9fb8031225@mbzuai.ac.ae>
To: Lars-Peter Clausen <lars@metafoo.de>, 
 =?utf-8?q?Nuno_S=C3=A1?= <nuno.sa@analog.com>, 
 Liam Girdwood <lgirdwood@gmail.com>, Mark Brown <broonie@kernel.org>, 
 Jaroslav Kysela <perex@perex.cz>, Takashi Iwai <tiwai@suse.com>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 Peter Ujfalusi <peter.ujfalusi@linux.intel.com>, 
 Linus Walleij <linusw@kernel.org>
Cc: linux-sound@vger.kernel.org, linux-kernel@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, linux-mediatek@lists.infradead.org, 
 Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796152323; l=2576;
 i=arina.kharlamova@mbzuai.ac.ae; s=20261123; h=from:subject:message-id;
 bh=88HJ/YZStio6wJPgXM/GOZ8rwO+2M2o1SBCtJeOLUVI=;
 b=UdL1ONBUBX4bNDubrbMYYHqI3NtRzVUU8E9MIqsDHQCg6mqT9AhFPKovZDPclLi1L0XUZuD/L
 dp4NVBsW8axBCXpYLNBajasfJc0QQB5OF2yLFABbj7SfiAWOSJ4/g5u
X-Developer-Key: i=arina.kharlamova@mbzuai.ac.ae; a=ed25519;
 pk=DzQWwMpUtJvSDuzprqvRdbrC72n4Sq8dW6cq3NRt2Mk=
X-Endpoint-Received: by B4 Relay for arina.kharlamova@mbzuai.ac.ae/20261123 with auth_id=1625
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

adau7002_component_probe() allocates the driver private data with
devm_kzalloc_obj() on the platform device. The component probe runs
every time a sound card binds the component, but the allocation is
released only when the platform device is unbound, so every card bind
leaves one more allocation behind.

Allocate the private data and read the "wakeup-delay-ms" property in
adau7002_probe() instead and drop the component probe callback. The
component is registered on the same device, so
snd_soc_component_get_drvdata() in adau7002_aif_event() still finds it.

Fixes: 7b57085a33ce ("ASoC: ADAU7002: Add optional delay before start of capture")
Signed-off-by: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
---
 sound/soc/codecs/adau7002.c | 28 +++++++++++-----------------
 1 file changed, 11 insertions(+), 17 deletions(-)

diff --git a/sound/soc/codecs/adau7002.c b/sound/soc/codecs/adau7002.c
index 97f54bca1539..3bf48a80153f 100644
--- a/sound/soc/codecs/adau7002.c
+++ b/sound/soc/codecs/adau7002.c
@@ -37,22 +37,6 @@ static int adau7002_aif_event(struct snd_soc_dapm_widget *w,
 	return 0;
 }
 
-static int adau7002_component_probe(struct snd_soc_component *component)
-{
-	struct adau7002_priv *adau7002;
-
-	adau7002 = devm_kzalloc_obj(component->dev, *adau7002);
-	if (!adau7002)
-		return -ENOMEM;
-
-	device_property_read_u32(component->dev, "wakeup-delay-ms",
-				 &adau7002->wakeup_delay);
-
-	snd_soc_component_set_drvdata(component, adau7002);
-
-	return 0;
-}
-
 static const struct snd_soc_dapm_widget adau7002_widgets[] = {
 	SND_SOC_DAPM_AIF_OUT_E("ADAU AIF", "Capture", 0,
 			       SND_SOC_NOPM, 0, 0, adau7002_aif_event,
@@ -82,7 +66,6 @@ static struct snd_soc_dai_driver adau7002_dai = {
 };
 
 static const struct snd_soc_component_driver adau7002_component_driver = {
-	.probe			= adau7002_component_probe,
 	.dapm_widgets		= adau7002_widgets,
 	.num_dapm_widgets	= ARRAY_SIZE(adau7002_widgets),
 	.dapm_routes		= adau7002_routes,
@@ -94,6 +77,17 @@ static const struct snd_soc_component_driver adau7002_component_driver = {
 
 static int adau7002_probe(struct platform_device *pdev)
 {
+	struct adau7002_priv *adau7002;
+
+	adau7002 = devm_kzalloc_obj(&pdev->dev, *adau7002);
+	if (!adau7002)
+		return -ENOMEM;
+
+	device_property_read_u32(&pdev->dev, "wakeup-delay-ms",
+				 &adau7002->wakeup_delay);
+
+	platform_set_drvdata(pdev, adau7002);
+
 	return devm_snd_soc_register_component(&pdev->dev,
 			&adau7002_component_driver,
 			&adau7002_dai, 1);

-- 
Git-157)

