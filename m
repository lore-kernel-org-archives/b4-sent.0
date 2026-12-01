From: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
Date: Tue, 01 Dec 2026 23:11:58 +0400
Subject: [PATCH 2/4] ASoC: codecs: mt6358: Fix Avdd supply leak across card
 bind/unbind
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261201-s2p-asoc-bind-v1-2-2f9fb8031225@mbzuai.ac.ae>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796152323; l=2556;
 i=arina.kharlamova@mbzuai.ac.ae; s=20261123; h=from:subject:message-id;
 bh=JMVfdpD5W46zQWdBa/YCFbViIWlpGEYqW9HDF/lU71U=;
 b=pocO4MHJ7NiI/PwKRqxWyc0PTMJwmThkMOZLKI2N3ZKcOq7rk4Y/+hfC6I2m9XbMuI04/xn18
 c8/pTjlwAuQC4md2yZLXl8DyPlzWXVWlj6xqzbxndIyYF/w7xQbFKxo
X-Developer-Key: i=arina.kharlamova@mbzuai.ac.ae; a=ed25519;
 pk=DzQWwMpUtJvSDuzprqvRdbrC72n4Sq8dW6cq3NRt2Mk=
X-Endpoint-Received: by B4 Relay for arina.kharlamova@mbzuai.ac.ae/20261123 with auth_id=1625
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

mt6358_codec_probe() gets the Avdd supply with devm_regulator_get() on
the platform device and enables it, but the component has no remove
callback and the supply is never disabled. The component probe runs on
every card bind, while the devres of the platform device is released
only when the codec driver is unbound. Each card bind therefore adds
another regulator consumer and another enable, and the supply stays
enabled after the card is gone. When the codec driver is unbound,
_regulator_put() hits WARN_ON(regulator->enable_count) for each of
them.

Get the regulator once in the platform probe, so that it is released
after the component is unregistered, and disable it in a new component
remove callback.

Fixes: 6a8d4198ca80 ("ASoC: mediatek: mt6358: add codec driver")
Signed-off-by: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
---
 sound/soc/codecs/mt6358.c | 19 +++++++++++++------
 1 file changed, 13 insertions(+), 6 deletions(-)

diff --git a/sound/soc/codecs/mt6358.c b/sound/soc/codecs/mt6358.c
index 42b131dc5107..69f6040473c4 100644
--- a/sound/soc/codecs/mt6358.c
+++ b/sound/soc/codecs/mt6358.c
@@ -2338,12 +2338,6 @@ static int mt6358_codec_probe(struct snd_soc_component *cmpnt)
 
 	mt6358_codec_init_reg(priv);
 
-	priv->avdd_reg = devm_regulator_get(priv->dev, "Avdd");
-	if (IS_ERR(priv->avdd_reg)) {
-		dev_err(priv->dev, "%s() have no Avdd supply", __func__);
-		return PTR_ERR(priv->avdd_reg);
-	}
-
 	ret = regulator_enable(priv->avdd_reg);
 	if (ret)
 		return  ret;
@@ -2351,8 +2345,16 @@ static int mt6358_codec_probe(struct snd_soc_component *cmpnt)
 	return 0;
 }
 
+static void mt6358_codec_remove(struct snd_soc_component *cmpnt)
+{
+	struct mt6358_priv *priv = snd_soc_component_get_drvdata(cmpnt);
+
+	regulator_disable(priv->avdd_reg);
+}
+
 static const struct snd_soc_component_driver mt6358_soc_component_driver = {
 	.probe = mt6358_codec_probe,
+	.remove = mt6358_codec_remove,
 	.controls = mt6358_snd_controls,
 	.num_controls = ARRAY_SIZE(mt6358_snd_controls),
 	.dapm_widgets = mt6358_dapm_widgets,
@@ -2393,6 +2395,11 @@ static int mt6358_platform_driver_probe(struct platform_device *pdev)
 	if (IS_ERR(priv->regmap))
 		return PTR_ERR(priv->regmap);
 
+	priv->avdd_reg = devm_regulator_get(priv->dev, "Avdd");
+	if (IS_ERR(priv->avdd_reg))
+		return dev_err_probe(priv->dev, PTR_ERR(priv->avdd_reg),
+				     "failed to get Avdd supply\n");
+
 	mt6358_parse_dt(priv);
 
 	dev_info(priv->dev, "%s(), dev name %s\n",

-- 
Git-157)

