From: Fabricio Akio <fabricioakio@gmail.com>
Date: Thu, 10 Dec 2026 13:32:11 -0300
Subject: [PATCH v2 4/7] ASoC: codecs: madera: Add SLIMbus streams for the
 CS47L35
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261210-madera-slimbus-v2-4-dab7c9fbcab1@gmail.com>
References: <20261210-madera-slimbus-v2-0-dab7c9fbcab1@gmail.com>
In-Reply-To: <20261210-madera-slimbus-v2-0-dab7c9fbcab1@gmail.com>
To: Liam Girdwood <lgirdwood@gmail.com>, Mark Brown <broonie@kernel.org>, 
 Jaroslav Kysela <perex@perex.cz>, Takashi Iwai <tiwai@suse.com>, 
 Charles Keepax <ckeepax@opensource.cirrus.com>, 
 Richard Fitzgerald <rf@opensource.cirrus.com>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, patches@opensource.cirrus.com, 
 Lee Jones <lee@kernel.org>, David Rhodes <david.rhodes@cirrus.com>, 
 Srinivas Kandagatla <srini@kernel.org>
Cc: linux-sound@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, mfd@lists.linux.dev, 
 linux-arm-msm@vger.kernel.org, Fabricio Akio <fabricioakio@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796920329; l=26038;
 i=fabricioakio@gmail.com; s=20260928; h=from:subject:message-id;
 bh=YmB3oIWE6ilPpVcafBMHWcpAq3bniQrxG6f3SBiN9IE=;
 b=icIIj/cvNM+BZ0c0/XFcg6OYD4T0WBOxjUQjzyNJP805XINM6HU6JJitPURNsee9ItwveDmKH
 vAHuCLd2fSUB4vMcuyh3ULw2jffDkvSButi9CDE7BF+Ik91MCTOTGfa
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

That device goes away with its controller, whatever the codec is doing.
Bind a SLIMbus driver to it whose removal stops and frees the streams
allocated on it, and allocate a stream only while the driver is bound.

The machine driver's setting of FLL1's references passes through this
code, which gives a running FLL1 the SLIMbus clock as its reference
while a stream is enabled on the bus, and the reference the machine
driver set the rest of the time. cs42l42 likewise runs from SCLK between
unmute and mute, and cs42l43 starts its PLL itself from the source the
machine driver named. The clock's rate, 1.536 MHz, and the framer's
gear, 6, are the vendor kernel's.

The stream code is a module of its own, snd-soc-madera-slimbus, since
the shared Madera code can be built in for another codec while SLIMbus
is a module. The three DAI operations it reuses are exported for it.

Signed-off-by: Fabricio Akio <fabricioakio@gmail.com>
---
v2:
- A SLIMbus driver for the codec's SLIMbus device. Its removal stops and
  frees the streams on the device, and a stream is allocated only while
  it is bound: v1 used the stream after the controller was gone.
- hw_free stops a stream that is still enabled.
- The machine driver's setting of FLL1's reference passes through this
  code, which gives a running FLL1 the SLIMbus clock while a stream is
  enabled, and the framer gear is written here; both were in patch 7,
  tied to the DSP port's DAPM widget, which could power up before the
  port ran.
---
 sound/soc/codecs/Kconfig          |   6 +
 sound/soc/codecs/Makefile         |   2 +
 sound/soc/codecs/cs47l35.c        |  15 +-
 sound/soc/codecs/madera-slimbus.c | 429 ++++++++++++++++++++++++++++++++++++++
 sound/soc/codecs/madera.c         |  24 +--
 sound/soc/codecs/madera.h         | 103 +++++++++
 6 files changed, 559 insertions(+), 20 deletions(-)

diff --git a/sound/soc/codecs/Kconfig b/sound/soc/codecs/Kconfig
index 977243955442..987d0166a1ab 100644
--- a/sound/soc/codecs/Kconfig
+++ b/sound/soc/codecs/Kconfig
@@ -1143,6 +1143,8 @@ config SND_SOC_CS47L24
 config SND_SOC_CS47L35
 	tristate "Cirrus Logic CS47L35 CODEC"
 	depends on MFD_CS47L35
+	depends on SLIMBUS || !SLIMBUS
+	select SND_SOC_MADERA_SLIMBUS if SLIMBUS
 
 config SND_SOC_CS47L85
 	tristate
