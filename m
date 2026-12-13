From: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
Date: Sun, 13 Dec 2026 14:04:50 +0530
Subject: [PATCH 06/11] ASoC: mediatek: mt8192: Allow a private regmap
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-aries-audio-v1-6-686258d9d0d8@yahoo.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797150884; l=3748;
 i=venkat.yadlapati@yahoo.com; s=20261023; h=from:subject:message-id;
 bh=b3akyuJ1nSinxKNLHERpsA3EmTH5QpHTEWLwWfuepkE=;
 b=RaYnkIFXWfm+ER1W4hjUR/g4/AtvnQnTGgjmKXOPPpRCXvieXcfcWkKq8AqLahsQqtaT5qBM1
 wF7KxOAjBP2DUG5J4olPh7P8uEKuzxZ06IWS4PBmbEn3FBcIn6wbe2b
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
instead.

Signed-off-by: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
---
 sound/soc/mediatek/mt8192/mt8192-afe-common.h |  2 ++
 sound/soc/mediatek/mt8192/mt8192-afe-pcm.c    | 42 ++++++++++++++++++++++-----
 2 files changed, 37 insertions(+), 7 deletions(-)

diff --git a/sound/soc/mediatek/mt8192/mt8192-afe-common.h b/sound/soc/mediatek/mt8192/mt8192-afe-common.h
index cb22de200276..c9ef63e25d16 100644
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
index ca955a02005b..042499929322 100644
--- a/sound/soc/mediatek/mt8192/mt8192-afe-pcm.c
+++ b/sound/soc/mediatek/mt8192/mt8192-afe-pcm.c
@@ -2168,6 +2168,11 @@ static const struct mt8192_afe_data mt8192_afe_data = {
 	.has_infra_dcm = true,
 };
 
+static void mt8192_afe_iounmap(void *base)
+{
+	iounmap(base);
+}
+
 static int mt8192_afe_pcm_dev_probe(struct platform_device *pdev)
 {
 	struct mtk_base_afe *afe;
@@ -2227,14 +2232,37 @@ static int mt8192_afe_pcm_dev_probe(struct platform_device *pdev)
 	regmap_config.max_register = afe_priv->data->max_register;
 	regmap_config.num_reg_defaults_raw = afe_priv->data->max_register;
 
-	afe->regmap = syscon_node_to_regmap(dev->parent->of_node);
-	if (IS_ERR(afe->regmap))
-		return dev_err_probe(dev, PTR_ERR(afe->regmap),
-				     "could not get regmap from parent");
+	if (afe_priv->data->own_regmap) {
+		/*
+		 * The audsys clock gates live in this register space and are
+		 * written through the syscon regmap of the parent. Keep our
+		 * cache out of that regmap: in cache only mode it would
+		 * swallow the gate writes done while resuming.
+		 */
+		afe->base_addr = of_iomap(dev->parent->of_node, 0);
+		if (!afe->base_addr)
+			return dev_err_probe(dev, -ENOMEM, "could not map registers\n");
+
+		ret = devm_add_action_or_reset(dev, mt8192_afe_iounmap,
+					       afe->base_addr);
+		if (ret)
+			return ret;
 
-	ret = regmap_attach_dev(dev, afe->regmap, &regmap_config);
-	if (ret)
-		return dev_err_probe(dev, ret, "regmap_attach_dev fail\n");
+		afe->regmap = devm_regmap_init_mmio(dev, afe->base_addr,
+						    &regmap_config);
+		if (IS_ERR(afe->regmap))
+			return dev_err_probe(dev, PTR_ERR(afe->regmap),
+					     "regmap init fail\n");
+	} else {
+		afe->regmap = syscon_node_to_regmap(dev->parent->of_node);
+		if (IS_ERR(afe->regmap))
+			return dev_err_probe(dev, PTR_ERR(afe->regmap),
+					     "could not get regmap from parent");
+
+		ret = regmap_attach_dev(dev, afe->regmap, &regmap_config);
+		if (ret)
+			return dev_err_probe(dev, ret, "regmap_attach_dev fail\n");
+	}
 
 	/* enable clock for regcache get default value from hw */
 	afe_priv->pm_runtime_bypass_reg_ctl = true;

-- 
2.56.1

