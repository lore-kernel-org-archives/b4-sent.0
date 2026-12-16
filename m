From: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
Date: Thu, 17 Dec 2026 02:30:25 +0530
Subject: [PATCH v3 16/16] ASoC: mediatek: Add MT6983 sound card
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261217-aries-audio-v3-16-d756b6ec56c3@yahoo.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797454810; l=8919;
 i=venkat.yadlapati@yahoo.com; s=20261023; h=from:subject:message-id;
 bh=iES0h6M0XTLxtPTkdePabddepk4RsFWCbdEVkOWUGA4=;
 b=sNzJ1jh01okU66GQCr1PPDdUl+sioopoOwxyEZPScHPMALD9tYdvaOIOPUrGvssnbjU3W91LZ
 RRihQWuCidkCr6lREDeKaqkbNDPXfN7FKwo++c3b6VttZW135x6dHpo
X-Developer-Key: i=venkat.yadlapati@yahoo.com; a=ed25519;
 pk=e8KStCtEMvUP1Se/riB/KVnDAQFEVR2Dw2PcuA8/eME=
X-Endpoint-Received: by B4 Relay for venkat.yadlapati@yahoo.com/20261023 with auth_id=1303
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add a machine driver for MT6983 (Dimensity 9000) boards with speaker
amplifiers on the enhanced TDM output, which expect four 32 bit slots at
48 kHz, and analog microphones on an MT6338 codec.

The capture links are only added when the board describes the ADDA_IN_BE
link.

Signed-off-by: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
---
 sound/soc/mediatek/Kconfig               |  11 ++
 sound/soc/mediatek/mt8192/Makefile       |   1 +
 sound/soc/mediatek/mt8192/mt6983-sound.c | 229 +++++++++++++++++++++++++++++++
 3 files changed, 241 insertions(+)

diff --git a/sound/soc/mediatek/Kconfig b/sound/soc/mediatek/Kconfig
index b294f8548737..fb581aff669c 100644
--- a/sound/soc/mediatek/Kconfig
+++ b/sound/soc/mediatek/Kconfig
@@ -322,6 +322,17 @@ config SND_SOC_MT8192
 	  Select Y if you have such device.
 	  If unsure select "N".
 
+config SND_SOC_MT6983_SOUND
+	tristate "ASoC Audio driver for MT6983 boards with TDM speaker amplifiers"
+	depends on SND_SOC_MT8192 && I2C
+	select SND_SOC_MT6338
+	select SND_SOC_TFA9865
+	help
+	  This adds the ASoC machine driver for MediaTek MT6983 boards
+	  with speaker amplifiers on the enhanced TDM output.
+	  Select Y if you have such device.
+	  If unsure select "N".
+
 config SND_SOC_MT8192_MT6359_RT1015_RT5682
 	tristate "ASoC Audio driver for MT8192 with MT6359 RT1015 RT5682 codec"
 	depends on I2C && GPIOLIB
diff --git a/sound/soc/mediatek/mt8192/Makefile b/sound/soc/mediatek/mt8192/Makefile
index 242fd7e5b580..98bb887433e4 100644
--- a/sound/soc/mediatek/mt8192/Makefile
+++ b/sound/soc/mediatek/mt8192/Makefile
@@ -15,3 +15,4 @@ snd-soc-mt8192-afe-y := \
 obj-$(CONFIG_SND_SOC_MT8192) += snd-soc-mt8192-afe.o
 obj-$(CONFIG_SND_SOC_MT8192_MT6359_RT1015_RT5682) += \
 	mt8192-mt6359-rt1015-rt5682.o