@@ -1483,6 +1485,10 @@ config SND_SOC_MADERA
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
index a8a7fd6598c6..47ae78b9b1de 100644
--- a/sound/soc/codecs/Makefile
+++ b/sound/soc/codecs/Makefile
@@ -170,6 +170,7 @@ snd-soc-lpass-wsa-macro-y := lpass-wsa-macro.o
 snd-soc-lpass-va-macro-y := lpass-va-macro.o
 snd-soc-ma5311-y := ma5311.o
 snd-soc-madera-y := madera.o
+snd-soc-madera-slimbus-y := madera-slimbus.o
 snd-soc-max9759-y := max9759.o
 snd-soc-max9768-y := max9768.o
 snd-soc-max98088-y := max98088.o
@@ -620,6 +621,7 @@ obj-$(CONFIG_SND_SOC_LM49453)   += snd-soc-lm49453.o
 obj-$(CONFIG_SND_SOC_LOCHNAGAR_SC)	+= snd-soc-lochnagar-sc.o
 obj-$(CONFIG_SND_SOC_MA5311)	+= snd-soc-ma5311.o
 obj-$(CONFIG_SND_SOC_MADERA)	+= snd-soc-madera.o
+obj-$(CONFIG_SND_SOC_MADERA_SLIMBUS)	+= snd-soc-madera-slimbus.o
 obj-$(CONFIG_SND_SOC_MAX9759)	+= snd-soc-max9759.o
 obj-$(CONFIG_SND_SOC_MAX9768)	+= snd-soc-max9768.o
 obj-$(CONFIG_SND_SOC_MAX98088)	+= snd-soc-max98088.o
