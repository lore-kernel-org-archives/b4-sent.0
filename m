From: Suyuan Wang <shyckless@gmail.com>
Date: Sat, 12 Dec 2026 11:38:16 +0000
Subject: [PATCH 2/2] ASoC: Intel: sof_es8336: Release the headphone GPIO
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261212-sof-es8336-v1-2-105a0c5eb72c@gmail.com>
References: <20261212-sof-es8336-v1-0-105a0c5eb72c@gmail.com>
In-Reply-To: <20261212-sof-es8336-v1-0-105a0c5eb72c@gmail.com>
To: broonie@kernel.org, yung-chuan.liao@linux.intel.com, 
 peter.ujfalusi@linux.intel.com, cezary.rojewski@intel.com, 
 kai.vehmanen@linux.intel.com, liam.r.girdwood@linux.intel.com
Cc: linux-kernel@vger.kernel.org, perex@perex.cz, tiwai@suse.com, 
 tgaraev653@gmail.com, pierre-louis.bossart@linux.dev, 
 linux-sound@vger.kernel.org, mchehab@kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797075495; l=2402;
 i=shyckless@gmail.com; s=default; h=from:subject:message-id;
 bh=bbMz150+L2PDo0A1rzKDY7eU15r3XnCUmXqVguDP6hU=;
 b=KZ+Yfq2NV2Q8eJQvkAIo0oYj87fu2ymYyPyWXnoB4CyN8rh/4zso0VFTeZdJ0O99ocUF3TZSz
 fGj9Wh7grAxC3vX66sndrtteDI51TxdoXbC7iKtYexPKG/kNll7kRJB
X-Developer-Key: i=shyckless@gmail.com; a=ed25519;
 pk=pMtccVGiWES3bV+7YBFuBclkvq2n2HBHQ5azaBrK2lY=
X-Endpoint-Received: by B4 Relay for shyckless@gmail.com/default with auth_id=1498
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Suyuan Wang <stevewong@hust.edu.cn>

sof_es8336_probe() gets two GPIOs with gpiod_get_optional(), one for
the speakers and one for the headphone. Only the speakers GPIO is
released again:

 - if getting the headphone GPIO fails, the speakers GPIO is not put,
 - if snd_soc_register_card() fails, the headphone GPIO is not
   put,
 - sof_es8336_remove() puts the speakers GPIO but not the headphone
   GPIO.

Since the headphone GPIO stays requested after an unbind, a later probe
cannot request it again.

Put both GPIOs on the probe error paths and in remove().

Found with a static analysis tool and checked by hand.

Fixes: 6e1ff1459e00 ("ASoC: Intel: sof_es8336: support a separate gpio to control headphone")
Co-developed-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Suyuan Wang <stevewong@hust.edu.cn>
---
 sound/soc/intel/boards/sof_es8336.c | 10 +++++++---
 1 file changed, 7 insertions(+), 3 deletions(-)

diff --git a/sound/soc/intel/boards/sof_es8336.c b/sound/soc/intel/boards/sof_es8336.c
index 57728f940363..925215c12980 100644
--- a/sound/soc/intel/boards/sof_es8336.c
+++ b/sound/soc/intel/boards/sof_es8336.c
@@ -761,7 +761,7 @@ static int sof_es8336_probe(struct platform_device *pdev)
 	if (IS_ERR(priv->gpio_headphone)) {
 		ret = dev_err_probe(dev, PTR_ERR(priv->gpio_headphone),
 				    "could not get headphone-enable GPIO\n");
-		goto err_put_codec;
+		goto err_put_speakers;
 	}
 
 	INIT_LIST_HEAD(&priv->hdmi_pcm_list);
@@ -777,13 +777,16 @@ static int sof_es8336_probe(struct platform_device *pdev)
 
 	ret = snd_soc_register_card(card);
 	if (ret) {
-		gpiod_put(priv->gpio_speakers);
 		dev_err(dev, "snd_soc_register_card failed: %d\n", ret);
-		goto err_put_codec;
+		goto err_put_headphone;
 	}
 	platform_set_drvdata(pdev, &sof_es8336_card);
 	return 0;
 
+err_put_headphone:
+	gpiod_put(priv->gpio_headphone);
+err_put_speakers:
+	gpiod_put(priv->gpio_speakers);
 err_put_codec:
 	device_remove_software_node(priv->codec_dev);
 	put_device(codec_dev);
@@ -798,6 +801,7 @@ static void sof_es8336_remove(struct platform_device *pdev)
 	snd_soc_unregister_card(card);
 	cancel_delayed_work_sync(&priv->pcm_pop_work);
 	gpiod_put(priv->gpio_speakers);
+	gpiod_put(priv->gpio_headphone);
 	device_remove_software_node(priv->codec_dev);
 	put_device(priv->codec_dev);
 }

-- 
2.34.1

