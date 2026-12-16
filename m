From: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
Date: Thu, 17 Dec 2026 02:30:23 +0530
Subject: [PATCH v3 14/16] ASoC: codecs: tfa9865: Get the chip data from the
 match table
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261217-aries-audio-v3-14-d756b6ec56c3@yahoo.com>
References: <20261217-aries-audio-v3-0-d756b6ec56c3@yahoo.com>
In-Reply-To: <20261217-aries-audio-v3-0-d756b6ec56c3@yahoo.com>
To: Liam Girdwood <lgirdwood@gmail.com>, Mark Brown <broonie@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 Jiaxin Yu <jiaxin.yu@mediatek.com>, Shane Chien <shane.chien@mediatek.com>, 
 Chen-Yu Tsai <wenst@chromium.org>, Jaroslav Kysela <perex@perex.cz>, 
 Takashi Iwai <tiwai@suse.com>, bui duc phuc <phucduc.bui@gmail.com>, 
 Philipp Zabel <p.zabel@pengutronix.de>
Cc: linux-sound@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-mediatek@lists.infradead.org, phone-devel@vger.kernel.org, 
 David Heidelberg <david@ixit.cz>, Stephan Gerhold <stephan@gerhold.net>, 
 Venkat Yadlapati <venkat.yadlapati@yahoo.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797454810; l=4972;
 i=venkat.yadlapati@yahoo.com; s=20261023; h=from:subject:message-id;
 bh=hhFGmCKphLzS0CzgxlhfanBkS+ytGlT94pyOgY6Z9YA=;
 b=e2h0YQr9/SyV5PJHKfVEtS9NW4/fCu83jm6AE+LzkrOK7MS3DYX02JEg2fvI2uOcHnycnryQS
 J5zAtDLEC1dDW1+WwfyTT2hIdaiprwAZecFL1Rj3BNlCg70JD9PhzYk
X-Developer-Key: i=venkat.yadlapati@yahoo.com; a=ed25519;
 pk=e8KStCtEMvUP1Se/riB/KVnDAQFEVR2Dw2PcuA8/eME=
X-Endpoint-Received: by B4 Relay for venkat.yadlapati@yahoo.com/20261023 with auth_id=1303
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Move the identification and initialization of the TFA9865 into a
callback, and take it, the regmap configuration and the component and
DAI drivers from the match data, to support more chips of the family.

Devices instantiated from user space match the OF table by name, but
i2c_get_match_data() doesn't find their data: add an I2C device
ID table with the same data.

Signed-off-by: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
---
 sound/soc/codecs/tfa9865.c | 82 +++++++++++++++++++++++++++++++++-------------
 1 file changed, 60 insertions(+), 22 deletions(-)

diff --git a/sound/soc/codecs/tfa9865.c b/sound/soc/codecs/tfa9865.c
index ca1a458e6f65..d86ba7873d8a 100644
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
@@ -353,46 +401,36 @@ static int tfa9865_i2c_probe(struct i2c_client *i2c)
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
 
+static const struct i2c_device_id tfa9865_i2c_id[] = {
+	{ .name = "tfa9865", .driver_data = (kernel_ulong_t)&tfa9865_data },
+	{ }
+};
+MODULE_DEVICE_TABLE(i2c, tfa9865_i2c_id);
+
 static struct i2c_driver tfa9865_i2c_driver = {
 	.driver = {
 		.name = "tfa9865",
 		.of_match_table = tfa9865_of_match,
 	},
 	.probe = tfa9865_i2c_probe,
+	.id_table = tfa9865_i2c_id,
 };
 module_i2c_driver(tfa9865_i2c_driver);
 

-- 
2.56.1

