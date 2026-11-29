From: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
Date: Sun, 29 Nov 2026 11:29:05 +0400
Subject: [PATCH] ASoC: Intel: KMB: Unregister the dmaengine PCM on unbind
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261129-s2p-v01-v1-1-a9ca22014892@mbzuai.ac.ae>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMyw5AQAyF4VeRrk2iFePyKmLhUtQCmSIS8e4Gy
 y/5z7lA2QkrFMEFjg9RWWYPDANox3oe2EjnDRSRRaTcKK3miNDElmydJynarANfr457Ob+nsvq
 tezNxu71zuO8Ho0O+v2sAAAA=
X-Change-ID: 20261129-s2p-v01-3626a957168d
To: Cezary Rojewski <cezary.rojewski@intel.com>, 
 Liam Girdwood <liam.r.girdwood@linux.intel.com>, 
 Peter Ujfalusi <peter.ujfalusi@linux.intel.com>, 
 Bard Liao <yung-chuan.liao@linux.intel.com>, 
 Kai Vehmanen <kai.vehmanen@linux.intel.com>, 
 Pierre-Louis Bossart <pierre-louis.bossart@linux.dev>, 
 Mark Brown <broonie@kernel.org>, Jaroslav Kysela <perex@perex.cz>, 
 Takashi Iwai <tiwai@suse.com>, 
 Michael Sit Wei Hong <michael.wei.hong.sit@intel.com>
Cc: linux-sound@vger.kernel.org, 
 Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1795937346; l=1808;
 i=arina.kharlamova@mbzuai.ac.ae; s=20261123; h=from:subject:message-id;
 bh=4rohQIoNqBI76s43HiXZ1Q4Qe+eTAs30K2ZgdGcXFK8=;
 b=AcTDoDAsdEZ6GfkLd3CTeW63ZMVBDraaOx7eArp0h0cLb9d+Hd7tGbc9mnM84z0jh9d17R7vA
 EpciuY4qJAjC/Am0GTJxpOPloJBMWKog+doJ5IgeKGf800XTSSh0e8M
X-Developer-Key: i=arina.kharlamova@mbzuai.ac.ae; a=ed25519;
 pk=DzQWwMpUtJvSDuzprqvRdbrC72n4Sq8dW6cq3NRt2Mk=
X-Endpoint-Received: by B4 Relay for arina.kharlamova@mbzuai.ac.ae/20261123 with auth_id=1625
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

In DMA mode kmb_plat_dai_probe() registers the generic dmaengine PCM
with snd_dmaengine_pcm_register(), but nothing unregisters it: the
driver has no remove callback, and the probe error path that follows a
failed devm_snd_soc_register_component() returns without undoing it.
The PCM component, its allocation and the requested DMA channels stay
behind after the device is unbound, and the next bind registers a
second one on top.

Use devm_snd_dmaengine_pcm_register() so that devres releases it on
unbind and on probe failure, after the DAI component registered later.

Fixes: 11b943c06a1c ("ASoC: Intel: KMB: Enable DMA transfer mode")
Signed-off-by: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
---
Found by the spec2patch formal prover, with the help of an AI coding
assistant (Claude); I reviewed the analysis and the fix.
---
 sound/soc/intel/keembay/kmb_platform.c | 4 ++--
 1 file changed, 2 insertions(+), 2 deletions(-)

diff --git a/sound/soc/intel/keembay/kmb_platform.c b/sound/soc/intel/keembay/kmb_platform.c
index 1ca8ef95d41e..2a8cc47ae3b3 100644
--- a/sound/soc/intel/keembay/kmb_platform.c
+++ b/sound/soc/intel/keembay/kmb_platform.c
@@ -888,8 +888,8 @@ static int kmb_plat_dai_probe(struct platform_device *pdev)
 	} else {
 		kmb_i2s->play_dma_data.addr = res->start + I2S_TXDMA;
 		kmb_i2s->capture_dma_data.addr = res->start + I2S_RXDMA;
-		ret = snd_dmaengine_pcm_register(&pdev->dev,
-						 NULL, 0);
+		ret = devm_snd_dmaengine_pcm_register(&pdev->dev,
+						      NULL, 0);
 		if (ret) {
 			dev_err(&pdev->dev, "could not register dmaengine: %d\n",
 				ret);

---
base-commit: 25faec9ce61c01fb45abf812a222c5b43c3cd5c5
change-id: 20261129-s2p-v01-3626a957168d

Best regards,
--  
Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>

