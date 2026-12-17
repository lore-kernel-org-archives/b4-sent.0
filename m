From: Ilia Snezhkov <iasnezhkov@gmail.com>
To: perex@perex.cz, tiwai@suse.com, lgirdwood@gmail.com, broonie@kernel.org
Cc: matthias.bgg@gmail.com, angelogioacchino.delregno@collabora.com, 
 linux-sound@vger.kernel.org, linux-mediatek@lists.infradead.org, 
 linux-arm-kernel@lists.infradead.org, linux-kernel@vger.kernel.org, 
 phone-devel@vger.kernel.org
Subject: [PATCH v2 0/3] ALSA: pcm / ASoC: mtk-btcvsd: guard NULL dma_area
 silence and close IRQ race
Date: Thu, 17 Dec 2026 14:00:17 +0000
Message-Id: <20261217140017.38344-1-iasnezhkov@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797516017; l=2410;
 i=iasnezhkov@gmail.com; s=mindone2026; h=from:subject:message-id;
 bh=m6P3jh4sRzgZpB+ep14WYSt7/ZKEmFp6ES1F8218fx8=;
 b=bs9kqf0uQN9fG6cI21u4Y5cOkRnELwda/FJi6FiwupsKyo0FkiMTRFIhBP7Y+LsJbIRc7GId4
 ZkPxkFHePUxAbVNyTDNK1qzAdPbObwGLIGrh75N/Dlli1eLaZp5aHmO
X-Developer-Key: i=iasnezhkov@gmail.com; a=ed25519;
 pk=hQgXfiWi4ukk2jh4BHu1vRVhg9BUivo//AFp50AKMag=
X-Endpoint-Received: by B4 Relay for iasnezhkov@gmail.com/mindone2026 with auth_id=1643
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This three-patch series fixes a NULL runtime->dma_area dereference in
ALSA PCM silence handling triggered by mtk-btcvsd during Bluetooth SCO
voice calls, cleans up mtk-btcvsd's misleading MMAP advertisement, and
closes a close()-vs-IRQ race in mtk-btcvsd:

1. Guard ALSA PCM silence paths (snd_pcm_playback_silence(),
   __snd_pcm_lib_xfer(), and fill_silence()) when a .copy-only driver
   provides neither .fill_silence nor runtime->dma_area.
2. Drop SNDRV_PCM_INFO_MMAP and the stale runtime->dma_bytes assignment
   from mtk-btcvsd since it transfers encoded CVSD/mSBC packets solely
   through .copy without a DMA ring buffer.
3. Call synchronize_irq(bt->irq_id) in mtk_pcm_btcvsd_close() before
   clearing bt_stream->substream so closing one stream while the peer
   stream stays active cannot race with an in-flight ISR.

Patch 1 targets ALSA core (sound/core/pcm_lib.c) and has no build
dependency on patches 2-3 (sound/soc/mediatek/common/mtk-btcvsd.c), so
they can be applied independently to sound and ASoC trees if preferred.

Changes in v2:
- Replaced v1's dummy SNDRV_DMA_TYPE_VMALLOC buffer via removed
  .pcm_construct in mtk-btcvsd with an ALSA core guard in
  sound/core/pcm_lib.c (Patch 1) and split out the mtk-btcvsd
  SNDRV_PCM_INFO_MMAP / dma_bytes cleanup (Patch 2), addressing both
  Sashiko AI review findings (.pcm_construct -> .pcm_new build break in
  asoc/for-next and unread vmalloc buffer stalling NULL writei /
  allocating unused capture memory).
- Patch 3: unchanged from v1 Patch 2/2.

v1: https://lore.kernel.org/r/20261217000841.23794-1-iasnezhkov@gmail.com

Testing note: Reproduced the NULL pointer dereference panic during live
Bluetooth SCO voice calls on MT6789 (Linux 6.18 GKI with out-of-tree
mtk_btcvsd derived from mainline mtk-btcvsd.c); verified patch
applicability against both tiwai/sound for-next and broonie/sound
for-next.

Found and drafted with an AI coding assistant while bringing up MT6789.

Ilia Snezhkov (3):
  ALSA: pcm: guard silence paths against NULL dma_area
  ASoC: mediatek: mtk-btcvsd: drop misleading SNDRV_PCM_INFO_MMAP
  ASoC: mediatek: mtk-btcvsd: synchronize IRQ before clearing substream
    on close

 sound/core/pcm_lib.c                   | 8 +++++++-
 sound/soc/mediatek/common/mtk-btcvsd.c | 5 ++---
 2 files changed, 9 insertions(+), 4 deletions(-)

-- 
2.54.0 (Apple Git-157)


