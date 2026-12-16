From: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
Date: Thu, 17 Dec 2026 02:30:20 +0530
Subject: [PATCH v3 11/16] ASoC: mediatek: mt8192: Add the enhanced TDM
 output
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261217-aries-audio-v3-11-d756b6ec56c3@yahoo.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797454810; l=19061;
 i=venkat.yadlapati@yahoo.com; s=20261023; h=from:subject:message-id;
 bh=mp8LQEC3+YccQ1GJcPaHjxTxPwXJIYzms5eSogdLLyA=;
 b=op3ZYA4rl+528DiGKomqAvwsJW9Zhfa0EMQhGiYFVJM1HRcPvVQaj1s6V56gFt/WBGyQ88n09
 +Q8MlDAbWQ7Cx/wtgwXN6e/mapAp8zgQi9WaX29KrbGm+tCZ4HnhzYt
X-Developer-Key: i=venkat.yadlapati@yahoo.com; a=ed25519;
 pk=e8KStCtEMvUP1Se/riB/KVnDAQFEVR2Dw2PcuA8/eME=
X-Endpoint-Received: by B4 Relay for venkat.yadlapati@yahoo.com/20261023 with auth_id=1303
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The MT6983 AFE has an enhanced TDM (ETDM) output that the MT8192 one
doesn't, which drives the speaker amplifiers of MT6983 boards.

Add a DAI for its first output, with its interconnect, and register it
on SoCs that have it.

The DAI is a clock provider. It takes the format set by the machine
driver, DSP A when none is set, as in the MediaTek driver.

The output is enabled on trigger, once it is set up, and its O64 and
O65 interconnect outputs use the 24 bit mode, like the other outputs.

Signed-off-by: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
---
 sound/soc/mediatek/mt8192/Makefile            |   3 +-
 sound/soc/mediatek/mt8192/mt8192-afe-common.h |   4 +
 sound/soc/mediatek/mt8192/mt8192-afe-pcm.c    |  14 ++
 sound/soc/mediatek/mt8192/mt8192-dai-etdm.c   | 339 ++++++++++++++++++++++++++
 sound/soc/mediatek/mt8192/mt8192-reg.h        |  51 ++++
 5 files changed, 410 insertions(+), 1 deletion(-)

diff --git a/sound/soc/mediatek/mt8192/Makefile b/sound/soc/mediatek/mt8192/Makefile
index d60c36bcdcce..242fd7e5b580 100644
--- a/sound/soc/mediatek/mt8192/Makefile
+++ b/sound/soc/mediatek/mt8192/Makefile
@@ -9,7 +9,8 @@ snd-soc-mt8192-afe-y := \
 	mt8192-afe-control.o \
 	mt8192-dai-i2s.o \
 	mt8192-dai-pcm.o \
-	mt8192-dai-tdm.o
+	mt8192-dai-tdm.o \
+	mt8192-dai-etdm.o
 
 obj-$(CONFIG_SND_SOC_MT8192) += snd-soc-mt8192-afe.o
 obj-$(CONFIG_SND_SOC_MT8192_MT6359_RT1015_RT5682) += \
diff --git a/sound/soc/mediatek/mt8192/mt8192-afe-common.h b/sound/soc/mediatek/mt8192/mt8192-afe-common.h
index 6ccb739d7f28..8e045f0f0565 100644
--- a/sound/soc/mediatek/mt8192/mt8192-afe-common.h
+++ b/sound/soc/mediatek/mt8192/mt8192-afe-common.h
@@ -62,6 +62,7 @@ enum {
 	MT8192_DAI_PCM_1,
 	MT8192_DAI_PCM_2,
 	MT8192_DAI_TDM,
+	MT8192_DAI_ETDM_OUT,
 	MT8192_DAI_NUM,
 };
 
@@ -133,6 +134,7 @@ struct clk;
  * @max_register: highest AFE register
  * @has_audiosys_reset: the AFE has an "audiosys" reset
  * @has_infra_dcm: the bus DCM of the AFE is controlled in infracfg
