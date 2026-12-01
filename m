From: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
Date: Tue, 01 Dec 2026 23:24:53 +0400
Subject: [PATCH 4/6] ASoC: codecs: aw88261: Free firmware copy on component
 remove
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261201-awinic-reprobe-v1-4-febeb9df7d6a@mbzuai.ac.ae>
References: <20261201-awinic-reprobe-v1-0-febeb9df7d6a@mbzuai.ac.ae>
In-Reply-To: <20261201-awinic-reprobe-v1-0-febeb9df7d6a@mbzuai.ac.ae>
To: Jaroslav Kysela <perex@perex.cz>, Takashi Iwai <tiwai@suse.com>, 
 Weidong Wang <wangweidong.a@awinic.com>, 
 anish kumar <yesanishhere@gmail.com>, Liam Girdwood <lgirdwood@gmail.com>, 
 Mark Brown <broonie@kernel.org>
Cc: linux-sound@vger.kernel.org, Marco Giunta <marco_giunta@outlook.it>, 
 Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796153096; l=3002;
 i=arina.kharlamova@mbzuai.ac.ae; s=20261123; h=from:subject:message-id;
 bh=Hap9J/jxWmpJOTtx4v62PNj+rwrM9yyI0EfSwn2tiao=;
 b=HVFUcqNBbKwyng/4n/Xo/bVGcVcBWZC0kEYdCxCOwjk3rg8vkaecKGfIFaI/hnMd9bguD3224
 5n0jyXQC/NhBm5b1kPX6Apo9I8LVKfpmpL08lsgTabYcqI4oUR2t2wD
X-Developer-Key: i=arina.kharlamova@mbzuai.ac.ae; a=ed25519;
 pk=DzQWwMpUtJvSDuzprqvRdbrC72n4Sq8dW6cq3NRt2Mk=
X-Endpoint-Received: by B4 Relay for arina.kharlamova@mbzuai.ac.ae/20261123 with auth_id=1625
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

aw88261_codec_probe() copies the firmware file into a buffer allocated
with devm_kzalloc_flex() on the I2C device. The component probe runs
on every card bind, but the buffer is freed only when the I2C device
is unbound, so each card bind leaves another copy allocated.

The copy has to stay while the component is bound, because the profile
descriptors point into it. Allocate it with kzalloc_flex() and free it
in a new component remove callback and on the error paths of the
component probe.

Fixes: 028a2ae25691 ("ASoC: codecs: Add aw88261 amplifier driver")
Signed-off-by: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
---
 sound/soc/codecs/aw88261.c | 33 ++++++++++++++++++++++++++-------
 1 file changed, 26 insertions(+), 7 deletions(-)

diff --git a/sound/soc/codecs/aw88261.c b/sound/soc/codecs/aw88261.c
index d4db919d8a2d..a219d78060dd 100644
--- a/sound/soc/codecs/aw88261.c
+++ b/sound/soc/codecs/aw88261.c
@@ -14,6 +14,7 @@
 #include <linux/bitops.h>
 #include <linux/regmap.h>
 #include <linux/regulator/consumer.h>
+#include <linux/slab.h>
 #include <sound/soc.h>
 #include <sound/pcm_params.h>
 #include <sound/tlv.h>
@@ -1197,8 +1198,7 @@ static int aw88261_request_firmware_file(struct aw88261 *aw88261)
 	dev_info(aw88261->aw_pa->dev, "loaded %s - size: %zu\n",
 			fw_name, cont ? cont->size : 0);
 
-	aw_cfg = devm_kzalloc_flex(aw88261->aw_pa->dev, *aw_cfg, data,
-				   cont->size);
+	aw_cfg = kzalloc_flex(*aw_cfg, data, cont->size);
 	if (!aw_cfg)
 		return -ENOMEM;
 
@@ -1230,30 +1230,49 @@ static int aw88261_codec_probe(struct snd_soc_component *component)
 	int ret;
 
 	ret = aw88261_request_firmware_file(aw88261);
-	if (ret)
-		return dev_err_probe(aw88261->aw_pa->dev, ret,
-				"aw88261_request_firmware_file failed\n");
+	if (ret) {
+		dev_err_probe(aw88261->aw_pa->dev, ret,
+			      "aw88261_request_firmware_file failed\n");
+		goto err_free_cfg;
+	}
 
 	/* add widgets */
 	ret = snd_soc_dapm_new_controls(dapm, aw88261_dapm_widgets,
 							ARRAY_SIZE(aw88261_dapm_widgets));
 	if (ret)
-		return ret;
+		goto err_free_cfg;
 
 	/* add route */
 	ret = snd_soc_dapm_add_routes(dapm, aw88261_audio_map,
 							ARRAY_SIZE(aw88261_audio_map));
 	if (ret)
-		return ret;
+		goto err_free_cfg;
 
 	ret = snd_soc_add_component_controls(component, aw88261_controls,
 							ARRAY_SIZE(aw88261_controls));
+	if (ret)
+		goto err_free_cfg;
+
+	return 0;
+
+err_free_cfg:
+	kfree(aw88261->aw_cfg);
+	aw88261->aw_cfg = NULL;
 
 	return ret;
 }
 
+static void aw88261_codec_remove(struct snd_soc_component *component)
+{
+	struct aw88261 *aw88261 = snd_soc_component_get_drvdata(component);
+
+	kfree(aw88261->aw_cfg);
+	aw88261->aw_cfg = NULL;
+}
+
 static const struct snd_soc_component_driver soc_codec_dev_aw88261 = {
 	.probe = aw88261_codec_probe,
+	.remove = aw88261_codec_remove,
 };
 
 static void aw88261_parse_channel_dt(struct aw88261 *aw88261)

-- 
Git-157)

