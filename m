From: Suyuan Wang <shyckless@gmail.com>
Date: Sun, 13 Dec 2026 16:33:57 +0000
Subject: [PATCH v2 1/2] ASoC: Intel: sof_es8336: Unregister the card before
 putting the GPIOs
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-sof-es8336-v2-1-fb49e8b15276@gmail.com>
References: <20261213-sof-es8336-v2-0-fb49e8b15276@gmail.com>
In-Reply-To: <20261213-sof-es8336-v2-0-fb49e8b15276@gmail.com>
To: broonie@kernel.org, kai.vehmanen@linux.intel.com, 
 peter.ujfalusi@linux.intel.com, yung-chuan.liao@linux.intel.com, 
 cezary.rojewski@intel.com, liam.r.girdwood@linux.intel.com
Cc: pierre-louis.bossart@linux.dev, mchehab@kernel.org, perex@perex.cz, 
 linux-sound@vger.kernel.org, tgaraev653@gmail.com, 
 linux-kernel@vger.kernel.org, tiwai@suse.com
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797179637; l=2229;
 i=shyckless@gmail.com; s=default; h=from:subject:message-id;
 bh=hFD/wfS963anRfdjrZkNMoHuttzaPcI1CCnrhk6GoqM=;
 b=7aBoeVdndLyAsIlo4FInHjr3WxhZ9BNXp60uifA+J9tG27301LYDpy0zNiUUypbkvSi7UNmHN
 5GfuOHX9IxLCP+iUeErrsWa0MyMSF+LFQRmsfn+vn2m6GkE3J20oarm
X-Developer-Key: i=shyckless@gmail.com; a=ed25519;
 pk=pMtccVGiWES3bV+7YBFuBclkvq2n2HBHQ5azaBrK2lY=
X-Endpoint-Received: by B4 Relay for shyckless@gmail.com/default with auth_id=1498
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Suyuan Wang <stevewong@hust.edu.cn>

The card is registered with devm_snd_soc_register_card(), so on unbind
it is only unregistered after sof_es8336_remove() has returned.
remove() cancels pcm_pop_work and puts the speakers GPIO before that.

Unregistering the card runs snd_soc_dapm_shutdown(). If the speakers
were on, the PRE_PMD event of the "Speaker Power" widget calls
sof_es8316_speaker_power_event(), which queues pcm_pop_work again.
The work runs 70 ms later and sets the GPIOs that were already put.
By then devres may also have freed priv, which the work uses.

Register the card with snd_soc_register_card() and unregister it at
the start of remove(). Then flush pcm_pop_work instead of cancelling
it, so that the work queued by the DAPM shutdown still switches the
speakers off, and put the GPIOs after that.

Found with a static analysis tool and checked by hand.

Fixes: a164137ce91a ("ASoC: Intel: add machine driver for SOF+ES8336")
Cc: stable@vger.kernel.org
Co-developed-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Suyuan Wang <stevewong@hust.edu.cn>
---
 sound/soc/intel/boards/sof_es8336.c | 5 +++--
 1 file changed, 3 insertions(+), 2 deletions(-)

diff --git a/sound/soc/intel/boards/sof_es8336.c b/sound/soc/intel/boards/sof_es8336.c
index d86e4aa940ec..5b580e0eb304 100644
--- a/sound/soc/intel/boards/sof_es8336.c
+++ b/sound/soc/intel/boards/sof_es8336.c
@@ -775,7 +775,7 @@ static int sof_es8336_probe(struct platform_device *pdev)
 		card->components = soc_components;
 	}
 
-	ret = devm_snd_soc_register_card(dev, card);
+	ret = snd_soc_register_card(card);
 	if (ret) {
 		gpiod_put(priv->gpio_speakers);
 		dev_err(dev, "snd_soc_register_card failed: %d\n", ret);
@@ -795,7 +795,8 @@ static void sof_es8336_remove(struct platform_device *pdev)
 	struct snd_soc_card *card = platform_get_drvdata(pdev);
 	struct sof_es8336_private *priv = snd_soc_card_get_drvdata(card);
 
-	cancel_delayed_work_sync(&priv->pcm_pop_work);
+	snd_soc_unregister_card(card);
+	flush_delayed_work(&priv->pcm_pop_work);
 	gpiod_put(priv->gpio_speakers);
 	device_remove_software_node(priv->codec_dev);
 	put_device(priv->codec_dev);

-- 
2.34.1

