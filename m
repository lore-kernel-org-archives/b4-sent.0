From: Ilia Snezhkov <iasnezhkov@gmail.com>
To: lgirdwood@gmail.com, broonie@kernel.org
Cc: perex@perex.cz, tiwai@suse.com, matthias.bgg@gmail.com, 
 angelogioacchino.delregno@collabora.com, linux-sound@vger.kernel.org, 
 linux-mediatek@lists.infradead.org, linux-arm-kernel@lists.infradead.org, 
 linux-kernel@vger.kernel.org, phone-devel@vger.kernel.org, 
 stable@vger.kernel.org
Subject: [PATCH 0/2] ASoC: mediatek: mtk-btcvsd: fix NULL dma_area deref
 and close IRQ race
Date: Thu, 17 Dec 2026 00:08:41 +0000
Message-Id: <20261217000841.23794-1-iasnezhkov@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797466121; l=1407;
 i=iasnezhkov@gmail.com; s=mindone2026; h=from:subject:message-id;
 bh=RAXfm6Z6VL9hsaGK4T26034sm0Dkr7HG3EvodJ4vCuI=;
 b=f252dRW6ZU59HzSaaYOiiUvcoBSf1ilWYccLpteJvxh/D/233fuO+6zCLxBgZYJH9qBAtey6e
 51K2ZWHiUf2Dw++glQKv5DdcCROW6Tp/uoXzEiboeCb0sShIgpLNJmg
X-Developer-Key: i=iasnezhkov@gmail.com; a=ed25519;
 pk=hQgXfiWi4ukk2jh4BHu1vRVhg9BUivo//AFp50AKMag=
X-Endpoint-Received: by B4 Relay for iasnezhkov@gmail.com/mindone2026 with auth_id=1643
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This two-patch series fixes two kernel crash bugs in
sound/soc/mediatek/common/mtk-btcvsd.c encountered during live Bluetooth
SCO voice calls on MediaTek MT6789:

1. Back the PCM runtime with a managed SNDRV_DMA_TYPE_VMALLOC buffer via
   .pcm_construct and drop the misleading SNDRV_PCM_INFO_MMAP flag so
   ALSA core's fill_silence() no longer dereferences a NULL
   runtime->dma_area when userspace configures silence_size > 0 or
   submits a NULL writei buffer.
2. Call synchronize_irq(bt->irq_id) in mtk_pcm_btcvsd_close() before
   clearing bt_stream->substream so closing one stream while the peer
   stream remains active cannot race with an in-flight ISR calling
   snd_pcm_period_elapsed().

Testing note: Reproduced the NULL pointer dereference panic during live
Bluetooth SCO voice calls on MT6789 (Linux 6.18 GKI with out-of-tree
mtk_btcvsd derived from mainline mtk-btcvsd.c), then verified full
duplex BT SCO voice calls and call teardown with both fixes applied.

Found and drafted with an AI coding assistant while bringing up MT6789.

Ilia Snezhkov (2):
  ASoC: mediatek: mtk-btcvsd: back PCM runtime with managed vmalloc
    buffer
  ASoC: mediatek: mtk-btcvsd: synchronize IRQ before clearing substream
    on close

 sound/soc/mediatek/common/mtk-btcvsd.c | 14 +++++++++++---
 1 file changed, 11 insertions(+), 3 deletions(-)

-- 
2.54.0 (Apple Git-157)


