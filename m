From: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
Date: Thu, 03 Dec 2026 15:12:33 +0400
Subject: [PATCH v2 1/2] ASoC: tas2552: Fix runtime PM usage count underflow
 in probe
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261203-tas2552-rpm-v2-1-7292beb88b1f@mbzuai.ac.ae>
References: <20261203-tas2552-rpm-v2-0-7292beb88b1f@mbzuai.ac.ae>
In-Reply-To: <20261203-tas2552-rpm-v2-0-7292beb88b1f@mbzuai.ac.ae>
To: Shenghao Ding <shenghao-ding@ti.com>, Kevin Lu <kevin-lu@ti.com>, 
 Baojun Xu <baojun.xu@ti.com>, Sen Wang <sen@ti.com>, 
 Liam Girdwood <lgirdwood@gmail.com>, Mark Brown <broonie@kernel.org>, 
 Jaroslav Kysela <perex@perex.cz>, Takashi Iwai <tiwai@suse.com>, 
 Dinghao Liu <dinghao.liu@zju.edu.cn>
Cc: linux-sound@vger.kernel.org, 
 Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796296374; l=1818;
 i=arina.kharlamova@mbzuai.ac.ae; s=20261123; h=from:subject:message-id;
 bh=zUw2Tm3BzAhW+UOhPHM3QAcejXNy0Ux/B+ZC6U8TH/k=;
 b=pkggkqO+abSykLMLYCrv/RJkw/qJdmCBX/A1YjaXHYvHUlZaawaOfIUZfpdybaCshsZOlgBcx
 43Wf7WjnX6/CvhxY+bNUNlFtMletfFyP9dgedW3nLXR+isoSSNWQ4ES
X-Developer-Key: i=arina.kharlamova@mbzuai.ac.ae; a=ed25519;
 pk=DzQWwMpUtJvSDuzprqvRdbrC72n4Sq8dW6cq3NRt2Mk=
X-Endpoint-Received: by B4 Relay for arina.kharlamova@mbzuai.ac.ae/20261123 with auth_id=1625
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

tas2552_probe() calls pm_runtime_put_sync_autosuspend() right after
pm_runtime_enable(), but nothing took a usage count reference before
it. Neither the I2C core nor the driver core holds one on the client
during probe, so the count is 0 and the runtime PM core prints
"Runtime PM usage count underflow!" on every probe. Before that check
was added in v5.19 the count went to -1 instead.

Remove the put. The device is active after probe as before, and
tas2552_component_probe() takes the first reference.

The error path after devm_snd_soc_register_component() made up for
the put with pm_runtime_get_noresume() and left runtime PM enabled.
Disable runtime PM there instead.

Fixes: 5df7f71d5cdf ("ASoC: tas2552: Support TI TAS2552 Amplifier")
Fixes: 7b3f5b207da5 ("ASoC: codecs: Fix runtime PM imbalance in tas2552_probe")
Signed-off-by: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
---
 sound/soc/codecs/tas2552.c | 3 +--
 1 file changed, 1 insertion(+), 2 deletions(-)

diff --git a/sound/soc/codecs/tas2552.c b/sound/soc/codecs/tas2552.c
index 7fda383043ed..0f0c6f1afde7 100644
--- a/sound/soc/codecs/tas2552.c
+++ b/sound/soc/codecs/tas2552.c
@@ -746,7 +746,6 @@ static int tas2552_probe(struct i2c_client *client)
 	pm_runtime_set_autosuspend_delay(&client->dev, 1000);
 	pm_runtime_use_autosuspend(&client->dev);
 	pm_runtime_enable(&client->dev);
-	pm_runtime_put_sync_autosuspend(&client->dev);
 
 	dev_set_drvdata(&client->dev, data);
 
@@ -755,7 +754,7 @@ static int tas2552_probe(struct i2c_client *client)
 				      tas2552_dai, ARRAY_SIZE(tas2552_dai));
 	if (ret < 0) {
 		dev_err(&client->dev, "Failed to register component: %d\n", ret);
-		pm_runtime_get_noresume(&client->dev);
+		pm_runtime_disable(&client->dev);
 	}
 
 	return ret;

-- 
Git-157)

