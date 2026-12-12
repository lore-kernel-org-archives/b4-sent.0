From: Suyuan Wang <shyckless@gmail.com>
Date: Sat, 12 Dec 2026 11:38:15 +0000
Subject: [PATCH 1/2] ASoC: Intel: sof_es8336: Unregister the card before
 putting the GPIOs
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261212-sof-es8336-v1-1-105a0c5eb72c@gmail.com>
References: <20261212-sof-es8336-v1-0-105a0c5eb72c@gmail.com>
In-Reply-To: <20261212-sof-es8336-v1-0-105a0c5eb72c@gmail.com>
To: broonie@kernel.org, yung-chuan.liao@linux.intel.com, 
 peter.ujfalusi@linux.intel.com, cezary.rojewski@intel.com, 
 kai.vehmanen@linux.intel.com, liam.r.girdwood@linux.intel.com
Cc: linux-kernel@vger.kernel.org, perex@perex.cz, tiwai@suse.com, 
 tgaraev653@gmail.com, pierre-louis.bossart@linux.dev, 
 linux-sound@vger.kernel.org, mchehab@kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797075495; l=2066;
 i=shyckless@gmail.com; s=default; h=from:subject:message-id;
 bh=ySvWro2My/7MDYgK4+M+jgfWAJu5XeuvF5IGmLt65UA=;
 b=OhKGyXWDl1l22M03nxqfN588OrO0mgeFiflJM/Qc+/I3lh3Dv0ZJzOxH5ly257+Et/HbOr/xn
 k2Vzu+OmrctCrSvYIqrnMbQ2M6zRQDw5Ib8imDiG7mVc7DFA+o4WnvE
X-Developer-Key: i=shyckless@gmail.com; a=ed25519;
 pk=pMtccVGiWES3bV+7YBFuBclkvq2n2HBHQ5azaBrK2lY=
X-Endpoint-Received: by B4 Relay for shyckless@gmail.com/default with auth_id=1498
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Suyuan Wang <stevewong@hust.edu.cn>

The card is registered with devm_snd_soc_register_card(), so on unbind
it is only unregistered after sof_es8336_remove() has returned.
remove() cancels pcm_pop_work and puts the speakers GPIO first.

Unregistering the card runs snd_soc_dapm_shutdown(). If the speakers
were on, the PRE_PMD event of the "Speaker Power" widget calls
sof_es8316_speaker_power_event(), which queues pcm_pop_work again.
The work runs 70 ms later and sets the GPIOs that were already put.
By then devres may also have freed priv, which the work uses.

Register the card with snd_soc_register_card() and unregister it at
the start of remove(), so that the work is cancelled and the GPIOs are
put only after the card is gone.

Found with a static analysis tool and checked by hand.

Fixes: a164137ce91a ("ASoC: Intel: add machine driver for SOF+ES8336")
Cc: stable@vger.kernel.org
Co-developed-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Suyuan Wang <stevewong@hust.edu.cn>
---
 sound/soc/intel/boards/sof_es8336.c | 3 ++-
 1 file changed, 2 insertions(+), 1 deletion(-)

diff --git a/sound/soc/intel/boards/sof_es8336.c b/sound/soc/intel/boards/sof_es8336.c
index d86e4aa940ec..57728f940363 100644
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
@@ -795,6 +795,7 @@ static void sof_es8336_remove(struct platform_device *pdev)
 	struct snd_soc_card *card = platform_get_drvdata(pdev);
 	struct sof_es8336_private *priv = snd_soc_card_get_drvdata(card);
 
+	snd_soc_unregister_card(card);
 	cancel_delayed_work_sync(&priv->pcm_pop_work);
 	gpiod_put(priv->gpio_speakers);
 	device_remove_software_node(priv->codec_dev);

-- 
2.34.1

