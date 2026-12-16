From: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
Date: Wed, 16 Dec 2026 21:32:52 +0530
Subject: [PATCH v2 12/14] ASoC: codecs: tfa9865: Get the chip data from the
 match table
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261216-aries-audio-v2-12-1bfa21fab238@yahoo.com>
References: <20261216-aries-audio-v2-0-1bfa21fab238@yahoo.com>
In-Reply-To: <20261216-aries-audio-v2-0-1bfa21fab238@yahoo.com>
To: Liam Girdwood <lgirdwood@gmail.com>, Mark Brown <broonie@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 Jiaxin Yu <jiaxin.yu@mediatek.com>, Shane Chien <shane.chien@mediatek.com>, 
 Jaroslav Kysela <perex@perex.cz>, Takashi Iwai <tiwai@suse.com>, 
 bui duc phuc <phucduc.bui@gmail.com>, 
 Philipp Zabel <p.zabel@pengutronix.de>
Cc: linux-sound@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-mediatek@lists.infradead.org, phone-devel@vger.kernel.org, 
 David Heidelberg <david@ixit.cz>, Stephan Gerhold <stephan@gerhold.net>, 
 Venkat Yadlapati <venkat.yadlapati@yahoo.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797436961; l=4397;
 i=venkat.yadlapati@yahoo.com; s=20261023; h=from:subject:message-id;
 bh=yXn9vQsQ5KSpyHI5sUplYCzsv1of6BdUCCiIXDZZEKQ=;
 b=UKsFgBQOrpyhfN1PhyrQUcpZwkrdhZNeHjUBUGxM3H+L9tyVJqUhAeRoU1r9E/+VTOOZzMpXO
 clgIOmDS4xrBLwb7E8d7BeJuNGxjLxmAITAUKSqGNb2FhgvHN3pLdHY
X-Developer-Key: i=venkat.yadlapati@yahoo.com; a=ed25519;
 pk=e8KStCtEMvUP1Se/riB/KVnDAQFEVR2Dw2PcuA8/eME=
X-Endpoint-Received: by B4 Relay for venkat.yadlapati@yahoo.com/20261023 with auth_id=1303
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Move the identification and initialization of the TFA9865 into a
callback, and take it, the regmap configuration and the component and
DAI drivers from the OF match data, to support more chips of the family.

No functional change.

Signed-off-by: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
---
 sound/soc/codecs/tfa9865.c | 75 ++++++++++++++++++++++++++++++++--------------
 1 file changed, 53 insertions(+), 22 deletions(-)

diff --git a/sound/soc/codecs/tfa9865.c b/sound/soc/codecs/tfa9865.c
index ca1a458e6f65..37d51769a9a6 100644
--- a/sound/soc/codecs/tfa9865.c
+++ b/sound/soc/codecs/tfa9865.c
@@ -64,6 +64,14 @@ struct tfa9865 {
 	bool unmuted;
 };
 
