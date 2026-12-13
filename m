From: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
Date: Sun, 13 Dec 2026 14:04:53 +0530
Subject: [PATCH 09/11] ASoC: codecs: Add MediaTek MT6338
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-aries-audio-v1-9-686258d9d0d8@yahoo.com>
References: <20261213-aries-audio-v1-0-686258d9d0d8@yahoo.com>
In-Reply-To: <20261213-aries-audio-v1-0-686258d9d0d8@yahoo.com>
To: Liam Girdwood <lgirdwood@gmail.com>, Mark Brown <broonie@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 Jiaxin Yu <jiaxin.yu@mediatek.com>, Shane Chien <shane.chien@mediatek.com>, 
 Jaroslav Kysela <perex@perex.cz>, Takashi Iwai <tiwai@suse.com>, 
 Philipp Zabel <p.zabel@pengutronix.de>
Cc: linux-sound@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-mediatek@lists.infradead.org, phone-devel@vger.kernel.org, 
 Venkat Yadlapati <venkat.yadlapati@yahoo.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797150884; l=10935;
 i=venkat.yadlapati@yahoo.com; s=20261023; h=from:subject:message-id;
 bh=WQ0gjJkZs67yLSfnnfxbQzXbuRVuFF19vRAJDV+8YW4=;
 b=z81XUHvvm6R4voZpXt70Cufx/e9GRnxtzbmQBVjKoH6e/GkBWDMPR26fGcRbL3D3vESYFAM7t
 czNjdHPwpiqAeIrobJeAXER1bJvIsMIFbUqA/LcJXK0cafYo21uovYN
X-Developer-Key: i=venkat.yadlapati@yahoo.com; a=ed25519;
 pk=e8KStCtEMvUP1Se/riB/KVnDAQFEVR2Dw2PcuA8/eME=
X-Endpoint-Received: by B4 Relay for venkat.yadlapati@yahoo.com/20261023 with auth_id=1303
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add a driver for the MT6338 audio codec found on MT6983 (Dimensity 9000)
boards, controlled over I2C. Only analog microphone capture on AIN0 is
supported: the codec returns it to the AFE of the SoC over MTKAIF.

The power sequence and MTKAIF setup are based on the MediaTek downstream
driver.

Signed-off-by: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
---
 MAINTAINERS               |   7 ++
 sound/soc/codecs/Kconfig  |  10 ++
 sound/soc/codecs/Makefile |   2 +
 sound/soc/codecs/mt6338.c | 247 ++++++++++++++++++++++++++++++++++++++++++++++
 4 files changed, 266 insertions(+)

diff --git a/MAINTAINERS b/MAINTAINERS
index a6474e59d1e5..4d22c73e7e7e 100644
--- a/MAINTAINERS
+++ b/MAINTAINERS
@@ -17361,6 +17361,13 @@ M:	Roman Vivchar <rva333@protonmail.com>
 S:	Maintained
 F:	drivers/nvmem/mt6323-efuse.c
 
+MEDIATEK MT6338 AUDIO CODEC DRIVER
+M:	Venkat Yadlapati <venkat.yadlapati@yahoo.com>
+L:	linux-sound@vger.kernel.org
+S:	Maintained
+F:	Documentation/devicetree/bindings/sound/mediatek,mt6338.yaml
+F:	sound/soc/codecs/mt6338.c
+
 MEDIATEK MT6397 PMIC AUXADC DRIVER
 M:	Ryan Brue <ryanbrue.dev@gmail.com>
 L:	linux-iio@vger.kernel.org
diff --git a/sound/soc/codecs/Kconfig b/sound/soc/codecs/Kconfig
index f4f21560e5a3..e09d8c5d03f7 100644
--- a/sound/soc/codecs/Kconfig
+++ b/sound/soc/codecs/Kconfig
@@ -2959,6 +2959,16 @@ config SND_SOC_MT6358
 	  Enable support for the platform which uses MT6358 as
 	  external codec device.
 
+config SND_SOC_MT6338
+	tristate "MediaTek MT6338 analog microphone codec"
+	depends on I2C
+	select REGMAP_I2C
+	help
+	  Enable support for the MediaTek MT6338 audio codec, found on
+	  boards with the MediaTek Dimensity 9000 (MT6983). Only analog
+	  microphone capture is supported: the codec returns it to the AFE
+	  of the SoC over the MTKAIF interface.
+
 config SND_SOC_MT6359
 	tristate "MediaTek MT6359 Codec"
 	depends on MTK_PMIC_WRAP
