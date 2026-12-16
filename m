From: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
Date: Thu, 17 Dec 2026 02:30:21 +0530
Subject: [PATCH v3 12/16] ASoC: mediatek: mt8192: Add MT6983
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261217-aries-audio-v3-12-d756b6ec56c3@yahoo.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797454810; l=14298;
 i=venkat.yadlapati@yahoo.com; s=20261023; h=from:subject:message-id;
 bh=XqjZqtI1sc4/FgPxMszQgszsQPzS3ghYTSZRUkFRiPU=;
 b=Bx6lLzpqG7unEJCHmmd64aT/M348+gwlfdnJ463nGd4DtijvTb+deqepyC7qx8xiaDps/8e/+
 62MA7UKh1AvAGfITGWGc/1ocClAKnnd22tdBfMzq9DfUHJmibDKYC+1
X-Developer-Key: i=venkat.yadlapati@yahoo.com; a=ed25519;
 pk=e8KStCtEMvUP1Se/riB/KVnDAQFEVR2Dw2PcuA8/eME=
X-Endpoint-Received: by B4 Relay for venkat.yadlapati@yahoo.com/20261023 with auth_id=1303
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add the AFE of the MT6983 (Dimensity 9000), with its own regmap and its
enhanced TDM output.

The ADDA uplink of the MT6983 takes the MTKAIF v4 receiver rather than
the MT8192 one: configure it for protocol 3, 48 kHz and four channels,
and don't sync on the second data line, which boards may not connect.

DDR capture doesn't work yet on this SoC: give VUL12 its buffer from the
audio SRAM when the board provides one.

Signed-off-by: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
---
 sound/soc/mediatek/mt8192/mt8192-afe-common.h |   6 ++
 sound/soc/mediatek/mt8192/mt8192-afe-pcm.c    | 116 ++++++++++++++++++++++++++
 sound/soc/mediatek/mt8192/mt8192-dai-adda.c   |  79 ++++++++++++++----
 sound/soc/mediatek/mt8192/mt8192-reg.h        |   4 +
 4 files changed, 191 insertions(+), 14 deletions(-)

diff --git a/sound/soc/mediatek/mt8192/mt8192-afe-common.h b/sound/soc/mediatek/mt8192/mt8192-afe-common.h
index 8e045f0f0565..63e9bd821884 100644
--- a/sound/soc/mediatek/mt8192/mt8192-afe-common.h
+++ b/sound/soc/mediatek/mt8192/mt8192-afe-common.h
@@ -135,7 +135,9 @@ struct clk;
  * @has_audiosys_reset: the AFE has an "audiosys" reset
  * @has_infra_dcm: the bus DCM of the AFE is controlled in infracfg
  * @has_etdm: the AFE has the enhanced TDM interfaces (MT6983)
+ * @mtkaif_v4: the ADDA uplink takes the MTKAIF v4 receiver (MT6983)
  * @own_regmap: the AFE has its own MMIO regmap, not the one of its parent
