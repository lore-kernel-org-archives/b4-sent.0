From: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
Date: Sun, 13 Dec 2026 14:04:52 +0530
Subject: [PATCH 08/11] ASoC: mediatek: mt8192: Add MT6983
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-aries-audio-v1-8-686258d9d0d8@yahoo.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797150884; l=8559;
 i=venkat.yadlapati@yahoo.com; s=20261023; h=from:subject:message-id;
 bh=7R1l59nyFTYZt42Jg0+7Fq1DAIlOPhW60/gvd2lJGQQ=;
 b=HjXuo+vnRp7oeBmaDq5wT0H8xSV1F6IjUhLPpxXVMgTUPQWxfkinBJCfGmeSGdmyTbcsur3AV
 wvEAi/82U+wA4fY6TRuil4DuREGhaZ4yZw2RAzxUGtSbIlmfxMs/sOL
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
 sound/soc/mediatek/mt8192/mt8192-afe-common.h |  2 ++
 sound/soc/mediatek/mt8192/mt8192-afe-pcm.c    | 44 ++++++++++++++++++++++++++-
 sound/soc/mediatek/mt8192/mt8192-dai-adda.c   | 34 +++++++++++++++++++++
 sound/soc/mediatek/mt8192/mt8192-reg.h        |  4 +++
 4 files changed, 83 insertions(+), 1 deletion(-)

diff --git a/sound/soc/mediatek/mt8192/mt8192-afe-common.h b/sound/soc/mediatek/mt8192/mt8192-afe-common.h
index 5d1fdba2f776..5ba28048bee7 100644
--- a/sound/soc/mediatek/mt8192/mt8192-afe-common.h
+++ b/sound/soc/mediatek/mt8192/mt8192-afe-common.h
@@ -135,6 +135,7 @@ struct clk;
  * @has_audiosys_reset: the AFE has an "audiosys" reset
  * @has_infra_dcm: the bus DCM of the AFE is controlled in infracfg
  * @has_etdm: the AFE has the enhanced TDM interfaces (MT6983)