diff --git a/sound/soc/codecs/Makefile b/sound/soc/codecs/Makefile
index a8a7fd6598c6..4959c70a67ff 100644
--- a/sound/soc/codecs/Makefile
+++ b/sound/soc/codecs/Makefile
@@ -198,6 +198,7 @@ snd-soc-msm8916-digital-y := msm8916-wcd-digital.o
 snd-soc-mt6351-y := mt6351.o
 snd-soc-mt6357-y := mt6357.o
 snd-soc-mt6358-y := mt6358.o
+snd-soc-mt6338-y := mt6338.o
 snd-soc-mt6359-y := mt6359.o
 snd-soc-mt6359-accdet-y := mt6359-accdet.o
 snd-soc-mt6660-y := mt6660.o
@@ -648,6 +649,7 @@ obj-$(CONFIG_SND_SOC_MSM8916_WCD_DIGITAL) +=snd-soc-msm8916-digital.o
 obj-$(CONFIG_SND_SOC_MT6351)	+= snd-soc-mt6351.o
 obj-$(CONFIG_SND_SOC_MT6357)	+= snd-soc-mt6357.o
 obj-$(CONFIG_SND_SOC_MT6358)	+= snd-soc-mt6358.o
+obj-$(CONFIG_SND_SOC_MT6338)	+= snd-soc-mt6338.o
 obj-$(CONFIG_SND_SOC_MT6359)	+= snd-soc-mt6359.o
 obj-$(CONFIG_SND_SOC_MT6359_ACCDET) += mt6359-accdet.o
 obj-$(CONFIG_SND_SOC_MT6660)	+= snd-soc-mt6660.o
