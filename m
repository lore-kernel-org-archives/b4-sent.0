From: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
Date: Wed, 16 Dec 2026 21:32:42 +0530
Subject: [PATCH v2 02/14] ASoC: mediatek: mt8192: Restore the AFE registers
 after system sleep
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261216-aries-audio-v2-2-1bfa21fab238@yahoo.com>
References: <20261216-aries-audio-v2-0-1bfa21fab238@yahoo.com>
In-Reply-To: <20261216-aries-audio-v2-0-1bfa21fab238@yahoo.com>
To: Liam Girdwood <lgirdwood@gmail.com>, Mark Brown <broonie@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 Jiaxin Yu <jiaxin.yu@mediatek.com>, Shane Chien <shane.chien@mediatek.com>, 
 Jaroslav Kysela <perex@perex.cz>, Takashi Iwai <tiwai@suse.com>, 
 bui duc phuc <phucduc.bui@gmail.com>, 
 Philipp Zabel <p.zabel@pengutronix.de>
Cc: linux-sound@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-mediatek@lists.infradead.org, phone-devel@vger.kernel.org, 
 David Heidelberg <david@ixit.cz>, Stephan Gerhold <stephan@gerhold.net>, 
 Venkat Yadlapati <venkat.yadlapati@yahoo.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797436961; l=2490;
 i=venkat.yadlapati@yahoo.com; s=20261023; h=from:subject:message-id;
 bh=GdQJj68Btz6K46Oh1AKRxCHjSr8WFB43bkwDnweMiHc=;
 b=fA7J439tW9m2a7WR857V7WSdc1TTRXYjN/Zr4Z3d0wrBYUDTd+NbC1e93iKLu3oyuIv2Vy+bL
 NwzfLLEHaasA0QuTUHMSrSHMqQ50T+fZgxYrtZJm25m0iXaM0sel/ul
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

Force the runtime suspend and resume in the late system sleep phase,
after the card has suspended its streams, so that the registers go
through the register cache like on a runtime suspend.

The end address registers of the memory interfaces are volatile, so the
cache doesn't restore them, and a resumed stream is only prepared again,
not set up with hw_params(). Write the buffer addresses back on resume,
or the DMA runs past the end of the buffer.

Fixes: 125ab5d588b0 ("ASoC: mediatek: mt8192: add platform driver")
Signed-off-by: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
---
 sound/soc/mediatek/mt8192/mt8192-afe-pcm.c | 30 ++++++++++++++++++++++++++++++
 1 file changed, 30 insertions(+)

diff --git a/sound/soc/mediatek/mt8192/mt8192-afe-pcm.c b/sound/soc/mediatek/mt8192/mt8192-afe-pcm.c
index d8d75b0b8bdc..ac3d719e62e6 100644
--- a/sound/soc/mediatek/mt8192/mt8192-afe-pcm.c
+++ b/sound/soc/mediatek/mt8192/mt8192-afe-pcm.c
@@ -2322,7 +2322,37 @@ static const struct of_device_id mt8192_afe_pcm_dt_match[] = {
 };
 MODULE_DEVICE_TABLE(of, mt8192_afe_pcm_dt_match);
 
+static int mt8192_afe_resume(struct device *dev)
+{
+	struct mtk_base_afe *afe = dev_get_drvdata(dev);
+	int i, ret;
+
+	ret = pm_runtime_force_resume(dev);
+	if (ret || pm_runtime_status_suspended(dev))
+		return ret;
+
+	/*
+	 * The cache restored the memory interfaces, except their volatile
+	 * end address registers. A suspended stream is only prepared again,
+	 * so write the buffer addresses of the open streams back here.
+	 */
+	for (i = 0; i < afe->memif_size; i++) {
+		struct mtk_base_afe_memif *memif = &afe->memif[i];
+
+		if (!memif->substream || !memif->dma_bytes)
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
 static const struct dev_pm_ops mt8192_afe_pm_ops = {
+	LATE_SYSTEM_SLEEP_PM_OPS(pm_runtime_force_suspend, mt8192_afe_resume)
 	RUNTIME_PM_OPS(mt8192_afe_runtime_suspend,
 		       mt8192_afe_runtime_resume, NULL)
 };

-- 
2.56.1

