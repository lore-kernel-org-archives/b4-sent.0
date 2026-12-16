From: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
Date: Thu, 17 Dec 2026 02:30:12 +0530
Subject: [PATCH v3 03/16] ASoC: mediatek: mt8192: Restore the AFE registers
 after system sleep
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261217-aries-audio-v3-3-d756b6ec56c3@yahoo.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797454810; l=3722;
 i=venkat.yadlapati@yahoo.com; s=20261023; h=from:subject:message-id;
 bh=2NjBWrP/gagJeHp8Z334GFacPM+oBTDouXd0LFbD+is=;
 b=xbk92WQY5ozZwo/ZmfnmRsw1dt7rZNngkDvuwFvISi1C+e6BMi1KhgYH/Tvz8rvpYMQxF6anA
 Km2zvoQ/IBqBf7yYCfrHwPju1Kp//LoH7XG6iJ8Z4PJu9Szp5nXqJmY
X-Developer-Key: i=venkat.yadlapati@yahoo.com; a=ed25519;
 pk=e8KStCtEMvUP1Se/riB/KVnDAQFEVR2Dw2PcuA8/eME=
X-Endpoint-Received: by B4 Relay for venkat.yadlapati@yahoo.com/20261023 with auth_id=1303
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The AFE only has runtime PM callbacks. When a stream is open across a
system suspend, the device stays runtime active, so its registers are
neither cached nor marked dirty, but its power domain is still turned
off. On resume nothing restores them, and the resumed stream doesn't
move:

  mt8192-audio 1e100000.syscon:audio-controller: hw_ptr or hw_base = 0 err

Use the common mtk_afe_suspend() and mtk_afe_resume() component
callbacks, as mt2701 and mt8173 do: the card calls them after it has
suspended the streams, and they run the runtime PM callbacks, so the
registers go through the register cache. Cards that don't suspend
their streams, like mt8192-mt6359, don't call them and are unaffected.

The end address registers of the memory interfaces are volatile, so the
cache doesn't restore them, and a suspended stream is only prepared
again, not set up with hw_params(). Write the buffer addresses of the
suspended streams back on resume, or the DMA runs past the end of the
buffer.

Fixes: 125ab5d588b0 ("ASoC: mediatek: mt8192: add platform driver")
Signed-off-by: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
---
 sound/soc/mediatek/mt8192/mt8192-afe-pcm.c | 46 +++++++++++++++++++++++++++++-
 1 file changed, 45 insertions(+), 1 deletion(-)

diff --git a/sound/soc/mediatek/mt8192/mt8192-afe-pcm.c b/sound/soc/mediatek/mt8192/mt8192-afe-pcm.c
index c3ff1567bcb6..49daf9e4b844 100644
--- a/sound/soc/mediatek/mt8192/mt8192-afe-pcm.c
+++ b/sound/soc/mediatek/mt8192/mt8192-afe-pcm.c
@@ -2159,10 +2159,48 @@ static const dai_register_cb dai_register_cbs[] = {
 	mt8192_dai_memif_register,
 };
 
+/*
+ * The card suspends the streams first, so the registers only need to go
+ * through the cache, as on a runtime suspend: the AFE stays runtime active
+ * while a stream is open, but its power domain is turned off.
+ */
+static int mt8192_afe_component_resume(struct snd_soc_component *component)
+{
+	struct mtk_base_afe *afe = snd_soc_component_get_drvdata(component);
+	bool suspended = afe->suspended;
+	int i, ret;
+
+	ret = mtk_afe_resume(component);
+	if (ret || !suspended)
+		return ret;
+
+	/*
+	 * The end address registers of the memory interfaces are volatile, and
+	 * a suspended stream is only prepared again: write the buffer addresses
+	 * of the suspended streams back.
+	 */
+	for (i = 0; i < afe->memif_size; i++) {
+		struct mtk_base_afe_memif *memif = &afe->memif[i];
+		struct snd_pcm_substream *substream = memif->substream;
+
+		if (!substream || !substream->runtime ||
+		    substream->runtime->state != SNDRV_PCM_STATE_SUSPENDED)
+			continue;
+
+		ret = mtk_memif_set_addr(afe, i, memif->dma_area,
+					 memif->dma_addr, memif->dma_bytes);
+		if (ret)
+			return ret;
+	}
+
+	return 0;
+}
+
 static int mt8192_afe_pcm_dev_probe(struct platform_device *pdev)
 {
 	struct mtk_base_afe *afe;
 	struct mt8192_afe_private *afe_priv;
+	struct snd_soc_component_driver *platform;
 	struct device *dev = &pdev->dev;
 	struct reset_control *rstc;
 	int i, ret, irq_id;
@@ -2293,9 +2331,15 @@ static int mt8192_afe_pcm_dev_probe(struct platform_device *pdev)
 	afe->runtime_resume = mt8192_afe_runtime_resume;
 	afe->runtime_suspend = mt8192_afe_runtime_suspend;
 
+	platform = devm_kmemdup(dev, &mtk_afe_pcm_platform, sizeof(*platform), GFP_KERNEL);
+	if (!platform)
+		return -ENOMEM;
+	platform->suspend = mtk_afe_suspend;
+	platform->resume = mt8192_afe_component_resume;
+
 	/* register platform */
 	ret = devm_snd_soc_register_component(dev,
-					      &mtk_afe_pcm_platform,
+					      platform,
 					      afe->dai_drivers,
 					      afe->num_dai_drivers);
 	if (ret)

-- 
2.56.1