+obj-$(CONFIG_SND_SOC_MT6983_SOUND) += mt6983-sound.o
diff --git a/sound/soc/mediatek/mt8192/mt6983-sound.c b/sound/soc/mediatek/mt8192/mt6983-sound.c
new file mode 100644
index 000000000000..6a5bf818e5ba
--- /dev/null
+++ b/sound/soc/mediatek/mt8192/mt6983-sound.c
@@ -0,0 +1,229 @@
+// SPDX-License-Identifier: GPL-2.0
+/*
+ * MediaTek MT6983 ALSA SoC machine driver for ETDM speaker amplifiers
+ * and MTKAIF microphone capture.
+ */
+
+#include <linux/module.h>
+#include <linux/of.h>
+#include <linux/platform_device.h>
+#include <linux/sizes.h>
+#include <sound/pcm_params.h>
+#include <sound/soc.h>
+
+#include "../common/mtk-soc-card.h"
+#include "../common/mtk-soundcard-driver.h"
+
+static int mt6983_etdm_hw_params_fixup(struct snd_soc_pcm_runtime *rtd,
+				       struct snd_pcm_hw_params *params)
+{
+	/* the amplifiers expect four 32 bit slots at 48 kHz */
+	hw_param_interval(params, SNDRV_PCM_HW_PARAM_RATE)->min = 48000;
+	hw_param_interval(params, SNDRV_PCM_HW_PARAM_RATE)->max = 48000;
+	hw_param_interval(params, SNDRV_PCM_HW_PARAM_CHANNELS)->min = 4;
+	hw_param_interval(params, SNDRV_PCM_HW_PARAM_CHANNELS)->max = 4;
+	snd_mask_reset_range(hw_param_mask(params, SNDRV_PCM_HW_PARAM_FORMAT),
+			     0, (__force unsigned int)SNDRV_PCM_FORMAT_LAST);
+	params_set_format(params, SNDRV_PCM_FORMAT_S32_LE);
+
+	return 0;
+}
+
+/*
+ * The playback memory interfaces feed ETDM_OUT_BE without a sample rate
+ * converter, so the front ends have to run at the 48 kHz of the back end.
+ */
+static int mt6983_playback_startup(struct snd_pcm_substream *substream)
+{
+	int ret;
+
+	ret = snd_pcm_hw_constraint_single(substream->runtime, SNDRV_PCM_HW_PARAM_RATE, 48000);
+	if (ret < 0)
+		return ret;
+
+	return 0;
+}
+
+static const struct snd_soc_ops mt6983_playback_ops = {
+	.startup = mt6983_playback_startup,
+};
+
+static int mt6983_capture_startup(struct snd_pcm_substream *substream)
+{
+	int ret;
+
+	ret = snd_pcm_hw_constraint_single(substream->runtime, SNDRV_PCM_HW_PARAM_RATE, 48000);
+	if (ret < 0)
+		return ret;
+
+	ret = snd_pcm_hw_constraint_single(substream->runtime, SNDRV_PCM_HW_PARAM_CHANNELS, 1);
+	if (ret < 0)
+		return ret;
+
+	/* the VUL12 buffer is in audio SRAM */
+	ret = snd_pcm_hw_constraint_minmax(substream->runtime, SNDRV_PCM_HW_PARAM_BUFFER_BYTES,
+					   0, SZ_32K);
+	if (ret < 0)
+		return ret;
+
+	return 0;
+}
+
+static const struct snd_soc_ops mt6983_capture_ops = {
+	.startup = mt6983_capture_startup,
+};
+
+/* FE */
+SND_SOC_DAILINK_DEFS(playback1,
+		     DAILINK_COMP_ARRAY(COMP_CPU("DL1")),
+		     DAILINK_COMP_ARRAY(COMP_DUMMY()),
+		     DAILINK_COMP_ARRAY(COMP_EMPTY()));
+
+SND_SOC_DAILINK_DEFS(playback12,
+		     DAILINK_COMP_ARRAY(COMP_CPU("DL12")),
+		     DAILINK_COMP_ARRAY(COMP_DUMMY()),
+		     DAILINK_COMP_ARRAY(COMP_EMPTY()));
+
+SND_SOC_DAILINK_DEFS(capture1,
+		     DAILINK_COMP_ARRAY(COMP_CPU("UL1")),
+		     DAILINK_COMP_ARRAY(COMP_DUMMY()),
+		     DAILINK_COMP_ARRAY(COMP_EMPTY()));
+
+/* BE */
+SND_SOC_DAILINK_DEFS(etdm_out,
+		     DAILINK_COMP_ARRAY(COMP_CPU("ETDMOUT")),
+		     DAILINK_COMP_ARRAY(COMP_DUMMY()),
+		     DAILINK_COMP_ARRAY(COMP_EMPTY()));
+
+SND_SOC_DAILINK_DEFS(adda_in,
+		     DAILINK_COMP_ARRAY(COMP_CPU("ADDA")),
+		     DAILINK_COMP_ARRAY(COMP_DUMMY()),
+		     DAILINK_COMP_ARRAY(COMP_EMPTY()));
+
+enum {
+	MT6983_PLAYBACK1,
+	MT6983_PLAYBACK12,
+	MT6983_ETDM_OUT,
+	MT6983_CAPTURE1,
+	MT6983_ADDA_IN,
+};
+
+static struct snd_soc_dai_link mt6983_dai_links[] = {
+	[MT6983_PLAYBACK1] = {
+		.name = "Playback_1",
+		.stream_name = "Playback_1",
+		.trigger = {SND_SOC_DPCM_TRIGGER_PRE,
+			    SND_SOC_DPCM_TRIGGER_PRE},
+		.dynamic = 1,
+		.playback_only = 1,
+		.ops = &mt6983_playback_ops,
+		SND_SOC_DAILINK_REG(playback1),
+	},
+	[MT6983_PLAYBACK12] = {
+		.name = "Playback_12",
+		.stream_name = "Playback_12",
+		.trigger = {SND_SOC_DPCM_TRIGGER_PRE,
+			    SND_SOC_DPCM_TRIGGER_PRE},
+		.dynamic = 1,
+		.playback_only = 1,
+		.ops = &mt6983_playback_ops,
+		SND_SOC_DAILINK_REG(playback12),
+	},
+	[MT6983_ETDM_OUT] = {
+		.name = "ETDM_OUT_BE",
+		.no_pcm = 1,
+		.playback_only = 1,
+		/* default when the board only sets dai-format */
+		.dai_fmt = SND_SOC_DAIFMT_DSP_A | SND_SOC_DAIFMT_NB_NF |
+			   SND_SOC_DAIFMT_CBC_CFC,
+		.be_hw_params_fixup = mt6983_etdm_hw_params_fixup,
+		SND_SOC_DAILINK_REG(etdm_out),
+	},
+	[MT6983_CAPTURE1] = {
+		.name = "Capture_1",
+		.stream_name = "Capture_1",
+		.trigger = {SND_SOC_DPCM_TRIGGER_PRE, SND_SOC_DPCM_TRIGGER_PRE},
+		.dynamic = 1,
+		.capture_only = 1,
+		.ops = &mt6983_capture_ops,
+		SND_SOC_DAILINK_REG(capture1),
+	},
+	[MT6983_ADDA_IN] = {
+		.name = "ADDA_IN_BE",
+		.no_pcm = 1,
+		.capture_only = 1,
+		SND_SOC_DAILINK_REG(adda_in),
+	},
+};
+
+static const struct snd_soc_dapm_widget mt6983_widgets[] = {
+	SND_SOC_DAPM_SPK("Speakers", NULL),
+	SND_SOC_DAPM_MIC("Internal Mic", NULL),
+};
+
+static const struct snd_kcontrol_new mt6983_controls[] = {
+	SOC_DAPM_PIN_SWITCH("Speakers"),
+	SOC_DAPM_PIN_SWITCH("Internal Mic"),
+};
+
+static struct snd_soc_card mt6983_card = {
+	.driver_name = "mt6983",
+	.owner = THIS_MODULE,
+	.dai_link = mt6983_dai_links,
+	.num_links = ARRAY_SIZE(mt6983_dai_links),
+	.dapm_widgets = mt6983_widgets,
+	.num_dapm_widgets = ARRAY_SIZE(mt6983_widgets),
+	.controls = mt6983_controls,
+	.num_controls = ARRAY_SIZE(mt6983_controls),
+};
+
+static struct mtk_platform_card_data mt6983_card_data = {
+	.card = &mt6983_card,
+};
+
+static const struct mtk_soundcard_pdata mt6983_pdata = {
+	.card_name = "mt6983-sound",
+	.card_data = &mt6983_card_data,
+};
+
+static const struct of_device_id mt6983_sound_dt_match[] = {
+	{ .compatible = "mediatek,mt6983-sound", .data = &mt6983_pdata },
+	{ }
+};
+MODULE_DEVICE_TABLE(of, mt6983_sound_dt_match);
+
+static bool mt6983_has_link(struct device_node *np, const char *name)
+{
+	const char *link;
+
+	for_each_available_child_of_node_scoped(np, child)
+		if (!of_property_read_string(child, "link-name", &link) &&
+		    !strcmp(link, name))
+			return true;
+
+	return false;
+}
+
+static int mt6983_sound_probe(struct platform_device *pdev)
+{
+	bool capture = mt6983_has_link(pdev->dev.of_node, "ADDA_IN_BE");
+
+	mt6983_card.num_links = capture ? ARRAY_SIZE(mt6983_dai_links) : MT6983_CAPTURE1;
+	/* The microphone widget and its switch come last */
+	mt6983_card.num_dapm_widgets = capture ? ARRAY_SIZE(mt6983_widgets) : 1;
+	mt6983_card.num_controls = capture ? ARRAY_SIZE(mt6983_controls) : 1;
+	return mtk_soundcard_common_probe(pdev);
+}
+
+static struct platform_driver mt6983_sound_driver = {
+	.driver = {
+		.name = "mt6983-sound",
+		.of_match_table = mt6983_sound_dt_match,
+		.pm = &snd_soc_pm_ops,
+	},
+	.probe = mt6983_sound_probe,
+};
+module_platform_driver(mt6983_sound_driver);
+
+MODULE_DESCRIPTION("MediaTek MT6983 ALSA SoC machine driver");
+MODULE_LICENSE("GPL");

-- 
2.56.1