+struct tfa9865_data {
+	const struct regmap_config *regmap_config;
+	const struct snd_soc_component_driver *component;
+	struct snd_soc_dai_driver *dai;
+	/* identifies the chip and brings it to its initial state */
+	int (*init)(struct tfa9865 *tfa9865, struct device *dev);
+};
+
 /*
  * The amplifier is enabled only while the output path is powered and the
  * stream is unmuted. Enabling it before the I2S clocks run makes it pop.
@@ -322,13 +330,53 @@ static int tfa9865_init(struct tfa9865 *tfa9865)
 	return regmap_set_bits(regmap, TFA9865_SYS_CTRL1, TFA9865_SYS_CTRL1_MANSCONF);
 }
 
+static int tfa9865_b0_setup(struct tfa9865 *tfa9865, struct device *dev)
+{
+	unsigned int val, devrev;
+	int ret;
+
+	ret = regmap_read(tfa9865->regmap, TFA9865_REVISIONNUMBER, &val);
+	if (ret)
+		return dev_err_probe(dev, ret, "failed to read revision number\n");
+
+	if (FIELD_GET(TFA9865_REVISIONNUMBER_FAM, val) != TFA9865_FAMILY ||
+	    FIELD_GET(TFA9865_REVISIONNUMBER_REV, val) != TFA9865_REVISION)
+		return dev_err_probe(dev, -ENODEV, "unknown revision number %#x\n", val);
+
+	ret = regmap_read(tfa9865->regmap, TFA9865_DEVICE_INFO, &val);
+	if (ret)
+		return ret;
+
+	/* Only the B0 init sequence is known */
+	devrev = FIELD_GET(TFA9865_DEVICE_INFO_DEVREV, val);
+	if (((devrev >> 2) & 0x3) != 1 || (devrev & 0xf0))
+		return dev_err_probe(dev, -ENODEV, "unsupported device revision %#x\n", devrev);
+
+	ret = tfa9865_init(tfa9865);
+	if (ret)
+		return dev_err_probe(dev, ret, "failed to initialize\n");
+
+	return 0;
+}
+
+static const struct tfa9865_data tfa9865_data = {
+	.regmap_config = &tfa9865_regmap,
+	.component = &tfa9865_component,
+	.dai = &tfa9865_dai,
+	.init = tfa9865_b0_setup,
+};
+
 static int tfa9865_i2c_probe(struct i2c_client *i2c)
 {
 	struct device *dev = &i2c->dev;
+	const struct tfa9865_data *data;
 	struct tfa9865 *tfa9865;
-	unsigned int val, devrev;
 	int ret;
 
+	data = i2c_get_match_data(i2c);
+	if (!data)
+		return -ENODEV;
+
 	tfa9865 = devm_kzalloc(dev, sizeof(*tfa9865), GFP_KERNEL);
 	if (!tfa9865)
 		return -ENOMEM;
@@ -353,36 +401,19 @@ static int tfa9865_i2c_probe(struct i2c_client *i2c)
 		usleep_range(1000, 2000);
 	}
 
-	tfa9865->regmap = devm_regmap_init_i2c(i2c, &tfa9865_regmap);
+	tfa9865->regmap = devm_regmap_init_i2c(i2c, data->regmap_config);
 	if (IS_ERR(tfa9865->regmap))
 		return PTR_ERR(tfa9865->regmap);
 
-	ret = regmap_read(tfa9865->regmap, TFA9865_REVISIONNUMBER, &val);
-	if (ret)
-		return dev_err_probe(dev, ret, "failed to read revision number\n");
-
-	if (FIELD_GET(TFA9865_REVISIONNUMBER_FAM, val) != TFA9865_FAMILY ||
-	    FIELD_GET(TFA9865_REVISIONNUMBER_REV, val) != TFA9865_REVISION)
-		return dev_err_probe(dev, -ENODEV, "unknown revision number %#x\n", val);
-
-	ret = regmap_read(tfa9865->regmap, TFA9865_DEVICE_INFO, &val);
+	ret = data->init(tfa9865, dev);
 	if (ret)
 		return ret;
 
-	/* Only the B0 init sequence is known */
-	devrev = FIELD_GET(TFA9865_DEVICE_INFO_DEVREV, val);
-	if (((devrev >> 2) & 0x3) != 1 || (devrev & 0xf0))
-		return dev_err_probe(dev, -ENODEV, "unsupported device revision %#x\n", devrev);
-
-	ret = tfa9865_init(tfa9865);
-	if (ret)
-		return dev_err_probe(dev, ret, "failed to initialize\n");
-
-	return devm_snd_soc_register_component(dev, &tfa9865_component, &tfa9865_dai, 1);
+	return devm_snd_soc_register_component(dev, data->component, data->dai, 1);
 }
 
 static const struct of_device_id tfa9865_of_match[] = {
-	{ .compatible = "nxp,tfa9865" },
+	{ .compatible = "nxp,tfa9865", .data = &tfa9865_data },
 	{ }
 };
 MODULE_DEVICE_TABLE(of, tfa9865_of_match);

-- 
2.56.1

