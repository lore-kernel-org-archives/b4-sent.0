From: Ilia Snezhkov <iasnezhkov@gmail.com>
To: perex@perex.cz, tiwai@suse.com, lgirdwood@gmail.com, broonie@kernel.org
Cc: matthias.bgg@gmail.com, angelogioacchino.delregno@collabora.com, 
 linux-sound@vger.kernel.org, linux-mediatek@lists.infradead.org, 
 linux-arm-kernel@lists.infradead.org, linux-kernel@vger.kernel.org, 
 phone-devel@vger.kernel.org
Subject: [PATCH v2 1/3] ALSA: pcm: guard silence paths against NULL
 dma_area
Date: Thu, 17 Dec 2026 14:00:18 +0000
Message-Id: <20261217140017.38344-2-iasnezhkov@gmail.com>
In-Reply-To: <20261217140017.38344-1-iasnezhkov@gmail.com>
References: <20261217140017.38344-1-iasnezhkov@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797516017; l=2896;
 i=iasnezhkov@gmail.com; s=mindone2026; h=from:subject:message-id;
 bh=pemQxTEiNMhvINY2sKQNNGcDpByOML0gm8HmWzvrrPA=;
 b=gCbeh1aOd3bm2qPDNb6vpsxrRlwSdUIlrk2/T/Thh6pX+BSgKmXx2PqBOOgZeAMMxY2b/fq0q
 Vllby8l92jYDIXtJb+kA21iKQsSnSSLpT7L8KUZNxCIhYbeIfk4c8ap
X-Developer-Key: i=iasnezhkov@gmail.com; a=ed25519;
 pk=hQgXfiWi4ukk2jh4BHu1vRVhg9BUivo//AFp50AKMag=
X-Endpoint-Received: by B4 Relay for iasnezhkov@gmail.com/mindone2026 with auth_id=1643
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

pcm_sanity_check() and pcm_native.c explicitly allow drivers that
implement .copy to operate without allocating a DMA ring buffer
(runtime->dma_area == NULL). For example, ASoC's mtk-btcvsd transfers
encoded CVSD/mSBC packets exclusively through .copy into its own SRAM
FIFO and never allocates runtime->dma_area; ASoC also does not expose a
.fill_silence PCM callback.

However, snd_pcm_playback_silence() and fill_silence() assume that
runtime->dma_area is non-NULL whenever substream->ops->fill_silence is
absent, passing a NULL-based pointer from get_dma_ptr() to
snd_pcm_format_set_silence() whenever userspace configures
sw_params.silence_size > 0 (such as Android Audio HAL during BT SCO
voice calls) or submits a NULL playback write buffer.

Guard all three silence entry points when neither
substream->ops->fill_silence nor runtime->dma_area is present:
- Return early from snd_pcm_playback_silence(), since there is no DMA
  ring buffer to silence in atomic context (avoiding both the NULL
  dereference and snd_BUG_ON(err < 0)).
- Reject NULL playback writes immediately with -EINVAL in
  __snd_pcm_lib_xfer() before waiting for space or advancing appl_ptr.
- Return -EINVAL from fill_silence() when runtime->dma_area is NULL so
  NULL per-channel pointers in noninterleaved_copy() are also rejected
  without dereferencing NULL or advancing appl_ptr.

Fixes: 1da177e4c3f4 ("Linux-2.6.12-rc2")
Cc: stable@vger.kernel.org
Signed-off-by: Ilia Snezhkov <iasnezhkov@gmail.com>
---
Found and drafted with an AI coding assistant while bringing up MT6789.

 sound/core/pcm_lib.c | 8 +++++++-
 1 file changed, 7 insertions(+), 1 deletion(-)

diff --git a/sound/core/pcm_lib.c b/sound/core/pcm_lib.c
index 54c100f..641de93 100644
--- a/sound/core/pcm_lib.c
+++ b/sound/core/pcm_lib.c
@@ -67,6 +67,9 @@ void snd_pcm_playback_silence(struct snd_pcm_substream *substream, snd_pcm_ufram
 	snd_pcm_uframes_t frames, ofs, transfer;
 	int err;
 
+	if (!substream->ops->fill_silence && !runtime->dma_area)
+		return;
+
 	if (runtime->silence_size < runtime->boundary) {
 		snd_pcm_sframes_t noise_dist;
 		snd_pcm_uframes_t appl_ptr = READ_ONCE(runtime->control->appl_ptr);
@@ -2079,6 +2082,8 @@ static int fill_silence(struct snd_pcm_substream *substream, int channel,
 	if (substream->ops->fill_silence)
 		return substream->ops->fill_silence(substream, channel,
 						    hwoff, bytes);
+	if (!runtime->dma_area)
+		return -EINVAL;
 
 	snd_pcm_format_set_silence(runtime->format,
 				   get_dma_ptr(runtime, channel, hwoff),
@@ -2309,7 +2314,8 @@ snd_pcm_sframes_t __snd_pcm_lib_xfer(struct snd_pcm_substream *substream,
 	}
 
 	if (!data) {
-		if (is_playback)
+		if (is_playback &&
+		    (substream->ops->fill_silence || runtime->dma_area))
 			transfer = fill_silence;
 		else
 			return -EINVAL;
-- 
2.54.0 (Apple Git-157)


