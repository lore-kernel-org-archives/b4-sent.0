From: Fabricio Akio <fabricioakio@gmail.com>
Date: Sun, 06 Dec 2026 17:29:27 -0300
Subject: [PATCH 4/7] ASoC: codecs: madera: Add SLIMbus streams for the
 CS47L35
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261206-madera-slimbus-v1-4-0ac48aaacaff@gmail.com>
References: <20261206-madera-slimbus-v1-0-0ac48aaacaff@gmail.com>
In-Reply-To: <20261206-madera-slimbus-v1-0-0ac48aaacaff@gmail.com>
To: Liam Girdwood <lgirdwood@gmail.com>, Mark Brown <broonie@kernel.org>, 
 Jaroslav Kysela <perex@perex.cz>, Takashi Iwai <tiwai@suse.com>, 
 Charles Keepax <ckeepax@opensource.cirrus.com>, 
 Richard Fitzgerald <rf@opensource.cirrus.com>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, patches@opensource.cirrus.com, 
 David Rhodes <david.rhodes@cirrus.com>, 
 Srinivas Kandagatla <srini@kernel.org>
Cc: linux-sound@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-arm-msm@vger.kernel.org, 
 Fabricio Akio <fabricioakio@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796588965; l=16872;
 i=fabricioakio@gmail.com; s=20260928; h=from:subject:message-id;
 bh=sth7PyxZj1tisuNBehtn52eO6Ywz6YMuvQIPgzwsyhE=;
 b=6gcP91uz9yGxhj+mND7+2JzBi0T+RNdbX4Hsoehn9kgeJ5+5za66r960J1EwHr4E6G5KljSz8
 xEDynrmzkuWBe/8K4ByA3NLq3NN/xH+G/yneVjb5HktrWSrZYHvvnb9
X-Developer-Key: i=fabricioakio@gmail.com; a=ed25519;
 pk=TlMUT8bPI/ZQzp2q24BIQTb2qSx/jdUTBlGEXIRCm54=
X-Endpoint-Received: by B4 Relay for fabricioakio@gmail.com/20260928 with auth_id=1076
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The SLIMbus DAIs of the CS47L35 set a sample rate and nothing else, so
the codec's ports are never connected to the channels the other end of
the link drives. Allocate a SLIMbus stream for each direction of the
DAI in hw_params and enable it at trigger, on the SLIMbus device named
by cirrus,slimbus-device and with the channel numbers set through
set_channel_map.

The stream code is a module of its own, snd-soc-madera-slimbus, since
the shared Madera code can be built in for another codec while SLIMbus
is a module. The three DAI operations it reuses are exported for it.

Signed-off-by: Fabricio Akio <fabricioakio@gmail.com>
---
 sound/soc/codecs/Kconfig          |   6 +
 sound/soc/codecs/Makefile         |   2 +
 sound/soc/codecs/cs47l35.c        |   7 +-
 sound/soc/codecs/madera-slimbus.c | 247 ++++++++++++++++++++++++++++++++++++++
 sound/soc/codecs/madera.c         |  24 ++--
 sound/soc/codecs/madera.h         |  47 ++++++++
 6 files changed, 317 insertions(+), 16 deletions(-)

diff --git a/sound/soc/codecs/Kconfig b/sound/soc/codecs/Kconfig
index bd16947b747a..5e8d44e03529 100644
--- a/sound/soc/codecs/Kconfig
+++ b/sound/soc/codecs/Kconfig
@@ -1129,6 +1129,8 @@ config SND_SOC_CS47L24
 config SND_SOC_CS47L35
 	tristate "Cirrus Logic CS47L35 CODEC"
 	depends on MFD_CS47L35
+	depends on SLIMBUS || !SLIMBUS
+	select SND_SOC_MADERA_SLIMBUS if SLIMBUS
 
 config SND_SOC_CS47L85
 	tristate
@@ -1469,6 +1471,10 @@ config SND_SOC_MADERA
 	default m if SND_SOC_CS47L90=m
 	default m if SND_SOC_CS47L92=m
 
+config SND_SOC_MADERA_SLIMBUS
+	tristate
+	depends on SLIMBUS
+
 config SND_SOC_MAX98088
 	tristate "Maxim MAX98088/9 Low-Power, Stereo Audio Codec"
 	depends on I2C