diff --git a/sound/soc/codecs/mt6338.c b/sound/soc/codecs/mt6338.c
new file mode 100644
index 000000000000..296920e39748
--- /dev/null
+++ b/sound/soc/codecs/mt6338.c
@@ -0,0 +1,247 @@
+// SPDX-License-Identifier: GPL-2.0-only
+/*
+ * MediaTek MT6338 analog microphone capture.
+ *
+ * The AIN0 power sequence and MTKAIF setup are based on the MediaTek
+ * downstream codec driver, Copyright (c) 2020 MediaTek Inc.
+ */
+
+#include <linux/bits.h>
+#include <linux/clk.h>
+#include <linux/delay.h>
+#include <linux/i2c.h>
+#include <linux/module.h>
+#include <linux/regmap.h>
+#include <sound/soc.h>
+
+#define MT6338_SWCID_H		0x000b
+#define MT6338_SWCID		0x38
+#define MT6338_GPIO_MODE3	0x00b2
+#define MT6338_CLKSQ_CON0	0x098f
+#define MT6338_AUD_CKPDN	0x230b
+#define MT6338_AUD_PAD_TOP	0x232b
+#define MT6338_AUD_SRAM		0x2331
+#define MT6338_DCCLK1_CFG0	0x2332
+#define MT6338_DCCLK1_CFG1	0x2333
+#define MT6338_DCCLK1_CFG2	0x2334
+#define MT6338_AUDIO_TOP_CON0	0x2387
+#define MT6338_AFE_TOP_CON0	0x238b
+#define MT6338_MTKAIF_MUX	0x238f
+#define MT6338_AFE_UL_DL_CON0	0x2509
+#define MT6338_UL_SRC_CON2	0x250b
+#define MT6338_UL_SRC_CON1	0x250c
+#define MT6338_UL_SRC_CON0	0x250d
+#define MT6338_MTKAIF_TX0	0x2c87
+#define MT6338_MTKAIF_TX1	0x2c88
+#define MT6338_MTKAIF_TX_CFG	0x2c89
+#define MT6338_LEFT_PGA		0x2e88
+#define MT6338_LEFT_ADC		0x2e89
+#define MT6338_AUDENC_MODE	0x2e94
+#define MT6338_AUDADC_MODE	0x2e96
+#define MT6338_ADC_L_CLK	0x2e9a
+#define MT6338_MICBIAS0_CFG	0x2ebd
+#define MT6338_MICBIAS0		0x2ec3
+#define MT6338_MICBIAS_PULL	0x2ecc
+#define MT6338_ADC_CLKMODE	0x2ed9
+#define MT6338_AUD_GLOBAL_BIAS	0x2f2a
+
+#define MT6338_PGA_ENABLE	BIT(0)
+#define MT6338_PGA_DCC		BIT(1)
+#define MT6338_PGA_PRECHARGE	BIT(2)
+#define MT6338_ADC_ENABLE	BIT(4)
+#define MT6338_LEFT_ADC_CLKMODE	BIT(0)
+#define MT6338_MTKAIF_48K	(5 << 3)
+#define MT6338_MTKAIF_4CH	BIT(1)
+#define MT6338_MTKAIF_ENABLE	BIT(0)
+
+struct mt6338_setting {
+	u16 reg;
+	u8 mask;
+	u8 value;
+	u16 delay_us;
+};
+
+static const struct mt6338_setting mt6338_ain0_settings[] = {
+	/* MISO0 and MOSI clock pins, 26 MHz audio clock and ADC gates. */
+	{ MT6338_GPIO_MODE3, 0x7f, 0x11 },
+	{ MT6338_AUD_GLOBAL_BIAS, BIT(4), 0 },
+	{ MT6338_CLKSQ_CON0, 0x0e, 0x0e, 250 },
+	{ MT6338_AUD_CKPDN, BIT(1) | BIT(2), 0 },
+	{ MT6338_AUD_SRAM, 0x06, 0 },
+	{ MT6338_AUDIO_TOP_CON0, BIT(7) | BIT(5) | BIT(4) | BIT(2), 0 },
+	{ MT6338_AFE_TOP_CON0, BIT(0), BIT(0) },
+
+	/* 50 kHz DCC clock and the board's 2.7 V microphone bias. */
+	{ MT6338_DCCLK1_CFG1, 0xff, 0x20 },
+	{ MT6338_DCCLK1_CFG0, 0xef, 0x61 },
+	{ MT6338_DCCLK1_CFG2, BIT(4), BIT(4) },
+	{ MT6338_MICBIAS_PULL, BIT(0), BIT(0) },
+	{ MT6338_MICBIAS0_CFG, 0xff, 0x10 },
+	{ MT6338_MICBIAS0, 0x7d, 0x71, 1000 },
+
+	/* AIN0 to left PGA, 12 dB gain, then left ADC. */
+	{ MT6338_LEFT_PGA, 0xc7, MT6338_PGA_ENABLE | MT6338_PGA_DCC |
+				 MT6338_PGA_PRECHARGE, 1000 },
+	{ MT6338_AUDENC_MODE, 0x07, 0x02 },
+	{ MT6338_ADC_L_CLK, 0x7e, 0x2e },
+	{ MT6338_ADC_CLKMODE, MT6338_LEFT_ADC_CLKMODE, MT6338_LEFT_ADC_CLKMODE },
+	{ MT6338_AUDADC_MODE, 0x07, 0x02 },
+	{ MT6338_LEFT_ADC, 0x7f, 0x46 | MT6338_ADC_ENABLE, 500 },
+	{ MT6338_LEFT_PGA, MT6338_PGA_PRECHARGE, 0 },
+
+	/* Send UL1 CH1 over both slots of MTKAIF v4 at 48 kHz. */
+	{ MT6338_MTKAIF_MUX, 0x0f, 0 },
+	{ MT6338_AFE_UL_DL_CON0, BIT(0), BIT(0) },
+	{ MT6338_UL_SRC_CON2, 0x07, 0x03 },
+	{ MT6338_UL_SRC_CON1, 0x0f, 0x08 },
+	{ MT6338_UL_SRC_CON0, BIT(0) | BIT(1), BIT(0) },
+	{ MT6338_AUD_PAD_TOP, 0xff, 0x39 },
+	{ MT6338_MTKAIF_TX_CFG, BIT(2), BIT(2) },
+	{ MT6338_MTKAIF_TX0, 0xff, MT6338_MTKAIF_48K | MT6338_MTKAIF_4CH |
+				  MT6338_MTKAIF_ENABLE },
+	{ MT6338_MTKAIF_TX1, 0xff, MT6338_MTKAIF_48K | MT6338_MTKAIF_4CH |
+				  MT6338_MTKAIF_ENABLE },
+};
+
+struct mt6338 {
+	struct regmap *regmap;
+	struct clk *clock;
+	unsigned int saved[ARRAY_SIZE(mt6338_ain0_settings)];
+	unsigned int applied;
+};
+
+static int mt6338_capture_power(struct snd_soc_dapm_widget *widget,
+				struct snd_kcontrol *control, int event)
+{
+	struct snd_soc_component *component = snd_soc_dapm_to_component(widget->dapm);
+	struct mt6338 *codec = snd_soc_component_get_drvdata(component);
+	int ret = 0;
+
+	if (event == SND_SOC_DAPM_PRE_PMU) {
+		if (codec->applied)
+			return 0;
+
+		ret = clk_prepare_enable(codec->clock);
+		if (ret)
+			return ret;
+
+		while (codec->applied < ARRAY_SIZE(mt6338_ain0_settings)) {
+			unsigned int index = codec->applied;
+			const struct mt6338_setting *setting = &mt6338_ain0_settings[index];
+
+			ret = regmap_read(codec->regmap, setting->reg, &codec->saved[index]);
+			if (ret)
+				break;
+			++codec->applied;
+			ret = regmap_update_bits(codec->regmap, setting->reg,
+						 setting->mask, setting->value);
+			if (ret)
+				break;
+			if (setting->delay_us)
+				fsleep(setting->delay_us);
+		}
+		if (!ret)
+			return 0;
+	} else if (!codec->applied) {
+		return 0;
+	}
+
+	while (codec->applied) {
+		unsigned int index = --codec->applied;
+		const struct mt6338_setting *setting = &mt6338_ain0_settings[index];
+		int restore;
+
+		restore = regmap_update_bits(codec->regmap, setting->reg,
+					     setting->mask, codec->saved[index]);
+		if (!ret)
+			ret = restore;
+	}
+
+	clk_disable_unprepare(codec->clock);
+	return ret;
+}
+
+static const struct snd_soc_dapm_widget mt6338_widgets[] = {
+	SND_SOC_DAPM_INPUT("AIN0"),
+	SND_SOC_DAPM_AIF_OUT("AIF1TX", "MT6338 Capture", 0, SND_SOC_NOPM, 0, 0),
+	SND_SOC_DAPM_SUPPLY("Microphone Power", SND_SOC_NOPM, 0, 0,
+			    mt6338_capture_power, SND_SOC_DAPM_PRE_PMU | SND_SOC_DAPM_POST_PMD),
+};
+
+static const struct snd_soc_dapm_route mt6338_routes[] = {
+	{ "AIF1TX", NULL, "AIN0" },
+	{ "AIF1TX", NULL, "Microphone Power" },
+};
+
+static const struct snd_soc_component_driver mt6338_component = {
+	.dapm_widgets = mt6338_widgets,
+	.num_dapm_widgets = ARRAY_SIZE(mt6338_widgets),
+	.dapm_routes = mt6338_routes,
+	.num_dapm_routes = ARRAY_SIZE(mt6338_routes),
+};
+
+static struct snd_soc_dai_driver mt6338_dai = {
+	.name = "mt6338-mtkaif",
+	.capture = {
+		.stream_name = "MT6338 Capture",
+		.channels_min = 1,
+		.channels_max = 2,
+		.rates = SNDRV_PCM_RATE_48000,
+		.formats = SNDRV_PCM_FMTBIT_S16_LE | SNDRV_PCM_FMTBIT_S24_LE |
+			   SNDRV_PCM_FMTBIT_S32_LE,
+	},
+};
+
+static const struct regmap_config mt6338_regmap = {
+	.reg_bits = 16,
+	.val_bits = 8,
+	.reg_format_endian = REGMAP_ENDIAN_BIG,
+	.max_register = MT6338_AUD_GLOBAL_BIAS,
+};
+
+static int mt6338_probe(struct i2c_client *client)
+{
+	struct device *dev = &client->dev;
+	struct mt6338 *codec;
+	unsigned int id;
+	int ret;
+
+	codec = devm_kzalloc_obj(dev, *codec);
+	if (!codec)
+		return -ENOMEM;
+
+	codec->regmap = devm_regmap_init_i2c(client, &mt6338_regmap);
+	if (IS_ERR(codec->regmap))
+		return dev_err_probe(dev, PTR_ERR(codec->regmap), "regmap setup failed\n");
+
+	ret = regmap_read(codec->regmap, MT6338_SWCID_H, &id);
+	if (ret)
+		return dev_err_probe(dev, ret, "cannot read chip ID\n");
+	if (id != MT6338_SWCID)
+		return dev_err_probe(dev, -ENODEV, "unexpected chip ID %#x\n", id);
+
+	codec->clock = devm_clk_get(dev, NULL);
+	if (IS_ERR(codec->clock))
+		return dev_err_probe(dev, PTR_ERR(codec->clock), "cannot get audio oscillator\n");
+
+	i2c_set_clientdata(client, codec);
+	return devm_snd_soc_register_component(dev, &mt6338_component, &mt6338_dai, 1);
+}
+
+static const struct of_device_id mt6338_of_match[] = {
+	{ .compatible = "mediatek,mt6338" },
+	{ }
+};
+MODULE_DEVICE_TABLE(of, mt6338_of_match);
+
+static struct i2c_driver mt6338_driver = {
+	.driver = {
+		.name = "mt6338",
+		.of_match_table = mt6338_of_match,
+	},
+	.probe = mt6338_probe,
+};
+module_i2c_driver(mt6338_driver);
+
+MODULE_DESCRIPTION("MediaTek MT6338 analog microphone codec");
+MODULE_LICENSE("GPL");

-- 
2.56.1