+ * @has_etdm: the AFE has the enhanced TDM interfaces (MT6983)
  * @own_regmap: the AFE has its own MMIO regmap, not the one of its parent
  */
 struct mt8192_afe_data {
@@ -140,6 +142,7 @@ struct mt8192_afe_data {
 	unsigned int max_register;
 	bool has_audiosys_reset;
 	bool has_infra_dcm;
+	bool has_etdm;
 	bool own_regmap;
 };
 
@@ -174,6 +177,7 @@ int mt8192_dai_adda_register(struct mtk_base_afe *afe);
 int mt8192_dai_i2s_register(struct mtk_base_afe *afe);
 int mt8192_dai_pcm_register(struct mtk_base_afe *afe);
 int mt8192_dai_tdm_register(struct mtk_base_afe *afe);
+int mt8192_dai_etdm_register(struct mtk_base_afe *afe);
 
 int mt8192_dai_i2s_set_share(struct mtk_base_afe *afe, const char *main_i2s_name,
 			     const char *secondary_i2s_name);
diff --git a/sound/soc/mediatek/mt8192/mt8192-afe-pcm.c b/sound/soc/mediatek/mt8192/mt8192-afe-pcm.c
index 46afaf29c5e2..89b6403311a6 100644
--- a/sound/soc/mediatek/mt8192/mt8192-afe-pcm.c
+++ b/sound/soc/mediatek/mt8192/mt8192-afe-pcm.c
@@ -2124,6 +2124,9 @@ static int mt8192_afe_runtime_resume(struct device *dev)
 	/* set all output port to 24bit */
 	regmap_write(afe->regmap, AFE_CONN_24BIT, 0xffffffff);
 	regmap_write(afe->regmap, AFE_CONN_24BIT_1, 0xffffffff);
+	if (afe_priv->data->has_etdm)
+		regmap_set_bits(afe->regmap, AFE_CONN_24BIT_2,
+				AFE_CONN_24BIT_O64 | AFE_CONN_24BIT_O65);
 
 	/* enable AFE */
 	regmap_update_bits(afe->regmap, AFE_DAC_CON0, AFE_ON_MASK_SFT, 0x1);
@@ -2367,6 +2370,17 @@ static int mt8192_afe_pcm_dev_probe(struct platform_device *pdev)
 	/* init sub_dais */
 	INIT_LIST_HEAD(&afe->sub_dais);
 
+	/*
+	 * Sub DAIs are prepended to the list and the memory interface DAIs
+	 * must come first: DL1 has ID 0, which ASoC replaces by the index of
+	 * the DAI.
+	 */
+	if (afe_priv->data->has_etdm) {
+		ret = mt8192_dai_etdm_register(afe);
+		if (ret)
+			return dev_err_probe(afe->dev, ret, "etdm register fail");
+	}
+
 	for (i = 0; i < ARRAY_SIZE(dai_register_cbs); i++) {
 		ret = dai_register_cbs[i](afe);
 		if (ret)
diff --git a/sound/soc/mediatek/mt8192/mt8192-dai-etdm.c b/sound/soc/mediatek/mt8192/mt8192-dai-etdm.c
new file mode 100644
index 000000000000..2f03bd84be45
--- /dev/null
+++ b/sound/soc/mediatek/mt8192/mt8192-dai-etdm.c
@@ -0,0 +1,339 @@
+// SPDX-License-Identifier: GPL-2.0
+/*
+ * MediaTek ALSA SoC Audio DAI ETDM (enhanced TDM) control of MT6983,
+ * an MT8192 compatible AFE.
+ *
+ * Based on the MediaTek MT6983 vendor driver.
+ */
+
+#include <linux/regmap.h>
+#include <sound/pcm_params.h>
+
+#include "mt8192-afe-clk.h"
+#include "mt8192-afe-common.h"
+#include "mt8192-interconnection.h"
+
+enum {
+	ETDM_CLK_SOURCE_H26M = 0,
+	ETDM_CLK_SOURCE_APLL = 1,
+};
+
+enum {
+	ETDM_RELATCH_SEL_H26M = 0,
+	ETDM_RELATCH_SEL_APLL = 1,
+};
+
+enum {
+	ETDM_FMT_I2S = 0,
+	ETDM_FMT_LJ = 1,
+	ETDM_FMT_RJ = 2,
+	ETDM_FMT_EIAJ = 3,
+	ETDM_FMT_DSP_A = 4,
+	ETDM_FMT_DSP_B = 5,
+};
+
+enum {
+	ETDM_WLEN_16_BIT = 0xf,
+	ETDM_WLEN_32_BIT = 0x1f,
+};
+
+#define ETDM_SLAVE_SEL_ETDMIN0_MASTER	0
+#define ETDM_SLAVE_SEL_ETDMIN1_MASTER	2
+
+struct mtk_afe_etdm_priv {
+	unsigned int rate;	/* read by the DAPM APLL routes, under the DAPM mutex */
+	unsigned int fmt;	/* ETDM_FMT_* */
+};
+
+static unsigned int etdm_fs_timing(unsigned int rate)
+{
+	switch (rate) {
+	case 8000: return 0;
+	case 12000: return 1;
+	case 16000: return 2;
+	case 24000: return 3;
+	case 32000: return 4;
+	case 48000: return 5;
+	case 96000: return 7;
+	case 192000: return 9;
+	case 384000: return 11;
+	case 11025: return 16;
+	case 22050: return 17;
+	case 44100: return 18;
+	case 88200: return 19;
+	case 176400: return 20;
+	case 352800: return 21;
+	default: return 5;
+	}
+}
+
+static unsigned int etdm_interconn_rate(unsigned int rate)
+{
+	switch (rate) {
+	case 8000: return 0;
+	case 11025: return 1;
+	case 12000: return 2;
+	case 16000: return 4;
+	case 22050: return 5;
+	case 24000: return 6;
+	case 32000: return 8;
+	case 44100: return 9;
+	case 48000: return 10;
+	case 88200: return 13;
+	case 96000: return 14;
+	case 176400: return 17;
+	case 192000: return 18;
+	case 352800: return 21;
+	case 384000: return 22;
+	default: return 10;
+	}
+}
+
+static const struct snd_kcontrol_new mtk_etdm_out_ch1_mix[] = {
+	SOC_DAPM_SINGLE_AUTODISABLE("DL1_CH1", AFE_CONN62, I_DL1_CH1, 1, 0),
+	SOC_DAPM_SINGLE_AUTODISABLE("DL2_CH1", AFE_CONN62, I_DL2_CH1, 1, 0),
+	SOC_DAPM_SINGLE_AUTODISABLE("DL12_CH1", AFE_CONN62, I_DL12_CH1, 1, 0),
+};
+
+static const struct snd_kcontrol_new mtk_etdm_out_ch2_mix[] = {
+	SOC_DAPM_SINGLE_AUTODISABLE("DL1_CH2", AFE_CONN63, I_DL1_CH2, 1, 0),
+	SOC_DAPM_SINGLE_AUTODISABLE("DL2_CH2", AFE_CONN63, I_DL2_CH2, 1, 0),
+	SOC_DAPM_SINGLE_AUTODISABLE("DL12_CH2", AFE_CONN63, I_DL12_CH2, 1, 0),
+};
+
+static const struct snd_kcontrol_new mtk_etdm_out_ch3_mix[] = {
+	SOC_DAPM_SINGLE_AUTODISABLE("DL1_CH1", AFE_CONN64, I_DL1_CH1, 1, 0),
+	SOC_DAPM_SINGLE_AUTODISABLE("DL2_CH1", AFE_CONN64, I_DL2_CH1, 1, 0),
+	SOC_DAPM_SINGLE_AUTODISABLE("DL12_CH1", AFE_CONN64, I_DL12_CH1, 1, 0),
+};
+
+static const struct snd_kcontrol_new mtk_etdm_out_ch4_mix[] = {
+	SOC_DAPM_SINGLE_AUTODISABLE("DL1_CH2", AFE_CONN65, I_DL1_CH2, 1, 0),
+	SOC_DAPM_SINGLE_AUTODISABLE("DL2_CH2", AFE_CONN65, I_DL2_CH2, 1, 0),
+	SOC_DAPM_SINGLE_AUTODISABLE("DL12_CH2", AFE_CONN65, I_DL12_CH2, 1, 0),
+};
+
+static int mtk_afe_etdm_apll_connect(struct snd_soc_dapm_widget *source,
+				     struct snd_soc_dapm_widget *sink)
+{
+	struct snd_soc_component *cmpnt = snd_soc_dapm_to_component(sink->dapm);
+	struct mtk_base_afe *afe = snd_soc_component_get_drvdata(cmpnt);
+	struct mt8192_afe_private *afe_priv = afe->platform_priv;
+	struct mtk_afe_etdm_priv *etdm_priv =
+		afe_priv->dai_priv[MT8192_DAI_ETDM_OUT];
+	int cur_apll = mt8192_get_apll_by_name(afe, source->name);
+
+	return mt8192_get_apll_by_rate(afe, etdm_priv->rate) == cur_apll;
+}
+
+static const struct snd_soc_dapm_widget mtk_dai_etdm_widgets[] = {
+	SND_SOC_DAPM_MIXER("ETDM_OUT_CH1", SND_SOC_NOPM, 0, 0,
+			   mtk_etdm_out_ch1_mix,
+			   ARRAY_SIZE(mtk_etdm_out_ch1_mix)),
+	SND_SOC_DAPM_MIXER("ETDM_OUT_CH2", SND_SOC_NOPM, 0, 0,
+			   mtk_etdm_out_ch2_mix,
+			   ARRAY_SIZE(mtk_etdm_out_ch2_mix)),
+	SND_SOC_DAPM_MIXER("ETDM_OUT_CH3", SND_SOC_NOPM, 0, 0,
+			   mtk_etdm_out_ch3_mix,
+			   ARRAY_SIZE(mtk_etdm_out_ch3_mix)),
+	SND_SOC_DAPM_MIXER("ETDM_OUT_CH4", SND_SOC_NOPM, 0, 0,
+			   mtk_etdm_out_ch4_mix,
+			   ARRAY_SIZE(mtk_etdm_out_ch4_mix)),
+};
+
+static const struct snd_soc_dapm_route mtk_dai_etdm_routes[] = {
+	{"ETDM_OUT_CH1", "DL1_CH1", "DL1"},
+	{"ETDM_OUT_CH2", "DL1_CH2", "DL1"},
+	{"ETDM_OUT_CH3", "DL1_CH1", "DL1"},
+	{"ETDM_OUT_CH4", "DL1_CH2", "DL1"},
+
+	{"ETDM_OUT_CH1", "DL2_CH1", "DL2"},
+	{"ETDM_OUT_CH2", "DL2_CH2", "DL2"},
+	{"ETDM_OUT_CH3", "DL2_CH1", "DL2"},
+	{"ETDM_OUT_CH4", "DL2_CH2", "DL2"},
+
+	{"ETDM_OUT_CH1", "DL12_CH1", "DL12"},
+	{"ETDM_OUT_CH2", "DL12_CH2", "DL12"},
+	{"ETDM_OUT_CH3", "DL12_CH1", "DL12"},
+	{"ETDM_OUT_CH4", "DL12_CH2", "DL12"},
+
+	{"ETDM Playback", NULL, "ETDM_OUT_CH1"},
+	{"ETDM Playback", NULL, "ETDM_OUT_CH2"},
+	{"ETDM Playback", NULL, "ETDM_OUT_CH3"},
+	{"ETDM Playback", NULL, "ETDM_OUT_CH4"},
+
+	{"ETDM Playback", NULL, "aud_tdm_clk"},
+	{"ETDM Playback", NULL, APLL1_W_NAME, mtk_afe_etdm_apll_connect},
+	{"ETDM Playback", NULL, APLL2_W_NAME, mtk_afe_etdm_apll_connect},
+};
+
+static int mtk_dai_etdm_hw_params(struct snd_pcm_substream *substream,
+				  struct snd_pcm_hw_params *params,
+				  struct snd_soc_dai *dai)
+{
+	struct mtk_base_afe *afe = snd_soc_dai_get_drvdata(dai);
+	struct mt8192_afe_private *afe_priv = afe->platform_priv;
+	struct mtk_afe_etdm_priv *etdm_priv = afe_priv->dai_priv[dai->id];
+	struct snd_soc_dapm_context *dapm = snd_soc_component_to_dapm(dai->component);
+	unsigned int rate = params_rate(params);
+	unsigned int channels = params_channels(params);
+	unsigned int width = params_physical_width(params);
+	struct regmap *map = afe->regmap;
+
+	/* The APLL routes are checked when the stream is powered up */
+	snd_soc_dapm_mutex_lock(dapm);
+	etdm_priv->rate = rate;
+	snd_soc_dapm_mutex_unlock(dapm);
+
+	regmap_update_bits(map, ETDM_OUT1_CON1, ETDM_INITIAL_COUNT_MASK_SFT,
+			   0x5 << ETDM_INITIAL_COUNT_SFT);
+	regmap_update_bits(map, ETDM_OUT1_CON1, ETDM_INITIAL_POINT_MASK_SFT,
+			   0x6 << ETDM_INITIAL_POINT_SFT);
+	regmap_update_bits(map, ETDM_OUT1_CON1, ETDM_LRCK_RESET_MASK_SFT,
+			   0x1 << ETDM_LRCK_RESET_SFT);
+	regmap_update_bits(map, ETDM_OUT1_CON4, ETDM_OUT_FS_TIMING_SEL_MASK_SFT,
+			   etdm_fs_timing(rate) << ETDM_OUT_FS_TIMING_SEL_SFT);
+	regmap_update_bits(map, ETDM_OUT1_CON4,
+			   ETDM_OUT_CLOCK_SOURCE_SEL_MASK_SFT,
+			   ETDM_CLK_SOURCE_APLL << ETDM_OUT_CLOCK_SOURCE_SEL_SFT);
+	regmap_update_bits(map, ETDM_OUT1_CON4,
+			   ETDM_OUT_INTERCONN_EN_SEL_MASK_SFT,
+			   etdm_interconn_rate(rate) << ETDM_OUT_INTERCONN_EN_SEL_SFT);
+
+	regmap_update_bits(map, ETDM_OUT1_CON0, ETDM_FMT_MASK_SFT,
+			   etdm_priv->fmt << ETDM_FMT_SFT);
+	regmap_update_bits(map, ETDM_OUT1_CON0, ETDM_CH_NUM_MASK_SFT,
+			   (channels - 1) << ETDM_CH_NUM_SFT);
+	regmap_update_bits(map, ETDM_OUT1_CON0, ETDM_RELATCH_DOMAIN_MASK_SFT,
+			   ETDM_RELATCH_SEL_APLL << ETDM_RELATCH_DOMAIN_SFT);
+	regmap_update_bits(map, ETDM_OUT1_CON0, ETDM_BIT_LENGTH_MASK_SFT,
+			   (width - 1) << ETDM_BIT_LENGTH_SFT);
+	regmap_update_bits(map, ETDM_OUT1_CON0, ETDM_WORD_LENGTH_MASK_SFT,
+			   (width <= 16 ? ETDM_WLEN_16_BIT : ETDM_WLEN_32_BIT)
+			   << ETDM_WORD_LENGTH_SFT);
+
+	/* the outputs are the clock masters of the ETDM inputs */
+	regmap_update_bits(map, ETDM_0_3_COWORK_CON0,
+			   ETDM_OUT0_SLAVE_SEL_MASK_SFT,
+			   ETDM_SLAVE_SEL_ETDMIN0_MASTER << ETDM_OUT0_SLAVE_SEL_SFT);
+	regmap_update_bits(map, ETDM_0_3_COWORK_CON0,
+			   ETDM_OUT1_SLAVE_SEL_MASK_SFT,
+			   ETDM_SLAVE_SEL_ETDMIN1_MASTER << ETDM_OUT1_SLAVE_SEL_SFT);
+	regmap_update_bits(map, ETDM_0_3_COWORK_CON1,
+			   ETDM_OUT0_INTERCONN_MUX_SEL_MASK_SFT,
+			   0x1 << ETDM_OUT0_INTERCONN_MUX_SEL_SFT);
+
+	return 0;
+}
+
+/* Enable the output once it is set up, like the memory interfaces */
+static int mtk_dai_etdm_trigger(struct snd_pcm_substream *substream, int cmd,
+				struct snd_soc_dai *dai)
+{
+	struct mtk_base_afe *afe = snd_soc_dai_get_drvdata(dai);
+
+	switch (cmd) {
+	case SNDRV_PCM_TRIGGER_START:
+	case SNDRV_PCM_TRIGGER_RESUME:
+		return regmap_set_bits(afe->regmap, ETDM_OUT1_CON0, BIT(ETDM_OUT_EN_SFT));
+	case SNDRV_PCM_TRIGGER_STOP:
+	case SNDRV_PCM_TRIGGER_SUSPEND:
+		return regmap_clear_bits(afe->regmap, ETDM_OUT1_CON0, BIT(ETDM_OUT_EN_SFT));
+	default:
+		return -EINVAL;
+	}
+}
+
+static int mtk_dai_etdm_set_fmt(struct snd_soc_dai *dai, unsigned int fmt)
+{
+	struct mtk_base_afe *afe = snd_soc_dai_get_drvdata(dai);
+	struct mt8192_afe_private *afe_priv = afe->platform_priv;
+	struct mtk_afe_etdm_priv *etdm_priv = afe_priv->dai_priv[dai->id];
+
+	/* Only the clock provider mode, without inversion, is supported */
+	if ((fmt & SND_SOC_DAIFMT_CLOCK_PROVIDER_MASK) != SND_SOC_DAIFMT_BP_FP ||
+	    (fmt & SND_SOC_DAIFMT_INV_MASK) != SND_SOC_DAIFMT_NB_NF)
+		return -EINVAL;
+
+	switch (fmt & SND_SOC_DAIFMT_FORMAT_MASK) {
+	case SND_SOC_DAIFMT_I2S:
+		etdm_priv->fmt = ETDM_FMT_I2S;
+		break;
+	case SND_SOC_DAIFMT_LEFT_J:
+		etdm_priv->fmt = ETDM_FMT_LJ;
+		break;
+	case SND_SOC_DAIFMT_RIGHT_J:
+		etdm_priv->fmt = ETDM_FMT_RJ;
+		break;
+	case SND_SOC_DAIFMT_DSP_A:
+		etdm_priv->fmt = ETDM_FMT_DSP_A;
+		break;
+	case SND_SOC_DAIFMT_DSP_B:
+		etdm_priv->fmt = ETDM_FMT_DSP_B;
+		break;
+	default:
+		return -EINVAL;
+	}
+
+	return 0;
+}
+
+static const struct snd_soc_dai_ops mtk_dai_etdm_ops = {
+	.hw_params = mtk_dai_etdm_hw_params,
+	.trigger = mtk_dai_etdm_trigger,
+	.set_fmt = mtk_dai_etdm_set_fmt,
+};
+
+/* No 64 kHz: the FS timing and interconnection tables have no entry for it */
+#define MTK_ETDM_RATES (SNDRV_PCM_RATE_8000_48000 | \
+			SNDRV_PCM_RATE_88200 | \
+			SNDRV_PCM_RATE_96000 | \
+			SNDRV_PCM_RATE_176400 | \
+			SNDRV_PCM_RATE_192000)
+#define MTK_ETDM_FORMATS (SNDRV_PCM_FMTBIT_S16_LE | \
+			  SNDRV_PCM_FMTBIT_S24_LE | \
+			  SNDRV_PCM_FMTBIT_S32_LE)
+
+static struct snd_soc_dai_driver mtk_dai_etdm_driver[] = {
+	{
+		.name = "ETDMOUT",
+		.id = MT8192_DAI_ETDM_OUT,
+		.playback = {
+			.stream_name = "ETDM Playback",
+			.channels_min = 1,
+			.channels_max = 4,
+			.rates = MTK_ETDM_RATES,
+			.formats = MTK_ETDM_FORMATS,
+		},
+		.ops = &mtk_dai_etdm_ops,
+	},
+};
+
+int mt8192_dai_etdm_register(struct mtk_base_afe *afe)
+{
+	struct mt8192_afe_private *afe_priv = afe->platform_priv;
+	struct mtk_afe_etdm_priv *etdm_priv;
+	struct mtk_base_afe_dai *dai;
+
+	dai = devm_kzalloc_obj(afe->dev, *dai);
+	if (!dai)
+		return -ENOMEM;
+
+	etdm_priv = devm_kzalloc_obj(afe->dev, *etdm_priv);
+	if (!etdm_priv)
+		return -ENOMEM;
+	/* DSP A until the machine driver sets a dai-format */
+	etdm_priv->fmt = ETDM_FMT_DSP_A;
+	afe_priv->dai_priv[MT8192_DAI_ETDM_OUT] = etdm_priv;
+
+	list_add(&dai->list, &afe->sub_dais);
+
+	dai->dai_drivers = mtk_dai_etdm_driver;
+	dai->num_dai_drivers = ARRAY_SIZE(mtk_dai_etdm_driver);
+	dai->dapm_widgets = mtk_dai_etdm_widgets;
+	dai->num_dapm_widgets = ARRAY_SIZE(mtk_dai_etdm_widgets);
+	dai->dapm_routes = mtk_dai_etdm_routes;
+	dai->num_dapm_routes = ARRAY_SIZE(mtk_dai_etdm_routes);
+
+	return 0;
+}
diff --git a/sound/soc/mediatek/mt8192/mt8192-reg.h b/sound/soc/mediatek/mt8192/mt8192-reg.h
index b9fb80d4afec..ff0b78296da9 100644
--- a/sound/soc/mediatek/mt8192/mt8192-reg.h
+++ b/sound/soc/mediatek/mt8192/mt8192-reg.h
@@ -3126,6 +3126,57 @@ enum {
 
 #define AFE_MAX_REGISTER AFE_SECURE_MASK_TINY_CONN7
 
+/* MT6983 */
+#define AFE_CONN62                                     0x1410
+#define AFE_CONN63                                     0x1414
+#define AFE_CONN64                                     0x1418
+#define AFE_CONN65                                     0x141c
+#define AFE_CONN_24BIT_2                               0x1658
+#define AFE_CONN_24BIT_O64                             BIT(0)
+#define AFE_CONN_24BIT_O65                             BIT(1)
+#define ETDM_OUT1_CON0                                 0x1454
+#define ETDM_OUT1_CON1                                 0x1458
+#define ETDM_OUT1_CON2                                 0x145c
+#define ETDM_OUT1_CON3                                 0x1460
+#define ETDM_OUT1_CON4                                 0x1464
+#define ETDM_0_3_COWORK_CON0                           0x18b0
+#define ETDM_0_3_COWORK_CON1                           0x18b4
+
+/* ETDM_OUT1_CON0 */
+#define ETDM_OUT_EN_SFT                                0
+#define ETDM_FMT_SFT                                   6
+#define ETDM_FMT_MASK_SFT                              (0x7 << 6)
+#define ETDM_BIT_LENGTH_SFT                            11
+#define ETDM_BIT_LENGTH_MASK_SFT                       (0x1f << 11)
+#define ETDM_WORD_LENGTH_SFT                           16
+#define ETDM_WORD_LENGTH_MASK_SFT                      (0x1f << 16)
+#define ETDM_CH_NUM_SFT                                23
+#define ETDM_CH_NUM_MASK_SFT                           (0x1f << 23)
+#define ETDM_RELATCH_DOMAIN_SFT                        28
+#define ETDM_RELATCH_DOMAIN_MASK_SFT                   (0x7 << 28)
+/* ETDM_OUT1_CON1 */
+#define ETDM_INITIAL_COUNT_SFT                         0
+#define ETDM_INITIAL_COUNT_MASK_SFT                    (0x1f << 0)
+#define ETDM_INITIAL_POINT_SFT                         5
+#define ETDM_INITIAL_POINT_MASK_SFT                    (0x1f << 5)
+#define ETDM_LRCK_RESET_SFT                            15
+#define ETDM_LRCK_RESET_MASK_SFT                       (0x1 << 15)
+/* ETDM_OUT1_CON4 */
+#define ETDM_OUT_FS_TIMING_SEL_SFT                     0
+#define ETDM_OUT_FS_TIMING_SEL_MASK_SFT                (0x1f << 0)
+#define ETDM_OUT_CLOCK_SOURCE_SEL_SFT                  6
+#define ETDM_OUT_CLOCK_SOURCE_SEL_MASK_SFT             (0x7 << 6)
+#define ETDM_OUT_INTERCONN_EN_SEL_SFT                  24
+#define ETDM_OUT_INTERCONN_EN_SEL_MASK_SFT             (0x1f << 24)
+/* ETDM_0_3_COWORK_CON0 */
+#define ETDM_OUT0_SLAVE_SEL_SFT                        8
+#define ETDM_OUT0_SLAVE_SEL_MASK_SFT                   (0xf << 8)
+#define ETDM_OUT1_SLAVE_SEL_SFT                        20
+#define ETDM_OUT1_SLAVE_SEL_MASK_SFT                   (0xf << 20)
+/* ETDM_0_3_COWORK_CON1 */
+#define ETDM_OUT0_INTERCONN_MUX_SEL_SFT                25
+#define ETDM_OUT0_INTERCONN_MUX_SEL_MASK_SFT           (0x1 << 25)
+
 #define AFE_IRQ_STATUS_BITS 0x87FFFFFF
 #define AFE_IRQ_CNT_SHIFT 0
 #define AFE_IRQ_CNT_MASK 0x3ffff

-- 
2.56.1

