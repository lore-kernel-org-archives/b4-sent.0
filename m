From: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
Date: Thu, 17 Dec 2026 02:30:19 +0530
Subject: [PATCH v3 10/16] ASoC: mediatek: mt8192: Allow a private regmap
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261217-aries-audio-v3-10-d756b6ec56c3@yahoo.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797454810; l=4614;
 i=venkat.yadlapati@yahoo.com; s=20261023; h=from:subject:message-id;
 bh=f/60jtOuDU4B+e8tBTitC+VuMY1Fc9woNAXb23yihlI=;
 b=d5utrL+QeWwE6VEY6cm6VKKT/aJ/gldKunvoNG2HHlxhNaUcIoMjz3zrPomTAyrwZac1G9Ci5
 1XpA5o1+G3yBVHju8DwZSM1X6Kl/7Tnh7yYYAy8gWYtrxMhHn1kbioS
X-Developer-Key: i=venkat.yadlapati@yahoo.com; a=ed25519;
 pk=e8KStCtEMvUP1Se/riB/KVnDAQFEVR2Dw2PcuA8/eME=
X-Endpoint-Received: by B4 Relay for venkat.yadlapati@yahoo.com/20261023 with auth_id=1303
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The AFE shares the syscon regmap of its parent audsys node, and attaches
its register cache to it. On MT6983 the audsys clock gates live in the
same register space and are written through that regmap: with the cache
in cache only mode while the AFE is suspended, the gate writes done
while resuming are swallowed.

Allow the AFE to map the registers and create its own MMIO regmap
instead, once its clocks and power domain are on, since creating it
reads the registers. The AUDIO_TOP_CON registers are updated by the
clock gates too, and aren't cached: go on writing them through the
syscon regmap, whose lock the clock gates take as well.

Signed-off-by: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
---
 sound/soc/mediatek/mt8192/mt8192-afe-common.h |  2 ++
 sound/soc/mediatek/mt8192/mt8192-afe-pcm.c    | 37 ++++++++++++++++++++++-----
 sound/soc/mediatek/mt8192/mt8192-dai-tdm.c    |  2 +-
 3 files changed, 34 insertions(+), 7 deletions(-)

diff --git a/sound/soc/mediatek/mt8192/mt8192-afe-common.h b/sound/soc/mediatek/mt8192/mt8192-afe-common.h
index 8c08ac6a6cab..6ccb739d7f28 100644
--- a/sound/soc/mediatek/mt8192/mt8192-afe-common.h
+++ b/sound/soc/mediatek/mt8192/mt8192-afe-common.h
@@ -133,12 +133,14 @@ struct clk;
  * @max_register: highest AFE register
  * @has_audiosys_reset: the AFE has an "audiosys" reset
  * @has_infra_dcm: the bus DCM of the AFE is controlled in infracfg
+ * @own_regmap: the AFE has its own MMIO regmap, not the one of its parent
  */
 struct mt8192_afe_data {
 	unsigned int memif_enable_reg;
 	unsigned int max_register;
 	bool has_audiosys_reset;
 	bool has_infra_dcm;
+	bool own_regmap;
 };
 
 struct mt8192_afe_private {
diff --git a/sound/soc/mediatek/mt8192/mt8192-afe-pcm.c b/sound/soc/mediatek/mt8192/mt8192-afe-pcm.c
index 40656725cdcc..46afaf29c5e2 100644
--- a/sound/soc/mediatek/mt8192/mt8192-afe-pcm.c
+++ b/sound/soc/mediatek/mt8192/mt8192-afe-pcm.c
@@ -2277,10 +2277,27 @@ static int mt8192_afe_pcm_dev_probe(struct platform_device *pdev)
 	regmap_config.max_register = afe_priv->data->max_register;
 	regmap_config.num_reg_defaults_raw = afe_priv->data->max_register;
 
-	afe->regmap = afe_priv->audsys;
-	ret = regmap_attach_dev(dev, afe->regmap, &regmap_config);
-	if (ret)
-		return dev_err_probe(dev, ret, "regmap_attach_dev fail\n");
+	if (afe_priv->data->own_regmap) {
+		struct resource res;
+
+		/*
+		 * Keep our cache out of the syscon regmap: in cache only mode
+		 * it would swallow the clock gate writes done while resuming.
+		 */
+		ret = of_address_to_resource(dev->parent->of_node, 0, &res);
+		if (ret)
+			return dev_err_probe(dev, ret, "could not get registers\n");
+
+		/* Shared with the syscon, so not requested */
+		afe->base_addr = devm_ioremap(dev, res.start, resource_size(&res));
+		if (!afe->base_addr)
+			return dev_err_probe(dev, -ENOMEM, "could not map registers\n");
+	} else {
+		afe->regmap = afe_priv->audsys;
+		ret = regmap_attach_dev(dev, afe->regmap, &regmap_config);
+		if (ret)
+			return dev_err_probe(dev, ret, "regmap_attach_dev fail\n");
+	}
 
 	/* enable clock for regcache get default value from hw */
 	afe_priv->pm_runtime_bypass_reg_ctl = true;
@@ -2290,12 +2307,20 @@ static int mt8192_afe_pcm_dev_probe(struct platform_device *pdev)
 		return dev_err_probe(dev, ret, "failed to resume device\n");
 	}
 
-	ret = regmap_reinit_cache(afe->regmap, &regmap_config);
+	if (afe_priv->data->own_regmap) {
+		afe->regmap = devm_regmap_init_mmio(dev, afe->base_addr,
+						    &regmap_config);
+		ret = PTR_ERR_OR_ZERO(afe->regmap);
+		if (ret)
+			afe->regmap = NULL;
+	} else {
+		ret = regmap_reinit_cache(afe->regmap, &regmap_config);
+	}
 	pm_runtime_put_sync(dev);
 	afe_priv->pm_runtime_bypass_reg_ctl = false;
 
 	if (ret)
-		return dev_err_probe(dev, ret, "regmap_reinit_cache fail\n");
+		return dev_err_probe(dev, ret, "regmap init fail\n");
 
 	regcache_cache_only(afe->regmap, true);
 	regcache_mark_dirty(afe->regmap);
diff --git a/sound/soc/mediatek/mt8192/mt8192-dai-tdm.c b/sound/soc/mediatek/mt8192/mt8192-dai-tdm.c
index 8867389b2f7f..9a9e8c1137c8 100644
--- a/sound/soc/mediatek/mt8192/mt8192-dai-tdm.c
+++ b/sound/soc/mediatek/mt8192/mt8192-dai-tdm.c
@@ -563,7 +563,7 @@ static int mtk_dai_tdm_hw_params(struct snd_pcm_substream *substream,
 
 	/* set tdm */
 	if (tdm_priv->bck_invert)
-		regmap_update_bits(afe->regmap, AUDIO_TOP_CON3,
+		regmap_update_bits(afe_priv->audsys, AUDIO_TOP_CON3,
 				   BCK_INVERSE_MASK_SFT,
 				   0x1 << BCK_INVERSE_SFT);
 

-- 
2.56.1

