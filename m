From: Ilia Snezhkov <iasnezhkov@gmail.com>
To: lgirdwood@gmail.com, broonie@kernel.org
Cc: perex@perex.cz, tiwai@suse.com, matthias.bgg@gmail.com, 
 angelogioacchino.delregno@collabora.com, linux-sound@vger.kernel.org, 
 linux-mediatek@lists.infradead.org, linux-arm-kernel@lists.infradead.org, 
 linux-kernel@vger.kernel.org, phone-devel@vger.kernel.org, 
 stable@vger.kernel.org
Subject: [PATCH 1/2] ASoC: mediatek: mtk-btcvsd: back PCM runtime with
 managed vmalloc buffer
Date: Thu, 17 Dec 2026 00:08:42 +0000
Message-Id: <20261217000841.23794-2-iasnezhkov@gmail.com>
In-Reply-To: <20261217000841.23794-1-iasnezhkov@gmail.com>
References: <20261217000841.23794-1-iasnezhkov@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797466121; l=2973;
 i=iasnezhkov@gmail.com; s=mindone2026; h=from:subject:message-id;
 bh=Kd9q7kOpWUlxmAWb4eTUU+4IKNR/rPSTletaNSOT7I8=;
 b=g9DIw67VBD53ssTZ0X8PYuh2AFPXbdmrBxhFlhtUd/qB9H9eH0YMUKoMoM6Lj651dlxA8KvnF
 DkYooz+mL+qDkk0HPHn90fCiF6QNwkEdI/4gY63VdRG60/NL6AFYVZg
X-Developer-Key: i=iasnezhkov@gmail.com; a=ed25519;
 pk=hQgXfiWi4ukk2jh4BHu1vRVhg9BUivo//AFp50AKMag=
X-Endpoint-Received: by B4 Relay for iasnezhkov@gmail.com/mindone2026 with auth_id=1643
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

mtk-btcvsd implements .copy to transfer BT SCO frames to/from SRAM, but
never allocates a PCM runtime buffer via .pcm_construct, leaving
runtime->dma_area NULL. Because ASoC does not wire a .fill_silence PCM
callback, ALSA core's fill_silence() falls back to
snd_pcm_format_set_silence() on get_dma_ptr(runtime, ...), which
dereferences NULL runtime->dma_area in memset() whenever userspace sets
sw_params.silence_size > 0 (for example Android Audio HAL free-running
BT SCO playback) or submits a NULL writei buffer, causing a kernel NULL
pointer dereference during Bluetooth voice calls.

Wire .pcm_construct to call snd_pcm_set_managed_buffer_all() with
SNDRV_DMA_TYPE_VMALLOC (size 0, max 0, matching other ASoC drivers such
as cros_ec_codec and rt5514-spi) so runtime->dma_area and dma_bytes are
managed on demand during hw_params/hw_free, drop the manual dma_bytes
assignment in mtk_pcm_btcvsd_hw_params(), and remove the misleading
SNDRV_PCM_INFO_MMAP flag since the driver transfers PCM data exclusively
through .copy rather than an mmap DMA ring.

Fixes: 4bd8597dc36c ("ASoC: mediatek: add btcvsd driver")
Cc: stable@vger.kernel.org
Signed-off-by: Ilia Snezhkov <iasnezhkov@gmail.com>
---
Found and drafted with an AI coding assistant while bringing up MT6789.

 sound/soc/mediatek/common/mtk-btcvsd.c | 13 ++++++++++---
 1 file changed, 10 insertions(+), 3 deletions(-)

diff --git a/sound/soc/mediatek/common/mtk-btcvsd.c b/sound/soc/mediatek/common/mtk-btcvsd.c
index 19329dd..f7d5988 100644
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
 
@@ -1246,9 +1244,18 @@ static int mtk_btcvsd_snd_component_probe(struct snd_soc_component *component)
 		ARRAY_SIZE(mtk_btcvsd_snd_controls));
 }
 
+static int mtk_btcvsd_pcm_construct(struct snd_soc_component *component,
+				    struct snd_soc_pcm_runtime *rtd)
+{
+	snd_pcm_set_managed_buffer_all(rtd->pcm, SNDRV_DMA_TYPE_VMALLOC,
+				       NULL, 0, 0);
+	return 0;
+}
+
 static const struct snd_soc_component_driver mtk_btcvsd_snd_platform = {
 	.name		= BTCVSD_SND_NAME,
 	.probe		= mtk_btcvsd_snd_component_probe,
+	.pcm_construct	= mtk_btcvsd_pcm_construct,
 	.open		= mtk_pcm_btcvsd_open,
 	.close		= mtk_pcm_btcvsd_close,
 	.hw_params	= mtk_pcm_btcvsd_hw_params,
-- 
2.54.0 (Apple Git-157)


