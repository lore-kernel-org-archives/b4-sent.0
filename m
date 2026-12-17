From: Ilia Snezhkov <iasnezhkov@gmail.com>
To: lgirdwood@gmail.com, broonie@kernel.org
Cc: perex@perex.cz, tiwai@suse.com, matthias.bgg@gmail.com, 
 angelogioacchino.delregno@collabora.com, linux-sound@vger.kernel.org, 
 linux-mediatek@lists.infradead.org, linux-arm-kernel@lists.infradead.org, 
 linux-kernel@vger.kernel.org, phone-devel@vger.kernel.org, 
 stable@vger.kernel.org
Subject: [PATCH 2/2] ASoC: mediatek: mtk-btcvsd: synchronize IRQ before
 clearing substream on close
Date: Thu, 17 Dec 2026 00:08:43 +0000
Message-Id: <20261217000841.23794-3-iasnezhkov@gmail.com>
In-Reply-To: <20261217000841.23794-1-iasnezhkov@gmail.com>
References: <20261217000841.23794-1-iasnezhkov@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797466121; l=2130;
 i=iasnezhkov@gmail.com; s=mindone2026; h=from:subject:message-id;
 bh=lelDLpYY+xoU05MR7UR1IBgswXKA6brC+8a0sXV70qQ=;
 b=tLYR6jgDket91C5vqy34hX1MdPnaY/zHMg0TT9VhF3er2OEerrxUYESgrd6Noqf78sRnIz4z6
 7zaczk+lOnQCSoPdldLWrz7Xy92MEN8a2MeNLONUO71A+LBDu73mhcF
X-Developer-Key: i=iasnezhkov@gmail.com; a=ed25519;
 pk=hQgXfiWi4ukk2jh4BHu1vRVhg9BUivo//AFp50AKMag=
X-Endpoint-Received: by B4 Relay for iasnezhkov@gmail.com/mindone2026 with auth_id=1643
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

In mtk_pcm_btcvsd_close(), mtk_btcvsd_snd_set_state() only calls
disable_irq(bt->irq_id) when both TX and RX streams have transitioned
to BT_SCO_STATE_IDLE. When one stream closes while the peer stream is
still active, the shared BTCVSD interrupt stays enabled and an in-flight
ISR can dereference bt_stream->substream after close clears it (or after
the substream is detached once close returns):

  CPU 0 (close TX, RX active)          CPU 1 (mtk_btcvsd_snd_irq_handler)
  ---------------------------          ----------------------------------
                                       if (bt->tx->state == RUNNING ||
                                           bt->tx->state == ENDING)
  mtk_btcvsd_snd_set_state(bt, tx, IDLE);
  /* rx->state != IDLE, IRQ stays on */
  bt->tx->substream = NULL;
                                         snd_pcm_period_elapsed(
                                             bt->tx->substream);
                                         /* NULL dereference / UAF */

Call synchronize_irq(bt->irq_id) in mtk_pcm_btcvsd_close() after setting
BT_SCO_STATE_IDLE and before clearing bt_stream->substream so any
in-flight handler finishes while substream is still valid, and any
subsequent handler observes BT_SCO_STATE_IDLE.

Fixes: 4bd8597dc36c ("ASoC: mediatek: add btcvsd driver")
Cc: stable@vger.kernel.org
Signed-off-by: Ilia Snezhkov <iasnezhkov@gmail.com>
---
Found and drafted with an AI coding assistant while bringing up MT6789.

 sound/soc/mediatek/common/mtk-btcvsd.c | 1 +
 1 file changed, 1 insertion(+)

diff --git a/sound/soc/mediatek/common/mtk-btcvsd.c b/sound/soc/mediatek/common/mtk-btcvsd.c
index f7d5988..71a9e78 100644
--- a/sound/soc/mediatek/common/mtk-btcvsd.c
+++ b/sound/soc/mediatek/common/mtk-btcvsd.c
@@ -890,6 +890,7 @@ static int mtk_pcm_btcvsd_close(struct snd_soc_component *component,
 	dev_dbg(bt->dev, "%s(), stream %d\n", __func__, substream->stream);
 
 	mtk_btcvsd_snd_set_state(bt, bt_stream, BT_SCO_STATE_IDLE);
+	synchronize_irq(bt->irq_id);
 	bt_stream->substream = NULL;
 	return 0;
 }
-- 
2.54.0 (Apple Git-157)