diff --git a/sound/soc/codecs/Makefile b/sound/soc/codecs/Makefile
index 6d865448428f..395b7e4b9c34 100644
--- a/sound/soc/codecs/Makefile
+++ b/sound/soc/codecs/Makefile
@@ -169,6 +169,7 @@ snd-soc-lpass-wsa-macro-y := lpass-wsa-macro.o
 snd-soc-lpass-va-macro-y := lpass-va-macro.o
 snd-soc-ma5311-y := ma5311.o
 snd-soc-madera-y := madera.o
+snd-soc-madera-slimbus-y := madera-slimbus.o
 snd-soc-max9759-y := max9759.o
 snd-soc-max9768-y := max9768.o
 snd-soc-max98088-y := max98088.o
@@ -618,6 +619,7 @@ obj-$(CONFIG_SND_SOC_LM49453)   += snd-soc-lm49453.o
 obj-$(CONFIG_SND_SOC_LOCHNAGAR_SC)	+= snd-soc-lochnagar-sc.o
 obj-$(CONFIG_SND_SOC_MA5311)	+= snd-soc-ma5311.o
 obj-$(CONFIG_SND_SOC_MADERA)	+= snd-soc-madera.o
+obj-$(CONFIG_SND_SOC_MADERA_SLIMBUS)	+= snd-soc-madera-slimbus.o
 obj-$(CONFIG_SND_SOC_MAX9759)	+= snd-soc-max9759.o
 obj-$(CONFIG_SND_SOC_MAX9768)	+= snd-soc-max9768.o
 obj-$(CONFIG_SND_SOC_MAX98088)	+= snd-soc-max98088.o
diff --git a/sound/soc/codecs/cs47l35.c b/sound/soc/codecs/cs47l35.c
index 46d8a6a7922b..1bf72d63d6b6 100644
--- a/sound/soc/codecs/cs47l35.c
+++ b/sound/soc/codecs/cs47l35.c
@@ -1437,7 +1437,7 @@ static struct snd_soc_dai_driver cs47l35_dai[] = {
 			.rates = MADERA_RATES,
 			.formats = MADERA_FORMATS,
 		 },