diff --git a/sound/soc/codecs/cs47l35.c b/sound/soc/codecs/cs47l35.c
index 46d8a6a7922b..cebed0bc4252 100644
--- a/sound/soc/codecs/cs47l35.c
+++ b/sound/soc/codecs/cs47l35.c
@@ -1339,11 +1339,11 @@ static int cs47l35_set_fll(struct snd_soc_component *component, int fll_id,
 
 	switch (fll_id) {
 	case MADERA_FLL1_REFCLK:
-		return madera_set_fll_refclk(&cs47l35->fll, source, fref,
-					     fout);
+		return madera_slim_set_fll_refclk(&cs47l35->core, &cs47l35->fll,
+						  source, fref, fout);
 	case MADERA_FLL1_SYNCCLK:
-		return madera_set_fll_syncclk(&cs47l35->fll, source, fref,
-					      fout);
+		return madera_slim_set_fll_syncclk(&cs47l35->fll, source, fref,
+						   fout);
 	default:
 		return -EINVAL;
 	}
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
index 000000000000..4743544dd451
--- /dev/null
+++ b/sound/soc/codecs/madera-slimbus.c
@@ -0,0 +1,429 @@
+// SPDX-License-Identifier: GPL-2.0-only
+//
+// Cirrus Logic Madera class codecs SLIMbus streams
+//
+// Copyright (C) 2026 Fabricio Akio <fabricioakio@gmail.com>
+//
+
+#include <linux/bits.h>
+#include <linux/cleanup.h>
+#include <linux/device.h>
+#include <linux/list.h>
+#include <linux/module.h>
+#include <linux/mutex.h>
+#include <linux/of.h>
+#include <linux/regmap.h>
+#include <linux/slimbus.h>
+#include <sound/pcm.h>
+#include <sound/pcm_params.h>
+#include <sound/soc.h>
+
+#include <linux/mfd/madera/core.h>
+#include <linux/mfd/madera/registers.h>
+
+#include "madera.h"
+
+/* The SLIMbus clock as the FLL's reference, and the gear it is in */
+#define MADERA_SLIM_CLK_RATE	1536000
+#define MADERA_SLIM_CLK_GEAR	6
+
+static struct slim_driver madera_slim_driver;
+
+/*
+ * The streams allocated on a SLIMbus device, and the lock for them. The
+ * SLIMbus device goes away with its controller, whatever the codec is doing,
+ * and madera_slim_remove() then releases the streams on it.
+ */
+static DEFINE_MUTEX(madera_slim_lock);
+static LIST_HEAD(madera_slim_streams);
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
+/*
+ * The SLIMbus clock runs while a stream is enabled on the bus. The FLL has it
+ * as its reference for as long as it runs with a stream enabled, and the
+ * machine driver's reference otherwise.
+ */
+static int madera_slim_apply_fll(struct madera_priv *priv)
+{
+	struct madera_slim_clk *clk = &priv->slim_clk;
+	int ret;
+
+	lockdep_assert_held(&madera_slim_lock);
+
+	if (!clk->users || !clk->fout)
+		return madera_set_fll_refclk(clk->fll, clk->ref_src,
+					     clk->ref_freq, clk->fout);
+
+	ret = regmap_write(priv->madera->regmap, MADERA_SLIMBUS_FRAMER_REF_GEAR,
+			   MADERA_SLIM_CLK_GEAR);
+	if (ret)
+		return ret;
+
+	return madera_set_fll_refclk(clk->fll, MADERA_FLL_SRC_SLIMCLK,
+				     MADERA_SLIM_CLK_RATE, clk->fout);
+}
+
+int madera_slim_set_fll_refclk(struct madera_priv *priv, struct madera_fll *fll,
+			       int source, unsigned int fref, unsigned int fout)
+{
+	struct madera_slim_clk *clk = &priv->slim_clk;
+	struct madera_slim_clk old;
+	int ret;
+
+	guard(mutex)(&madera_slim_lock);
+
+	old = *clk;
+	clk->fll = fll;
+	clk->ref_src = source;
+	clk->ref_freq = fref;
+	clk->fout = fout;
+
+	ret = madera_slim_apply_fll(priv);
+	if (ret)
+		*clk = old;
+
+	return ret;
+}
+EXPORT_SYMBOL_GPL(madera_slim_set_fll_refclk);
+
+int madera_slim_set_fll_syncclk(struct madera_fll *fll, int source,
+				unsigned int fref, unsigned int fout)
+{
+	guard(mutex)(&madera_slim_lock);
+
+	return madera_set_fll_syncclk(fll, source, fref, fout);
+}
+EXPORT_SYMBOL_GPL(madera_slim_set_fll_syncclk);
+
+static void madera_slim_clock_get(struct madera_priv *priv, struct device *dev)
+{
+	struct madera_slim_clk *clk = &priv->slim_clk;
+	int ret;
+
+	lockdep_assert_held(&madera_slim_lock);
+
+	if (clk->users++ || !clk->fll)
+		return;
+
+	ret = madera_slim_apply_fll(priv);
+	if (ret)
+		dev_err(dev, "Failed to move the FLL to the SLIMbus clock: %d\n",
+			ret);
+}
+
+static void madera_slim_clock_put(struct madera_priv *priv, struct device *dev)
+{
+	struct madera_slim_clk *clk = &priv->slim_clk;
+	int ret;
+
+	lockdep_assert_held(&madera_slim_lock);
+
+	if (--clk->users || !clk->fll)
+		return;
+
+	ret = madera_slim_apply_fll(priv);
+	if (ret)
+		dev_err(dev, "Failed to move the FLL off the SLIMbus clock: %d\n",
+			ret);
+}
+
+static void madera_slim_stop(struct madera_slim_stream *stream,
+			     struct device *dev)
+{
+	int ret, err;
+
+	lockdep_assert_held(&madera_slim_lock);
+
+	if (!stream->enabled)
+		return;
+
+	stream->enabled = false;
+	madera_slim_clock_put(stream->priv, dev);
+	ret = slim_stream_disable(stream->runtime);
+	err = slim_stream_unprepare(stream->runtime);
+	if (ret || err)
+		dev_err(dev, "Failed to stop SLIMbus stream: %d\n",
+			ret ? ret : err);
+}
+
+static void madera_slim_release(struct madera_slim_stream *stream,
+				struct device *dev)
+{
+	lockdep_assert_held(&madera_slim_lock);
+
+	if (!stream->runtime)
+		return;
+
+	/* In case no stop came before the free */
+	madera_slim_stop(stream, dev);
+
+	list_del(&stream->node);
+	slim_stream_free(stream->runtime);
+	stream->runtime = NULL;
+	put_device(&stream->dev->dev);
+	stream->dev = NULL;
+}
+
+static int madera_slim_hw_free(struct snd_pcm_substream *substream,
+			       struct snd_soc_dai *dai)
+{
+	struct madera_slim_stream *stream = madera_slim_get_stream(substream, dai);
+
+	guard(mutex)(&madera_slim_lock);
+	madera_slim_release(stream, dai->dev);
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
+	struct device *ref __free(put_device) = &sdev->dev;
+
+	/*
+	 * Held to the end: madera_slim_remove() runs under it, so the stream
+	 * is on the list before the device's driver can be unbound.
+	 */
+	guard(device)(&sdev->dev);
+
+	if (sdev->dev.driver != &madera_slim_driver.driver) {
+		madera_aif_err(dai, "SLIMbus device not bound\n");
+		return -ENODEV;
+	}
+
+	ret = slim_get_logical_addr(sdev);
+	if (ret) {
+		madera_aif_err(dai, "No SLIMbus logical address: %d\n", ret);
+		return ret;
+	}
+
+	runtime = slim_stream_allocate(sdev, dai->name);
+	if (IS_ERR(runtime))
+		return PTR_ERR(runtime);
+
+	stream->cfg.rate = params_rate(params);
+	stream->cfg.bps = params_width(params);
+	stream->cfg.ch_count = channels;
+	stream->cfg.chs = stream->chs;
+	stream->cfg.port_mask = GENMASK(stream->port + channels - 1,
+					stream->port);
+	stream->cfg.direction = substream->stream;
+
+	guard(mutex)(&madera_slim_lock);
+
+	/* The stream keeps the reference */
+	stream->dev = to_slim_device(no_free_ptr(ref));
+	stream->runtime = runtime;
+	list_add(&stream->node, &madera_slim_streams);
+
+	return 0;
+}
+
+static int madera_slim_trigger(struct snd_pcm_substream *substream, int cmd,
+			       struct snd_soc_dai *dai)
+{
+	struct madera_slim_stream *stream = madera_slim_get_stream(substream, dai);
+	int ret;
+
+	guard(mutex)(&madera_slim_lock);
+
+	switch (cmd) {
+	case SNDRV_PCM_TRIGGER_START:
+	case SNDRV_PCM_TRIGGER_RESUME:
+	case SNDRV_PCM_TRIGGER_PAUSE_RELEASE:
+		/* The SLIMbus device went away under the stream */
+		if (!stream->runtime)
+			return -ENODEV;
+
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
+		madera_slim_clock_get(stream->priv, dai->dev);
+
+		return 0;
+	case SNDRV_PCM_TRIGGER_STOP:
+	case SNDRV_PCM_TRIGGER_SUSPEND:
+	case SNDRV_PCM_TRIGGER_PAUSE_PUSH:
+		/*
+		 * A stop follows a pause or a suspend, which already did this.
+		 * An error here would leave a DPCM back end marked as started.
+		 */
+		madera_slim_stop(stream, dai->dev);
+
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
+	slim[SNDRV_PCM_STREAM_PLAYBACK].priv = priv;
+	slim[SNDRV_PCM_STREAM_PLAYBACK].port = rx_port;
+	slim[SNDRV_PCM_STREAM_CAPTURE].priv = priv;
+	slim[SNDRV_PCM_STREAM_CAPTURE].port = tx_port;
+}
+EXPORT_SYMBOL_GPL(madera_init_slim_dai);
+
+static int madera_slim_probe(struct slim_device *sdev)
+{
+	return 0;
+}
+
+static void madera_slim_remove(struct slim_device *sdev)
+{
+	struct madera_slim_stream *stream, *tmp;
+
+	guard(mutex)(&madera_slim_lock);
+
+	list_for_each_entry_safe(stream, tmp, &madera_slim_streams, node)
+		if (stream->dev == sdev)
+			madera_slim_release(stream, &sdev->dev);
+}
+
+static const struct slim_device_id madera_slim_id[] = {
+	{ 0x01fa, 0x6360, 0, 0 }, /* CS47L35 */
+	{ }
+};
+MODULE_DEVICE_TABLE(slim, madera_slim_id);
+
+static struct slim_driver madera_slim_driver = {
+	.driver = {
+		.name = "madera-slimbus",
+	},
+	.probe = madera_slim_probe,
+	.remove = madera_slim_remove,
+	.id_table = madera_slim_id,
+};
+module_slim_driver(madera_slim_driver);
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
index 09ad6e9bce4b..efa1d0c85b23 100644
--- a/sound/soc/codecs/madera.h
+++ b/sound/soc/codecs/madera.h
@@ -10,6 +10,7 @@
 #define ASOC_MADERA_H
 
 #include <linux/completion.h>
+#include <linux/slimbus.h>
 #include <sound/soc.h>
 #include <sound/madera-pdata.h>
 
@@ -107,14 +108,72 @@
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
+/**
+ * struct madera_slim_stream - One direction of a SLIMbus DAI
+ * @priv: The codec the DAI belongs to
+ * @port: First of the codec's SLIMbus ports the direction uses
+ * @num_chs: Number of entries in @chs
+ * @chs: SLIMbus channel numbers, from the DAI's channel map
+ * @dev: The codec's SLIMbus device, a reference held while @runtime is set
+ * @runtime: SLIMbus stream, allocated on @dev by hw_params
+ * @cfg: Configuration @runtime is prepared with
+ * @node: Entry in the list of the streams that have a @runtime
+ * @enabled: @runtime is prepared and enabled
+ *
+ * @dev, @runtime, @node and @enabled are protected by madera_slim_lock, which
+ * is taken inside the device lock of @dev.
+ */
+struct madera_slim_stream {
+	struct madera_priv *priv;
+	unsigned int port;
+	unsigned int num_chs;
+	unsigned int chs[MADERA_MAX_SLIM_CHANNELS];
+	struct slim_device *dev;
+	struct slim_stream_runtime *runtime;
+	struct slim_stream_config cfg;
+	struct list_head node;
+	bool enabled;
+};
+
+/**
+ * struct madera_slim_clk - The SLIMbus clock as the reference of an FLL
+ * @fll: FLL that takes the SLIMbus clock while it runs with a SLIMbus stream
+ *	 enabled; none if NULL
+ * @ref_src: Reference the machine driver set for @fll
+ * @ref_freq: Rate of @ref_src
+ * @fout: Output rate the machine driver set for @fll, 0 if stopped
+ * @users: Number of enabled SLIMbus streams
+ *
+ * Protected by madera_slim_lock, as is every change of @fll's references.
+ */
+struct madera_slim_clk {
+	struct madera_fll *fll;
+	int ref_src;
+	unsigned int ref_freq;
+	unsigned int fout;
+	unsigned int users;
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
@@ -143,6 +202,8 @@ struct madera_priv {
 	int tdm_slots[MADERA_MAX_AIF];
 
 	int domain_group_ref[MADERA_N_DOM_GRPS];
+
+	struct madera_slim_clk slim_clk;
 };
 
 struct madera_fll_cfg {
@@ -324,6 +385,11 @@ extern const unsigned int madera_mixer_values[MADERA_NUM_MIXER_INPUTS];
 
 extern const struct snd_soc_dai_ops madera_dai_ops;
 extern const struct snd_soc_dai_ops madera_simple_dai_ops;
+#if IS_ENABLED(CONFIG_SND_SOC_MADERA_SLIMBUS)
+extern const struct snd_soc_dai_ops madera_slim_dai_ops;
+#else
+#define madera_slim_dai_ops madera_simple_dai_ops
+#endif
 
 extern const struct snd_kcontrol_new madera_inmux[];
 extern const struct snd_kcontrol_new madera_inmode[];
@@ -430,7 +496,44 @@ int madera_init_bus_error_irq(struct madera_priv *priv, int dsp_num,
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
+int madera_slim_set_fll_refclk(struct madera_priv *priv, struct madera_fll *fll,
+			       int source, unsigned int fref, unsigned int fout);
+int madera_slim_set_fll_syncclk(struct madera_fll *fll, int source,
+				unsigned int fref, unsigned int fout);
+#else
+static inline void madera_init_slim_dai(struct madera_priv *priv, int id,
+					unsigned int rx_port,
+					unsigned int tx_port)
+{
+}
+
+static inline int madera_slim_set_fll_refclk(struct madera_priv *priv,
+					     struct madera_fll *fll, int source,
+					     unsigned int fref,
+					     unsigned int fout)
+{
+	return madera_set_fll_refclk(fll, source, fref, fout);
+}
+
+static inline int madera_slim_set_fll_syncclk(struct madera_fll *fll,
+					      int source, unsigned int fref,
+					      unsigned int fout)
+{
+	return madera_set_fll_syncclk(fll, source, fref, fout);
+}
+#endif
 
 int madera_set_output_mode(struct snd_soc_component *component, int output,
 			   bool differential);

-- 
2.56.1

