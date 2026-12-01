From: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
Date: Tue, 01 Dec 2026 23:22:53 +0400
Subject: [PATCH 3/3] ASoC: codecs: ES8326: Keep mclk enabled while the
 device is bound
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261201-s2p-asoc-es-v1-3-a628a12e89ad@mbzuai.ac.ae>
References: <20261201-s2p-asoc-es-v1-0-a628a12e89ad@mbzuai.ac.ae>
In-Reply-To: <20261201-s2p-asoc-es-v1-0-a628a12e89ad@mbzuai.ac.ae>
To: Liam Girdwood <lgirdwood@gmail.com>, Mark Brown <broonie@kernel.org>, 
 Jaroslav Kysela <perex@perex.cz>, Takashi Iwai <tiwai@suse.com>, 
 Binbin Zhou <zhoubinbin@loongson.cn>, Zhang Yi <zhangyi@everest-semi.com>, 
 David Yang <yangxiaohua@everest-semi.com>
Cc: linux-sound@vger.kernel.org, 
 Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796152973; l=3262;
 i=arina.kharlamova@mbzuai.ac.ae; s=20261123; h=from:subject:message-id;
 bh=u0+KQDwXxlRo88AKUhHkhkcHZOJHWWaoA9IsTdGgzXw=;
 b=dTytFJGO8rjMd6Ve0LcspIr5BntjIFAllOliIg8sfSdWVEySdWRkC7Ebj6lVvKVRoKBzlmjVC
 59pwmsUssgiCv03q4mGcJ5Y0TDHa7jQejGRgp2jdAIY61Yhs5ygpvEv
X-Developer-Key: i=arina.kharlamova@mbzuai.ac.ae; a=ed25519;
 pk=DzQWwMpUtJvSDuzprqvRdbrC72n4Sq8dW6cq3NRt2Mk=
X-Endpoint-Received: by B4 Relay for arina.kharlamova@mbzuai.ac.ae/20261123 with auth_id=1625
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

es8326_i2c_probe() enables mclk, es8326_set_bias_level() enables it
again for SND_SOC_BIAS_ON and disables it for SND_SOC_BIAS_OFF, and
es8326_remove() forces SND_SOC_BIAS_OFF.

The bias level can go from OFF to STANDBY and back without reaching
ON: es8326_enable_micbias() forces the MICBIAS supplies for headset
button detection and from es8326_init() on resume. Each such cycle
disables the clock without a matching enable. The first one drops the
reference taken in probe, the next one makes the clk core warn
"already disabled" and "already unprepared". A second card bind and
unbind does the same.

Get the clock with devm_clk_get_optional_enabled() and remove the clock
calls from es8326_set_bias_level(), along with the SND_SOC_BIAS_OFF
call in es8326_remove() that only disabled the clock. In the common
case the clock already stayed on from probe; it is now held for as
long as the device is bound.

Fixes: 5c439937775d ("ASoC: codecs: add support for ES8326")
Signed-off-by: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
---
 sound/soc/codecs/es8326.c | 14 +-------------
 1 file changed, 1 insertion(+), 13 deletions(-)

diff --git a/sound/soc/codecs/es8326.c b/sound/soc/codecs/es8326.c
index 23e6f2c888ff..bf821835a446 100644
--- a/sound/soc/codecs/es8326.c
+++ b/sound/soc/codecs/es8326.c
@@ -795,14 +795,9 @@ static int es8326_set_bias_level(struct snd_soc_component *codec,
 				 enum snd_soc_bias_level level)
 {
 	struct es8326_priv *es8326 = snd_soc_component_get_drvdata(codec);
-	int ret;
 
 	switch (level) {
 	case SND_SOC_BIAS_ON:
-		ret = clk_prepare_enable(es8326->mclk);
-		if (ret)
-			return ret;
-
 		regmap_update_bits(es8326->regmap, ES8326_RESET, 0x02, 0x02);
 		usleep_range(5000, 10000);
 		regmap_write(es8326->regmap, ES8326_INTOUT_IO, es8326->interrupt_clk);
@@ -832,7 +827,6 @@ static int es8326_set_bias_level(struct snd_soc_component *codec,
 		regmap_update_bits(es8326->regmap, ES8326_CLK_MUX, 0x80, 0x80);
 		break;
 	case SND_SOC_BIAS_OFF:
-		clk_disable_unprepare(es8326->mclk);
 		break;
 	}
 
@@ -1401,7 +1395,6 @@ static void es8326_remove(struct snd_soc_component *component)
 	struct es8326_priv *es8326 = snd_soc_component_get_drvdata(component);
 
 	es8326_disable_jack_detect(component);
-	es8326_set_bias_level(component, SND_SOC_BIAS_OFF);
 	regmap_write(es8326->regmap, ES8326_CSM_I2C_STA, 0x01);
 	usleep_range(1000, 3000);
 	regmap_write(es8326->regmap, ES8326_CSM_I2C_STA, 0x00);
@@ -1465,7 +1458,7 @@ static int es8326_i2c_probe(struct i2c_client *i2c)
 		es8326->irq = -ENXIO;
 	}
 
-	es8326->mclk = devm_clk_get_optional(&i2c->dev, "mclk");
+	es8326->mclk = devm_clk_get_optional_enabled(&i2c->dev, "mclk");
 	if (IS_ERR(es8326->mclk)) {
 		dev_err(&i2c->dev, "unable to get mclk\n");
 		return PTR_ERR(es8326->mclk);
@@ -1473,11 +1466,6 @@ static int es8326_i2c_probe(struct i2c_client *i2c)
 	if (!es8326->mclk)
 		dev_warn(&i2c->dev, "assuming static mclk\n");
 
-	ret = clk_prepare_enable(es8326->mclk);
-	if (ret) {
-		dev_err(&i2c->dev, "unable to enable mclk\n");
-		return ret;
-	}
 	return devm_snd_soc_register_component(&i2c->dev,
 					&soc_component_dev_es8326,
 					&es8326_dai, 1);

-- 
Git-157)

