From: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
Date: Tue, 01 Dec 2026 23:12:00 +0400
Subject: [PATCH 4/4] ASoC: ux500: Do not allocate the DMA data on every DAI
 probe
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261201-s2p-asoc-bind-v1-4-2f9fb8031225@mbzuai.ac.ae>
References: <20261201-s2p-asoc-bind-v1-0-2f9fb8031225@mbzuai.ac.ae>
In-Reply-To: <20261201-s2p-asoc-bind-v1-0-2f9fb8031225@mbzuai.ac.ae>
To: Lars-Peter Clausen <lars@metafoo.de>, 
 =?utf-8?q?Nuno_S=C3=A1?= <nuno.sa@analog.com>, 
 Liam Girdwood <lgirdwood@gmail.com>, Mark Brown <broonie@kernel.org>, 
 Jaroslav Kysela <perex@perex.cz>, Takashi Iwai <tiwai@suse.com>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 Peter Ujfalusi <peter.ujfalusi@linux.intel.com>, 
 Linus Walleij <linusw@kernel.org>
Cc: linux-sound@vger.kernel.org, linux-kernel@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, linux-mediatek@lists.infradead.org, 
 Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796152323; l=2311;
 i=arina.kharlamova@mbzuai.ac.ae; s=20261123; h=from:subject:message-id;
 bh=L6MqdbIStayw2TTOuOHyfHRgdF9zd40ivwu+5XN/cM4=;
 b=RfTgqUCdHCMND2MN2rKn6jL0xv2w96RfREZjYVXGPeWqME5b+4gYoeLPGbHx0M6hWxYsx9X8e
 FOOE86OSIDaC8jrRV/sZ8h9FqW/W5EYUgfdkprReKDCU7uHLieEjg/n
X-Developer-Key: i=arina.kharlamova@mbzuai.ac.ae; a=ed25519;
 pk=DzQWwMpUtJvSDuzprqvRdbrC72n4Sq8dW6cq3NRt2Mk=
X-Endpoint-Received: by B4 Relay for arina.kharlamova@mbzuai.ac.ae/20261123 with auth_id=1625
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

ux500_msp_dai_of_probe() is the DAI probe callback and runs every
time a sound card binds the MSP DAI. It allocates the playback and
capture struct snd_dmaengine_dai_dma_data with devm_kzalloc_obj() on
the MSP platform device, so the two allocations are released only
when that device is unbound and every card bind adds two more.

Keep the two structures in struct ux500_msp_i2s_drvdata, which lives
as long as the platform device is bound, and only fill them in the
DAI probe.

Fixes: f382acbe163a ("ASoC: ux500: Store DMA data in the DAI differently in the pdata and DT case")
Signed-off-by: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
---
 sound/soc/ux500/ux500_msp_dai.c | 9 ++-------
 sound/soc/ux500/ux500_msp_dai.h | 4 ++++
 2 files changed, 6 insertions(+), 7 deletions(-)

diff --git a/sound/soc/ux500/ux500_msp_dai.c b/sound/soc/ux500/ux500_msp_dai.c
index a8ad64e91936..d191298a6574 100644
--- a/sound/soc/ux500/ux500_msp_dai.c
+++ b/sound/soc/ux500/ux500_msp_dai.c
@@ -602,13 +602,8 @@ static int ux500_msp_dai_of_probe(struct snd_soc_dai *dai)
 	struct snd_dmaengine_dai_dma_data *playback_dma_data;
 	struct snd_dmaengine_dai_dma_data *capture_dma_data;
 
-	playback_dma_data = devm_kzalloc_obj(dai->dev, *playback_dma_data);
-	if (!playback_dma_data)
-		return -ENOMEM;
-
-	capture_dma_data = devm_kzalloc_obj(dai->dev, *capture_dma_data);
-	if (!capture_dma_data)
-		return -ENOMEM;
+	playback_dma_data = &drvdata->playback_dma_data;
+	capture_dma_data = &drvdata->capture_dma_data;
 
 	playback_dma_data->addr = drvdata->msp->tx_rx_addr;
 	capture_dma_data->addr = drvdata->msp->tx_rx_addr;
diff --git a/sound/soc/ux500/ux500_msp_dai.h b/sound/soc/ux500/ux500_msp_dai.h
index 7e63e8c0b5b4..d5d9ec6b120f 100644
--- a/sound/soc/ux500/ux500_msp_dai.h
+++ b/sound/soc/ux500/ux500_msp_dai.h
@@ -13,6 +13,8 @@
 #include <linux/types.h>
 #include <linux/spinlock.h>
 
+#include <sound/dmaengine_pcm.h>
+
 #include "ux500_msp_i2s.h"
 
 #define UX500_NBR_OF_DAI	4
@@ -40,6 +42,8 @@ struct ux500_msp_i2s_drvdata {
 	unsigned int rx_mask;
 	int slots;
 	int slot_width;
+	struct snd_dmaengine_dai_dma_data playback_dma_data;
+	struct snd_dmaengine_dai_dma_data capture_dma_data;
 
 	/* Clocks */
 	unsigned int master_clk;

-- 
Git-157)