+ * @mtkaif_v4: the ADDA uplink takes the MTKAIF v4 receiver (MT6983)
  * @own_regmap: the AFE has its own MMIO regmap, not the one of its parent
  */
 struct mt8192_afe_data {
@@ -143,6 +144,7 @@ struct mt8192_afe_data {
 	bool has_audiosys_reset;
 	bool has_infra_dcm;
 	bool has_etdm;
+	bool mtkaif_v4;
 	bool own_regmap;
 };
 
diff --git a/sound/soc/mediatek/mt8192/mt8192-afe-pcm.c b/sound/soc/mediatek/mt8192/mt8192-afe-pcm.c
index 98805beeae74..08f9d1e03fda 100644
--- a/sound/soc/mediatek/mt8192/mt8192-afe-pcm.c
+++ b/sound/soc/mediatek/mt8192/mt8192-afe-pcm.c
@@ -8,6 +8,7 @@
 
 #include <linux/delay.h>
 #include <linux/dma-mapping.h>
+#include <linux/genalloc.h>
 #include <linux/module.h>
 #include <linux/mfd/syscon.h>
 #include <linux/of.h>
@@ -16,6 +17,7 @@
 #include <linux/pm_runtime.h>
 #include <linux/property.h>
 #include <linux/reset.h>
+#include <linux/sizes.h>
 #include <sound/soc.h>
 
 #include "../common/mtk-afe-fe-dai.h"
@@ -1984,6 +1986,9 @@ static bool mt8192_is_volatile_reg(struct device *dev, unsigned int reg)
 	case AFE_APLL1_TUNER_CFG:	/* [20:31] is monitor */
 	case AFE_APLL2_TUNER_CFG:	/* [20:31] is monitor */
 	case AFE_DAC_CON0:
+	case AFE_AGENT_ON:
+	case AFE_AGENT_ON_SET:
+	case AFE_AGENT_ON_CLR:
 	case AFE_IRQ_MCU_CON0:
 	case AFE_IRQ_MCU_EN:
 		return true;
@@ -2161,6 +2166,14 @@ static const dai_register_cb dai_register_cbs[] = {
 	mt8192_dai_memif_register,
 };
 
+static const struct mt8192_afe_data mt6983_afe_data = {
+	.memif_enable_reg = AFE_AGENT_ON,
+	.max_register = AFE_AGENT_ON_CLR,
+	.has_etdm = true,
+	.mtkaif_v4 = true,
+	.own_regmap = true,
+};
+
 static const struct mt8192_afe_data mt8192_afe_data = {
 	.memif_enable_reg = AFE_DAC_CON0,
 	.max_register = AFE_MAX_REGISTER,
@@ -2173,11 +2186,26 @@ static void mt8192_afe_iounmap(void *base)
 	iounmap(base);
 }
 
+static int mt6983_afe_pcm_new(struct snd_soc_component *component,
+			      struct snd_soc_pcm_runtime *rtd)
+{
+	struct mtk_base_afe *afe = snd_soc_component_get_drvdata(component);
+	struct snd_pcm_substream *capture = rtd->pcm->streams[SNDRV_PCM_STREAM_CAPTURE].substream;
+
+	/* VUL12 needs audio SRAM until DDR capture is available. */
+	if (capture && snd_soc_rtd_to_cpu(rtd, 0)->id == MT8192_MEMIF_VUL12)
+		return snd_pcm_set_managed_buffer(capture, SNDRV_DMA_TYPE_DEV_IRAM,
+						  afe->dev, SZ_32K, SZ_64K);
+
+	return mtk_afe_pcm_new(component, rtd);
+}
+
 static int mt8192_afe_pcm_dev_probe(struct platform_device *pdev)
 {
 	struct mtk_base_afe *afe;
 	struct mt8192_afe_private *afe_priv;
 	struct mtk_base_memif_data *memifs;
+	const struct snd_soc_component_driver *platform = &mtk_afe_pcm_platform;
 	struct regmap_config regmap_config;
 	struct device *dev = &pdev->dev;
 	struct reset_control *rstc;
@@ -2357,9 +2385,22 @@ static int mt8192_afe_pcm_dev_probe(struct platform_device *pdev)
 	afe->runtime_resume = mt8192_afe_runtime_resume;
 	afe->runtime_suspend = mt8192_afe_runtime_suspend;
 
+	if (afe_priv->data->has_etdm && of_property_present(dev->of_node, "iram")) {
+		struct snd_soc_component_driver *iram_platform;
+
+		if (!of_gen_pool_get(dev->of_node, "iram", 0))
+			return -EPROBE_DEFER;
+
+		iram_platform = devm_kmemdup(dev, platform, sizeof(*platform), GFP_KERNEL);
+		if (!iram_platform)
+			return -ENOMEM;
+		iram_platform->pcm_new = mt6983_afe_pcm_new;
+		platform = iram_platform;
+	}
+
 	/* register platform */
 	ret = devm_snd_soc_register_component(dev,
-					      &mtk_afe_pcm_platform,
+					      platform,
 					      afe->dai_drivers,
 					      afe->num_dai_drivers);
 	if (ret)
@@ -2381,6 +2422,7 @@ static void mt8192_afe_pcm_dev_remove(struct platform_device *pdev)
 }
 
 static const struct of_device_id mt8192_afe_pcm_dt_match[] = {
+	{ .compatible = "mediatek,mt6983-audio", .data = &mt6983_afe_data },
 	{ .compatible = "mediatek,mt8192-audio", .data = &mt8192_afe_data },
 	{},
 };
diff --git a/sound/soc/mediatek/mt8192/mt8192-dai-adda.c b/sound/soc/mediatek/mt8192/mt8192-dai-adda.c
index d4074e9142b5..12dd531eb99a 100644
--- a/sound/soc/mediatek/mt8192/mt8192-dai-adda.c
+++ b/sound/soc/mediatek/mt8192/mt8192-dai-adda.c
@@ -38,6 +38,15 @@ enum {
 
 #define SDM_AUTO_RESET_THRESHOLD 0x190000
 
+#define MT6983_AFE_ADDA_MTKAIFV4_RX_CFG0		0x07c4
+#define MT6983_AFE_ADDA_MTKAIF_SYNCWORD_CFG	0x0e14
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
@@ -220,6 +229,14 @@ static int mtk_adda_ul_event(struct snd_soc_dapm_widget *w,
 	int mtkaif_dmic = afe_priv->mtkaif_dmic;
 	int ret;
 
+	if (afe_priv->data->mtkaif_v4) {
+		if (event == SND_SOC_DAPM_POST_PMD)
+			return regmap_clear_bits(afe->regmap,
+						 MT6983_AFE_ADDA_MTKAIFV4_RX_CFG0,
+						 MT6983_MTKAIF_RX_EN);
+		return 0;
+	}
+
 	switch (event) {
 	case SND_SOC_DAPM_PRE_PMU:
 		ret = mt8192_afe_gpio_request(afe->dev, true, MT8192_DAI_ADDA, 1);
@@ -330,6 +347,8 @@ static int mtk_adda_pad_top_event(struct snd_soc_dapm_widget *w,
 
 	switch (event) {
 	case SND_SOC_DAPM_PRE_PMU:
+		if (afe_priv->data->mtkaif_v4)
+			return regmap_write(afe->regmap, AFE_AUD_PAD_TOP, 0xb8);
 		if (afe_priv->mtkaif_protocol == MTKAIF_PROTOCOL_2_CLK_P2)
 			regmap_write(afe->regmap, AFE_AUD_PAD_TOP, 0x38);
 		else
@@ -352,6 +371,21 @@ static int mtk_adda_mtkaif_cfg_event(struct snd_soc_dapm_widget *w,
 	int delay_data;
 	int delay_cycle;
 
+	if (event == SND_SOC_DAPM_PRE_PMU &&
+	    afe_priv->data->mtkaif_v4) {
+		unsigned int rx = MT6983_MTKAIF_RX_ADDA_EN | MT6983_MTKAIF_RX_PROTOCOL3 |
+				  MT6983_MTKAIF_RX_48KHZ | MT6983_MTKAIF_RX_FOUR_CHANNELS |
+				  MT6983_MTKAIF_RX_EN;
+		int ret;
+
+		/* Only the first MTKAIF data line is used: don't sync on the second */
+		ret = regmap_set_bits(afe->regmap, MT6983_AFE_ADDA_MTKAIF_SYNCWORD_CFG,
+				      MT6983_MTKAIF_MISO1_SYNC_DISABLE);
+		if (ret)
+			return ret;
+		return regmap_write(afe->regmap, MT6983_AFE_ADDA_MTKAIFV4_RX_CFG0, rx);
+	}
+
 	switch (event) {
 	case SND_SOC_DAPM_PRE_PMU:
 		if (afe_priv->mtkaif_protocol == MTKAIF_PROTOCOL_2_CLK_P2) {
diff --git a/sound/soc/mediatek/mt8192/mt8192-reg.h b/sound/soc/mediatek/mt8192/mt8192-reg.h
index f01fcbb4fd7e..56ffd5cfe065 100644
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