+ * @vul12_sram: VUL12 captures into the audio SRAM given by "sram" (MT6983)
  */
 struct mt8192_afe_data {
 	unsigned int memif_enable_reg;
@@ -143,7 +145,9 @@ struct mt8192_afe_data {
 	bool has_audiosys_reset;
 	bool has_infra_dcm;
 	bool has_etdm;
+	bool mtkaif_v4;
 	bool own_regmap;
+	bool vul12_sram;
 };
 
 struct mt8192_afe_private {
@@ -166,6 +170,8 @@ struct mt8192_afe_private {
 	int mtkaif_phase_cycle[4];
 	int mtkaif_calibration_num_phase;
 	int mtkaif_dmic;
+	/* users of the MTKAIF v4 receiver, under the DAPM mutex */
+	int mtkaif_v4_users;
 	int mtkaif_dmic_ch34;
 	int mtkaif_adda6_only;
 
diff --git a/sound/soc/mediatek/mt8192/mt8192-afe-pcm.c b/sound/soc/mediatek/mt8192/mt8192-afe-pcm.c
index 89b6403311a6..f6f5c315b1f6 100644
--- a/sound/soc/mediatek/mt8192/mt8192-afe-pcm.c
+++ b/sound/soc/mediatek/mt8192/mt8192-afe-pcm.c
@@ -8,14 +8,17 @@
 
 #include <linux/delay.h>
 #include <linux/dma-mapping.h>
+#include <linux/genalloc.h>
 #include <linux/module.h>
 #include <linux/mfd/syscon.h>
 #include <linux/of.h>
 #include <linux/of_address.h>
+#include <linux/of_platform.h>
 #include <linux/of_reserved_mem.h>
 #include <linux/pm_runtime.h>
 #include <linux/property.h>
 #include <linux/reset.h>
+#include <linux/sizes.h>
 #include <sound/soc.h>
 
 #include "../common/mtk-afe-fe-dai.h"
@@ -1984,6 +1987,9 @@ static bool mt8192_is_volatile_reg(struct device *dev, unsigned int reg)
 	case AFE_APLL1_TUNER_CFG:	/* [20:31] is monitor */
 	case AFE_APLL2_TUNER_CFG:	/* [20:31] is monitor */
 	case AFE_DAC_CON0:
+	case AFE_AGENT_ON:
+	case AFE_AGENT_ON_SET:
+	case AFE_AGENT_ON_CLR:
 	case AFE_IRQ_MCU_CON0:
 	case AFE_IRQ_MCU_EN:
 		return true;
@@ -2201,6 +2207,15 @@ static int mt8192_afe_component_resume(struct snd_soc_component *component)
 	return 0;
 }
 
+static const struct mt8192_afe_data mt6983_afe_data = {
+	.memif_enable_reg = AFE_AGENT_ON,
+	.max_register = AFE_AGENT_ON_CLR,
+	.has_etdm = true,
+	.mtkaif_v4 = true,
+	.own_regmap = true,
+	.vul12_sram = true,
+};
+
 static const struct mt8192_afe_data mt8192_afe_data = {
 	.memif_enable_reg = AFE_DAC_CON0,
 	.max_register = AFE_MAX_REGISTER,
@@ -2208,6 +2223,94 @@ static const struct mt8192_afe_data mt8192_afe_data = {
 	.has_infra_dcm = true,
 };
 
+#define MT6983_VUL12_SRAM_BYTES	SZ_32K
+
+/*
+ * The capture buffer comes from the SRAM pool for as long as the AFE is
+ * bound: keep the SRAM device bound too.
+ */
+static int mt6983_afe_link_sram(struct device *dev)
+{
+	struct platform_device *sram_pdev;
+	struct device_node *np;
+	struct device_link *link;
+
+	np = of_parse_phandle(dev->of_node, "sram", 0);
+	if (!np)
+		return -EINVAL;
+
+	/* A pool in a partition of the SRAM node belongs to the SRAM device */
+	sram_pdev = of_find_device_by_node(np);
+	if (!sram_pdev) {
+		struct device_node *parent = of_get_parent(np);
+
+		sram_pdev = of_find_device_by_node(parent);
+		of_node_put(parent);
+	}
+	of_node_put(np);
+	if (!sram_pdev)
+		return -EPROBE_DEFER;
+
+	link = device_link_add(dev, &sram_pdev->dev, DL_FLAG_AUTOREMOVE_CONSUMER);
+	put_device(&sram_pdev->dev);
+	if (!link)
+		return dev_err_probe(dev, -EINVAL, "Couldn't link to the SRAM\n");
+
+	if (!of_gen_pool_get(dev->of_node, "sram", 0))
+		return -EPROBE_DEFER;
+
+	return 0;
+}
+
+static int mt6983_afe_pcm_new(struct snd_soc_component *component,
+			      struct snd_soc_pcm_runtime *rtd)
+{
+	struct mtk_base_afe *afe = snd_soc_component_get_drvdata(component);
+	struct snd_pcm_substream *capture = rtd->pcm->streams[SNDRV_PCM_STREAM_CAPTURE].substream;
+	int ret;
+
+	if (!capture || snd_soc_rtd_to_cpu(rtd, 0)->id != MT8192_MEMIF_VUL12)
+		return mtk_afe_pcm_new(component, rtd);
+
+	/*
+	 * VUL12 needs audio SRAM until DDR capture is available. Use a fixed
+	 * buffer so that it can't be reallocated, and refuse the DDR fallback
+	 * of the SRAM allocator, which the memory interface can't use.
+	 */
+	ret = snd_pcm_set_fixed_buffer(capture, SNDRV_DMA_TYPE_DEV_IRAM, afe->dev,
+				       MT6983_VUL12_SRAM_BYTES);
+	if (ret)
+		return ret;
+
+	if (capture->dma_buffer.dev.type != SNDRV_DMA_TYPE_DEV_IRAM) {
+		dev_err(afe->dev, "No audio SRAM for the VUL12 buffer\n");
+		return -ENOMEM;
+	}
+
+	return 0;
+}
+
+/*
+ * The common hw_params only clears the bytes in use, but mmap() exposes the
+ * whole pages of the SRAM buffer, which other SRAM users may have written.
+ */
+static int mt6983_afe_hw_params(struct snd_soc_component *component,
+				struct snd_pcm_substream *substream,
+				struct snd_pcm_hw_params *params)
+{
+	struct snd_soc_pcm_runtime *rtd = snd_soc_substream_to_rtd(substream);
+	struct snd_dma_buffer *dmab = snd_pcm_get_dma_buf(substream);
+
+	/* A back end shares the buffer of a front end, which may be running */
+	if (rtd->dai_link->no_pcm)
+		return 0;
+
+	if (dmab && dmab->dev.type == SNDRV_DMA_TYPE_DEV_IRAM)
+		memset_io((void __force __iomem *)dmab->area, 0, dmab->bytes);
+
+	return 0;
+}
+
 static int mt8192_afe_pcm_dev_probe(struct platform_device *pdev)
 {
 	struct mtk_base_afe *afe;
@@ -2238,6 +2341,13 @@ static int mt8192_afe_pcm_dev_probe(struct platform_device *pdev)
 
 	afe->dev = dev;
 
+	/* Check the SRAM pool before any hardware set up, as it may defer */
+	if (afe_priv->data->vul12_sram && of_property_present(dev->of_node, "sram")) {
+		ret = mt6983_afe_link_sram(dev);
+		if (ret)
+			return ret;
+	}
+
 	ret = devm_of_reserved_mem_device_init(dev);
 	if (ret) {
 		dev_info(dev, "no reserved memory found, pre-allocating buffers instead\n");
@@ -2409,6 +2519,11 @@ static int mt8192_afe_pcm_dev_probe(struct platform_device *pdev)
 	platform->suspend = mtk_afe_suspend;
 	platform->resume = mt8192_afe_component_resume;
 
+	if (afe_priv->data->vul12_sram && of_property_present(dev->of_node, "sram")) {
+		platform->pcm_new = mt6983_afe_pcm_new;
+		platform->hw_params = mt6983_afe_hw_params;
+	}
+
 	/* register platform */
 	ret = devm_snd_soc_register_component(dev,
 					      platform,
@@ -2427,6 +2542,7 @@ static void mt8192_afe_pcm_dev_remove(struct platform_device *pdev)
 }
 
 static const struct of_device_id mt8192_afe_pcm_dt_match[] = {
+	{ .compatible = "mediatek,mt6983-audio", .data = &mt6983_afe_data },
 	{ .compatible = "mediatek,mt8192-audio", .data = &mt8192_afe_data },
 	{},
 };
diff --git a/sound/soc/mediatek/mt8192/mt8192-dai-adda.c b/sound/soc/mediatek/mt8192/mt8192-dai-adda.c
index d4074e9142b5..e85026701ed0 100644
--- a/sound/soc/mediatek/mt8192/mt8192-dai-adda.c
+++ b/sound/soc/mediatek/mt8192/mt8192-dai-adda.c
@@ -38,6 +38,14 @@ enum {
 
 #define SDM_AUTO_RESET_THRESHOLD 0x190000
 
+#define MT6983_AFE_ADDA_MTKAIFV4_RX_CFG0		0x07c4
+#define MT6983_MTKAIF_RX_ADDA_EN			BIT(9)
+#define MT6983_MTKAIF_RX_PROTOCOL3		BIT(11)
+#define MT6983_MTKAIF_RX_48KHZ			(5 << 4)
+#define MT6983_MTKAIF_RX_FOUR_CHANNELS		BIT(1)
+#define MT6983_MTKAIF_RX_EN			BIT(0)
+#define MT6983_MTKAIF_MISO1_SYNC_DISABLE		BIT(15)
+
 /* dai component */
 static const struct snd_kcontrol_new mtk_adda_dl_ch1_mix[] = {
 	SOC_DAPM_SINGLE_AUTODISABLE("DL1_CH1", AFE_CONN3, I_DL1_CH1, 1, 0),
@@ -226,8 +234,8 @@ static int mtk_adda_ul_event(struct snd_soc_dapm_widget *w,
 		if (ret)
 			return ret;
 
-		/* update setting to dmic */
-		if (mtkaif_dmic) {
+		/* update setting to dmic, the MTKAIF v4 receiver has no such mode */
+		if (mtkaif_dmic && !afe_priv->data->mtkaif_v4) {
 			/* mtkaif_rxif_data_mode = 1, dmic */
 			regmap_update_bits(afe->regmap, AFE_ADDA_MTKAIF_RX_CFG0,
 					   0x1, 0x1);
@@ -271,8 +279,8 @@ static int mtk_adda_ch34_ul_event(struct snd_soc_dapm_widget *w,
 		if (ret)
 			return ret;
 
-		/* update setting to dmic */
-		if (mtkaif_dmic) {
+		/* update setting to dmic, the MTKAIF v4 receiver has no such mode */
+		if (mtkaif_dmic && !afe_priv->data->mtkaif_v4) {
 			/* mtkaif_rxif_data_mode = 1, dmic */
 			regmap_update_bits(afe->regmap,
 					   AFE_ADDA6_MTKAIF_RX_CFG0,
@@ -330,6 +338,8 @@ static int mtk_adda_pad_top_event(struct snd_soc_dapm_widget *w,
 
 	switch (event) {
 	case SND_SOC_DAPM_PRE_PMU:
+		if (afe_priv->data->mtkaif_v4)
+			return regmap_write(afe->regmap, AFE_AUD_PAD_TOP, 0xb8);
 		if (afe_priv->mtkaif_protocol == MTKAIF_PROTOCOL_2_CLK_P2)
 			regmap_write(afe->regmap, AFE_AUD_PAD_TOP, 0x38);
 		else
@@ -352,6 +362,36 @@ static int mtk_adda_mtkaif_cfg_event(struct snd_soc_dapm_widget *w,
 	int delay_data;
 	int delay_cycle;
 
+	/*
+	 * Both MTKAIF config widgets share the single MTKAIF v4 receiver, which
+	 * runs while either of them is in use.
+	 */
+	if (afe_priv->data->mtkaif_v4) {
+		unsigned int rx = MT6983_MTKAIF_RX_ADDA_EN | MT6983_MTKAIF_RX_PROTOCOL3 |
+				  MT6983_MTKAIF_RX_48KHZ | MT6983_MTKAIF_RX_FOUR_CHANNELS |
+				  MT6983_MTKAIF_RX_EN;
+		int ret;
+
+		switch (event) {
+		case SND_SOC_DAPM_PRE_PMU:
+			if (afe_priv->mtkaif_v4_users++)
+				return 0;
+			/* Only the first data line is used: don't sync on the second */
+			ret = regmap_set_bits(afe->regmap, AFE_ADDA_MTKAIF_SYNCWORD_CFG,
+					      MT6983_MTKAIF_MISO1_SYNC_DISABLE);
+			if (ret)
+				return ret;
+			return regmap_write(afe->regmap, MT6983_AFE_ADDA_MTKAIFV4_RX_CFG0, rx);
+		case SND_SOC_DAPM_POST_PMD:
+			if (--afe_priv->mtkaif_v4_users)
+				return 0;
+			return regmap_clear_bits(afe->regmap, MT6983_AFE_ADDA_MTKAIFV4_RX_CFG0,
+						 MT6983_MTKAIF_RX_EN);
+		default:
+			return 0;
+		}
+	}
+
 	switch (event) {
 	case SND_SOC_DAPM_PRE_PMU:
 		if (afe_priv->mtkaif_protocol == MTKAIF_PROTOCOL_2_CLK_P2) {
@@ -896,11 +936,11 @@ static const struct snd_soc_dapm_widget mtk_dai_adda_widgets[] = {
 	SND_SOC_DAPM_SUPPLY_S("ADDA_MTKAIF_CFG", SUPPLY_SEQ_ADDA_MTKAIF_CFG,
 			      SND_SOC_NOPM, 0, 0,
 			      mtk_adda_mtkaif_cfg_event,
-			      SND_SOC_DAPM_PRE_PMU),
+			      SND_SOC_DAPM_PRE_PMU | SND_SOC_DAPM_POST_PMD),
 	SND_SOC_DAPM_SUPPLY_S("ADDA6_MTKAIF_CFG", SUPPLY_SEQ_ADDA6_MTKAIF_CFG,
 			      SND_SOC_NOPM, 0, 0,
 			      mtk_adda_mtkaif_cfg_event,
-			      SND_SOC_DAPM_PRE_PMU),
+			      SND_SOC_DAPM_PRE_PMU | SND_SOC_DAPM_POST_PMD),
 
 	SND_SOC_DAPM_SUPPLY_S("AP_DMIC_EN", SUPPLY_SEQ_ADDA_AP_DMIC,
 			      AFE_ADDA_UL_SRC_CON0,
@@ -1084,9 +1124,18 @@ static int mtk_dai_adda_hw_params(struct snd_pcm_substream *substream,
 				  struct snd_soc_dai *dai)
 {
 	struct mtk_base_afe *afe = snd_soc_dai_get_drvdata(dai);
+	struct mt8192_afe_private *afe_priv = afe->platform_priv;
 	unsigned int rate = params_rate(params);
 	int id = dai->id;
 
+	/* The MTKAIF v4 receiver is set up for 48 kHz */
+	if (substream->stream == SNDRV_PCM_STREAM_CAPTURE &&
+	    (id == MT8192_DAI_ADDA || id == MT8192_DAI_ADDA_CH34) &&
+	    afe_priv->data->mtkaif_v4 && rate != 48000) {
+		dev_err(afe->dev, "Unsupported MTKAIF v4 capture rate %u\n", rate);
+		return -EINVAL;
+	}
+
 	if (substream->stream == SNDRV_PCM_STREAM_PLAYBACK) {
 		unsigned int dl_src2_con0 = 0;
 		unsigned int dl_src2_con1 = 0;
@@ -1217,10 +1266,11 @@ static int mtk_dai_adda_hw_params(struct snd_pcm_substream *substream,
 					   0x0 << 0);
 
 			/* mtkaif_rxif_data_mode = 0, amic */
-			regmap_update_bits(afe->regmap,
-					   AFE_ADDA_MTKAIF_RX_CFG0,
-					   0x1 << 0,
-					   0x0 << 0);
+			if (!afe_priv->data->mtkaif_v4)
+				regmap_update_bits(afe->regmap,
+						   AFE_ADDA_MTKAIF_RX_CFG0,
+						   0x1 << 0,
+						   0x0 << 0);
 			break;
 		case MT8192_DAI_ADDA_CH34:
 		case MT8192_DAI_AP_DMIC_CH34:
@@ -1246,10 +1296,11 @@ static int mtk_dai_adda_hw_params(struct snd_pcm_substream *substream,
 					   0x0 << 0);
 
 			/* mtkaif_rxif_data_mode = 0, amic */
-			regmap_update_bits(afe->regmap,
-					   AFE_ADDA6_MTKAIF_RX_CFG0,
-					   0x1 << 0,
-					   0x0 << 0);
+			if (!afe_priv->data->mtkaif_v4)
+				regmap_update_bits(afe->regmap,
+						   AFE_ADDA6_MTKAIF_RX_CFG0,
+						   0x1 << 0,
+						   0x0 << 0);
 			break;
 		default:
 			break;
diff --git a/sound/soc/mediatek/mt8192/mt8192-reg.h b/sound/soc/mediatek/mt8192/mt8192-reg.h
index ff0b78296da9..ac57b6b4cd3d 100644
--- a/sound/soc/mediatek/mt8192/mt8192-reg.h
+++ b/sound/soc/mediatek/mt8192/mt8192-reg.h
@@ -3127,6 +3127,10 @@ enum {
 #define AFE_MAX_REGISTER AFE_SECURE_MASK_TINY_CONN7
 
 /* MT6983 */
+#define AFE_AGENT_ON                                   0x1b00
+#define AFE_AGENT_ON_SET                               0x1b04
+#define AFE_AGENT_ON_CLR                               0x1b08
+
 #define AFE_CONN62                                     0x1410
 #define AFE_CONN63                                     0x1414
 #define AFE_CONN64                                     0x1418

-- 
2.56.1

