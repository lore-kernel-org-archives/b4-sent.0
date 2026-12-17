From: Ilia Snezhkov <iasnezhkov@gmail.com>
To: perex@perex.cz, tiwai@suse.com, lgirdwood@gmail.com, broonie@kernel.org
Cc: matthias.bgg@gmail.com, angelogioacchino.delregno@collabora.com, 
 linux-sound@vger.kernel.org, linux-mediatek@lists.infradead.org, 
 linux-arm-kernel@lists.infradead.org, linux-kernel@vger.kernel.org, 
 phone-devel@vger.kernel.org
Subject: [PATCH v2 2/3] ASoC: mediatek: mtk-btcvsd: drop misleading
 SNDRV_PCM_INFO_MMAP
Date: Thu, 17 Dec 2026 14:00:19 +0000
Message-Id: <20261217140017.38344-3-iasnezhkov@gmail.com>
In-Reply-To: <20261217140017.38344-1-iasnezhkov@gmail.com>
References: <20261217140017.38344-1-iasnezhkov@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797516017; l=1805;
 i=iasnezhkov@gmail.com; s=mindone2026; h=from:subject:message-id;
 bh=JaiVOrz9bbAp62aG+lyhgaFF4AD0WeO5OBUGYF/WvJo=;
 b=byacssa++tNqFW9yeq1O/JViMUI+gkOjeKDxKQfBdBUaFVv4t6iX/j5SubW4aqf1PsBMEEWht
 jIi0rszaANuBX+gqbVQJZdIOhbuaS7VLgkfF4eY+wu70ZMu3QQq59Vr
X-Developer-Key: i=iasnezhkov@gmail.com; a=ed25519;
 pk=hQgXfiWi4ukk2jh4BHu1vRVhg9BUivo//AFp50AKMag=
X-Endpoint-Received: by B4 Relay for iasnezhkov@gmail.com/mindone2026 with auth_id=1643
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

mtk-btcvsd transfers encoded CVSD/mSBC packets exclusively through .copy
into its internal SRAM-fed buffers and never allocates a PCM DMA buffer
(runtime->dma_area remains NULL and neither .mmap nor .page is
implemented).

Advertising SNDRV_PCM_INFO_MMAP together with assigning
runtime->dma_bytes in mtk_pcm_btcvsd_hw_params() allows mmap() to pass
snd_pcm_mmap_data() validation and then trigger
WARN_ON_ONCE(!runtime->dma_area) and SIGBUS on first page fault.

Drop SNDRV_PCM_INFO_MMAP from mtk_btcvsd_hardware and remove the unused
runtime->dma_bytes assignment in mtk_pcm_btcvsd_hw_params().

Fixes: 4bd8597dc36c ("ASoC: mediatek: add btcvsd driver")
Cc: stable@vger.kernel.org
Signed-off-by: Ilia Snezhkov <iasnezhkov@gmail.com>
---
Found and drafted with an AI coding assistant while bringing up MT6789.

 sound/soc/mediatek/common/mtk-btcvsd.c | 4 +---
 1 file changed, 1 insertion(+), 3 deletions(-)

diff --git a/sound/soc/mediatek/common/mtk-btcvsd.c b/sound/soc/mediatek/common/mtk-btcvsd.c
index 19329dd..f0f1a6e 100644
--- a/sound/soc/mediatek/common/mtk-btcvsd.c
+++ b/sound/soc/mediatek/common/mtk-btcvsd.c
@@ -850,8 +850,7 @@ static struct mtk_btcvsd_snd_stream *get_bt_stream
 
 /* pcm ops */
 static const struct snd_pcm_hardware mtk_btcvsd_hardware = {
-	.info = (SNDRV_PCM_INFO_MMAP | SNDRV_PCM_INFO_INTERLEAVED |
-		 SNDRV_PCM_INFO_RESUME),
+	.info = (SNDRV_PCM_INFO_INTERLEAVED | SNDRV_PCM_INFO_RESUME),
 	.formats = SNDRV_PCM_FMTBIT_S16_LE,
 	.buffer_bytes_max = 24 * 1024,
 	.period_bytes_max = 24 * 1024,
@@ -909,7 +908,6 @@ static int mtk_pcm_btcvsd_hw_params(struct snd_soc_component *component,
 		return -EINVAL;
 	}
 
-	substream->runtime->dma_bytes = params_buffer_bytes(hw_params);
 	return 0;
 }
 
-- 
2.54.0 (Apple Git-157)