-		.ops = &madera_simple_dai_ops,
+		.ops = &madera_slim_dai_ops,
 	},
 	{
 		.name = "cs47l35-slim2",
@@ -1456,7 +1456,7 @@ static struct snd_soc_dai_driver cs47l35_dai[] = {
 			.rates = MADERA_RATES,
 			.formats = MADERA_FORMATS,
 		 },
-		.ops = &madera_simple_dai_ops,
+		.ops = &madera_slim_dai_ops,
 	},
 	{
 		.name = "cs47l35-cpu-voicectrl",
@@ -1713,6 +1713,9 @@ static int cs47l35_probe(struct platform_device *pdev)
 	for (i = 0; i < ARRAY_SIZE(cs47l35_dai); i++)
 		madera_init_dai(&cs47l35->core, i);
 
+	madera_init_slim_dai(&cs47l35->core, 3, 0, 8);
+	madera_init_slim_dai(&cs47l35->core, 4, 4, 12);
+
 	/* Latch volume update bits */
 	for (i = 0; i < ARRAY_SIZE(cs47l35_digital_vu); i++)
 		regmap_update_bits(madera->regmap, cs47l35_digital_vu[i],
diff --git a/sound/soc/codecs/madera-slimbus.c b/sound/soc/codecs/madera-slimbus.c
new file mode 100644
index 000000000000..ad89bf720b12
--- /dev/null
+++ b/sound/soc/codecs/madera-slimbus.c
@@ -0,0 +1,247 @@
+// SPDX-License-Identifier: GPL-2.0-only
+//
+// Cirrus Logic Madera class codecs SLIMbus streams
+//
+// Copyright (C) 2026 Fabricio Akio <fabricioakio@gmail.com>
+//
+
+#include <linux/bits.h>
+#include <linux/module.h>
+#include <linux/of.h>
+#include <linux/slimbus.h>
+#include <sound/pcm.h>
+#include <sound/pcm_params.h>
+#include <sound/soc.h>
+
+#include <linux/mfd/madera/core.h>
+
+#include "madera.h"
+
+/* The caller drops the reference with put_device() */
+static struct slim_device *madera_slim_get_device(struct madera_priv *priv)
+{
+	struct device_node *np;
+	struct device *dev;
+
+	np = of_parse_phandle(priv->madera->dev->of_node,
+			      "cirrus,slimbus-device", 0);
+	if (!np)
+		return ERR_PTR(-ENODEV);
+
+	dev = bus_find_device_by_of_node(&slimbus_bus, np);
+	of_node_put(np);
+	if (!dev)
+		return ERR_PTR(-ENODEV);
+
+	return to_slim_device(dev);
+}
+
+static struct madera_slim_stream *
+madera_slim_get_stream(struct snd_pcm_substream *substream,
+		       struct snd_soc_dai *dai)
+{
+	struct madera_priv *priv = snd_soc_component_get_drvdata(dai->component);
+
+	return &priv->dai[dai->id - 1].slim[substream->stream];
+}
+
+static int madera_slim_hw_free(struct snd_pcm_substream *substream,
+			       struct snd_soc_dai *dai)
+{
+	struct madera_slim_stream *stream = madera_slim_get_stream(substream, dai);
+
+	if (stream->runtime) {
+		slim_stream_free(stream->runtime);
+		stream->runtime = NULL;
+	}
+
+	if (stream->dev) {
+		put_device(&stream->dev->dev);
+		stream->dev = NULL;
+	}
+
+	return 0;
+}
+
+static int madera_slim_hw_params(struct snd_pcm_substream *substream,
+				 struct snd_pcm_hw_params *params,
+				 struct snd_soc_dai *dai)
+{
+	struct madera_priv *priv = snd_soc_component_get_drvdata(dai->component);
+	struct madera_slim_stream *stream = madera_slim_get_stream(substream, dai);
+	unsigned int channels = params_channels(params);
+	struct slim_stream_runtime *runtime;
+	struct slim_device *sdev;
+	int ret;
+
+	ret = madera_hw_params_rate(substream, params, dai);
+	if (ret)
+		return ret;
+
+	if (channels > stream->num_chs) {
+		madera_aif_err(dai, "No SLIMbus channels for %u channels\n",
+			       channels);
+		return -EINVAL;
+	}
+
+	madera_slim_hw_free(substream, dai);
+
+	sdev = madera_slim_get_device(priv);
+	if (IS_ERR(sdev)) {
+		madera_aif_err(dai, "No SLIMbus device: %ld\n", PTR_ERR(sdev));
+		return PTR_ERR(sdev);
+	}
+
+	ret = slim_get_logical_addr(sdev);
+	if (ret) {
+		madera_aif_err(dai, "No SLIMbus logical address: %d\n", ret);
+		goto err_put;
+	}
+
+	runtime = slim_stream_allocate(sdev, dai->name);
+	if (IS_ERR(runtime)) {
+		ret = PTR_ERR(runtime);
+		goto err_put;
+	}
+
+	stream->cfg.rate = params_rate(params);
+	stream->cfg.bps = params_width(params);
+	stream->cfg.ch_count = channels;
+	stream->cfg.chs = stream->chs;
+	stream->cfg.port_mask = GENMASK(stream->port + channels - 1,
+					stream->port);
+	stream->cfg.direction = substream->stream;
+	stream->dev = sdev;
+	stream->runtime = runtime;
+
+	return 0;
+
+err_put:
+	put_device(&sdev->dev);
+
+	return ret;
+}
+
+static int madera_slim_trigger(struct snd_pcm_substream *substream, int cmd,
+			       struct snd_soc_dai *dai)
+{
+	struct madera_slim_stream *stream = madera_slim_get_stream(substream, dai);
+	int ret, err;
+
+	if (!stream->runtime)
+		return -EINVAL;
+
+	switch (cmd) {
+	case SNDRV_PCM_TRIGGER_START:
+	case SNDRV_PCM_TRIGGER_RESUME:
+	case SNDRV_PCM_TRIGGER_PAUSE_RELEASE:
+		ret = slim_stream_prepare(stream->runtime, &stream->cfg);
+		if (ret)
+			return ret;
+
+		ret = slim_stream_enable(stream->runtime);
+		if (ret) {
+			slim_stream_unprepare(stream->runtime);
+			return ret;
+		}
+
+		stream->enabled = true;
+
+		return 0;
+	case SNDRV_PCM_TRIGGER_STOP:
+	case SNDRV_PCM_TRIGGER_SUSPEND:
+	case SNDRV_PCM_TRIGGER_PAUSE_PUSH:
+		/* A stop follows a pause or a suspend, which already did this */
+		if (!stream->enabled)
+			return 0;
+
+		stream->enabled = false;
+		ret = slim_stream_disable(stream->runtime);
+		err = slim_stream_unprepare(stream->runtime);
+		if (ret || err)
+			madera_aif_err(dai, "Failed to stop SLIMbus stream: %d\n",
+				       ret ? ret : err);
+
+		/* An error here would leave a DPCM back end marked as started */
+		return 0;
+	default:
+		return 0;
+	}
+}
+
+static int madera_slim_set_channel_map(struct snd_soc_dai *dai,
+				       unsigned int tx_num,
+				       const unsigned int *tx_slot,
+				       unsigned int rx_num,
+				       const unsigned int *rx_slot)
+{
+	struct madera_priv *priv = snd_soc_component_get_drvdata(dai->component);
+	struct madera_slim_stream *slim = priv->dai[dai->id - 1].slim;
+	struct madera_slim_stream *tx = &slim[SNDRV_PCM_STREAM_CAPTURE];
+	struct madera_slim_stream *rx = &slim[SNDRV_PCM_STREAM_PLAYBACK];
+
+	if (tx_num > dai->driver->capture.channels_max ||
+	    tx_num > ARRAY_SIZE(tx->chs) || (tx_num && !tx_slot) ||
+	    rx_num > dai->driver->playback.channels_max ||
+	    rx_num > ARRAY_SIZE(rx->chs) || (rx_num && !rx_slot))
+		return -EINVAL;
+
+	tx->num_chs = tx_num;
+	if (tx_num)
+		memcpy(tx->chs, tx_slot, tx_num * sizeof(*tx_slot));
+
+	rx->num_chs = rx_num;
+	if (rx_num)
+		memcpy(rx->chs, rx_slot, rx_num * sizeof(*rx_slot));
+
+	return 0;
+}
+
+static int madera_slim_get_channel_map(const struct snd_soc_dai *dai,
+				       unsigned int *tx_num,
+				       unsigned int *tx_slot,
+				       unsigned int *rx_num,
+				       unsigned int *rx_slot)
+{
+	struct madera_priv *priv = snd_soc_component_get_drvdata(dai->component);
+	const struct madera_slim_stream *slim = priv->dai[dai->id - 1].slim;
+	const struct madera_slim_stream *tx = &slim[SNDRV_PCM_STREAM_CAPTURE];
+	const struct madera_slim_stream *rx = &slim[SNDRV_PCM_STREAM_PLAYBACK];
+
+	if (tx_num && tx_slot) {
+		*tx_num = tx->num_chs;
+		memcpy(tx_slot, tx->chs, tx->num_chs * sizeof(*tx_slot));
+	}
+
+	if (rx_num && rx_slot) {
+		*rx_num = rx->num_chs;
+		memcpy(rx_slot, rx->chs, rx->num_chs * sizeof(*rx_slot));
+	}
+
+	return 0;
+}
+
+const struct snd_soc_dai_ops madera_slim_dai_ops = {
+	.startup = &madera_startup,
+	.hw_params = &madera_slim_hw_params,
+	.hw_free = &madera_slim_hw_free,
+	.trigger = &madera_slim_trigger,
+	.set_sysclk = &madera_dai_set_sysclk,
+	.set_channel_map = &madera_slim_set_channel_map,
+	.get_channel_map = &madera_slim_get_channel_map,
+};
+EXPORT_SYMBOL_GPL(madera_slim_dai_ops);
+
+void madera_init_slim_dai(struct madera_priv *priv, int id,
+			  unsigned int rx_port, unsigned int tx_port)
+{
+	struct madera_slim_stream *slim = priv->dai[id].slim;
+
+	slim[SNDRV_PCM_STREAM_PLAYBACK].port = rx_port;
+	slim[SNDRV_PCM_STREAM_CAPTURE].port = tx_port;
+}
+EXPORT_SYMBOL_GPL(madera_init_slim_dai);
+
+MODULE_DESCRIPTION("ASoC Cirrus Logic Madera codec SLIMbus streams");
+MODULE_AUTHOR("Fabricio Akio <fabricioakio@gmail.com>");
+MODULE_LICENSE("GPL");
diff --git a/sound/soc/codecs/madera.c b/sound/soc/codecs/madera.c
index 2f6256f8e87b..caa1a11a7fc5 100644
--- a/sound/soc/codecs/madera.c
+++ b/sound/soc/codecs/madera.c
@@ -148,13 +148,6 @@
 #define madera_fll_dbg(_fll, fmt, ...) \
 	dev_dbg(_fll->madera->dev, "FLL%d: " fmt, _fll->id, ##__VA_ARGS__)
 
-#define madera_aif_err(_dai, fmt, ...) \
-	dev_err(_dai->dev, "AIF%d: " fmt, _dai->id, ##__VA_ARGS__)
-#define madera_aif_warn(_dai, fmt, ...) \
-	dev_warn(_dai->dev, "AIF%d: " fmt, _dai->id, ##__VA_ARGS__)
-#define madera_aif_dbg(_dai, fmt, ...) \
-	dev_dbg(_dai->dev, "AIF%d: " fmt, _dai->id, ##__VA_ARGS__)
-
 static const int madera_dsp_bus_error_irqs[MADERA_MAX_ADSP] = {
 	MADERA_IRQ_DSP1_BUS_ERR,
 	MADERA_IRQ_DSP2_BUS_ERR,
@@ -2915,8 +2908,8 @@ static const struct snd_pcm_hw_constraint_list madera_constraint = {
 	.list	= madera_sr_vals,
 };
 
-static int madera_startup(struct snd_pcm_substream *substream,
-			  struct snd_soc_dai *dai)
+int madera_startup(struct snd_pcm_substream *substream,
+		   struct snd_soc_dai *dai)
 {
 	struct snd_soc_component *component = dai->component;
 	struct madera_priv *priv = snd_soc_component_get_drvdata(component);
@@ -2966,10 +2959,11 @@ static int madera_startup(struct snd_pcm_substream *substream,
 					  SNDRV_PCM_HW_PARAM_RATE,
 					  &dai_priv->constraint);
 }
+EXPORT_SYMBOL_GPL(madera_startup);
 
-static int madera_hw_params_rate(struct snd_pcm_substream *substream,
-				 struct snd_pcm_hw_params *params,
-				 struct snd_soc_dai *dai)
+int madera_hw_params_rate(struct snd_pcm_substream *substream,
+			  struct snd_pcm_hw_params *params,
+			  struct snd_soc_dai *dai)
 {
 	struct snd_soc_component *component = dai->component;
 	struct madera_priv *priv = snd_soc_component_get_drvdata(component);
@@ -3047,6 +3041,7 @@ static int madera_hw_params_rate(struct snd_pcm_substream *substream,
 
 	return ret;
 }
+EXPORT_SYMBOL_GPL(madera_hw_params_rate);
 
 static int madera_aif_cfg_changed(struct snd_soc_component *component,
 				  int base, int bclk, int lrclk, int frame)
@@ -3211,8 +3206,8 @@ static int madera_is_syncclk(int clk_id)
 	}
 }
 
-static int madera_dai_set_sysclk(struct snd_soc_dai *dai,
-				 int clk_id, unsigned int freq, int dir)
+int madera_dai_set_sysclk(struct snd_soc_dai *dai,
+			  int clk_id, unsigned int freq, int dir)
 {
 	struct snd_soc_component *component = dai->component;
 	struct snd_soc_dapm_context *dapm = snd_soc_component_to_dapm(component);
@@ -3258,6 +3253,7 @@ static int madera_dai_set_sysclk(struct snd_soc_dai *dai,
 
 	return snd_soc_dapm_sync(dapm);
 }
+EXPORT_SYMBOL_GPL(madera_dai_set_sysclk);
 
 static int madera_set_tristate(struct snd_soc_dai *dai, int tristate)
 {
diff --git a/sound/soc/codecs/madera.h b/sound/soc/codecs/madera.h
index 09ad6e9bce4b..ad4f60c3858c 100644
--- a/sound/soc/codecs/madera.h
+++ b/sound/soc/codecs/madera.h
@@ -10,6 +10,7 @@
 #define ASOC_MADERA_H
 
 #include <linux/completion.h>
+#include <linux/slimbus.h>
 #include <sound/soc.h>
 #include <sound/madera-pdata.h>
 
@@ -107,14 +108,37 @@
 struct madera;
 struct wm_adsp;
 
+#define madera_aif_err(_dai, fmt, ...) \
+	dev_err(_dai->dev, "AIF%d: " fmt, _dai->id, ##__VA_ARGS__)
+#define madera_aif_warn(_dai, fmt, ...) \
+	dev_warn(_dai->dev, "AIF%d: " fmt, _dai->id, ##__VA_ARGS__)
+#define madera_aif_dbg(_dai, fmt, ...) \
+	dev_dbg(_dai->dev, "AIF%d: " fmt, _dai->id, ##__VA_ARGS__)
+
 struct madera_voice_trigger_info {
 	/** Which core triggered, 1-based (1 = DSP1, ...) */
 	int core_num;
 };
 
+#define MADERA_MAX_SLIM_CHANNELS		4
+
+/* One direction of a SLIMbus DAI: its first port and its channel numbers */
+struct madera_slim_stream {
+	unsigned int port;
+	unsigned int num_chs;
+	unsigned int chs[MADERA_MAX_SLIM_CHANNELS];
+	struct slim_device *dev;
+	struct slim_stream_runtime *runtime;
+	struct slim_stream_config cfg;
+	bool enabled;
+};
+
 struct madera_dai_priv {
 	int clk;
 	struct snd_pcm_hw_constraint_list constraint;
+
+	/* SLIMbus stream of each direction, by SNDRV_PCM_STREAM_* */
+	struct madera_slim_stream slim[2];
 };
 
 struct madera_priv {
@@ -324,6 +348,11 @@ extern const unsigned int madera_mixer_values[MADERA_NUM_MIXER_INPUTS];
 
 extern const struct snd_soc_dai_ops madera_dai_ops;
 extern const struct snd_soc_dai_ops madera_simple_dai_ops;
+#if IS_ENABLED(CONFIG_SND_SOC_MADERA_SLIMBUS)
+extern const struct snd_soc_dai_ops madera_slim_dai_ops;
+#else
+#define madera_slim_dai_ops madera_simple_dai_ops
+#endif
 
 extern const struct snd_kcontrol_new madera_inmux[];
 extern const struct snd_kcontrol_new madera_inmode[];
@@ -430,7 +459,25 @@ int madera_init_bus_error_irq(struct madera_priv *priv, int dsp_num,
 			      irq_handler_t handler);
 void madera_free_bus_error_irq(struct madera_priv *priv, int dsp_num);
 
+int madera_startup(struct snd_pcm_substream *substream,
+		   struct snd_soc_dai *dai);
+int madera_hw_params_rate(struct snd_pcm_substream *substream,
+			  struct snd_pcm_hw_params *params,
+			  struct snd_soc_dai *dai);
+int madera_dai_set_sysclk(struct snd_soc_dai *dai,
+			  int clk_id, unsigned int freq, int dir);
+
 int madera_init_dai(struct madera_priv *priv, int id);
+#if IS_ENABLED(CONFIG_SND_SOC_MADERA_SLIMBUS)
+void madera_init_slim_dai(struct madera_priv *priv, int id,
+			  unsigned int rx_port, unsigned int tx_port);
+#else
+static inline void madera_init_slim_dai(struct madera_priv *priv, int id,
+					unsigned int rx_port,
+					unsigned int tx_port)
+{
+}
+#endif
 
 int madera_set_output_mode(struct snd_soc_component *component, int output,
 			   bool differential);

-- 
2.56.1

