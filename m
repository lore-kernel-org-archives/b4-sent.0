From: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
Date: Tue, 01 Dec 2026 23:24:51 +0400
Subject: [PATCH 2/6] ASoC: codecs: aw87390: Free firmware copy on component
 remove
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261201-awinic-reprobe-v1-2-febeb9df7d6a@mbzuai.ac.ae>
References: <20261201-awinic-reprobe-v1-0-febeb9df7d6a@mbzuai.ac.ae>
In-Reply-To: <20261201-awinic-reprobe-v1-0-febeb9df7d6a@mbzuai.ac.ae>
To: Jaroslav Kysela <perex@perex.cz>, Takashi Iwai <tiwai@suse.com>, 
 Weidong Wang <wangweidong.a@awinic.com>, 
 anish kumar <yesanishhere@gmail.com>, Liam Girdwood <lgirdwood@gmail.com>, 
 Mark Brown <broonie@kernel.org>
Cc: linux-sound@vger.kernel.org, Marco Giunta <marco_giunta@outlook.it>, 
 Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796153095; l=2672;
 i=arina.kharlamova@mbzuai.ac.ae; s=20261123; h=from:subject:message-id;
 bh=Uhuew/1xhEhPA05ZnE2Js6MJosFbPlUueKJVuKWuBcs=;
 b=/7FL3GQoHe9HAaPZkySyzFVj06OeRyLJ7HJGTlC8XNOAThaQaBep8V8pw+H5yT25+woLqxNv3
 6AQkhzuJIAPBQdTaXmVrK14wy9KOnXGayFl7fMmmZvsQCvXiWGdXR3R
X-Developer-Key: i=arina.kharlamova@mbzuai.ac.ae; a=ed25519;
 pk=DzQWwMpUtJvSDuzprqvRdbrC72n4Sq8dW6cq3NRt2Mk=
X-Endpoint-Received: by B4 Relay for arina.kharlamova@mbzuai.ac.ae/20261123 with auth_id=1625
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

aw87390_codec_probe() copies the firmware file into a buffer allocated
with devm_kzalloc_flex() on the I2C device. The component probe runs
on every card bind, but the buffer is freed only when the I2C device
is unbound, so each card bind leaves another copy allocated.

The copy has to stay while the component is bound, because the profile
descriptors point into it. Allocate it with kzalloc_flex() and free it
in a new component remove callback and when the component probe fails.

Fixes: 4717636f3fc2 ("ASoC: codecs: Add aw87390 amplifier driver")
Signed-off-by: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
---
 sound/soc/codecs/aw87390.c | 18 +++++++++++++++---
 1 file changed, 15 insertions(+), 3 deletions(-)

diff --git a/sound/soc/codecs/aw87390.c b/sound/soc/codecs/aw87390.c
index 56fc403670d0..d7691b9514d5 100644
--- a/sound/soc/codecs/aw87390.c
+++ b/sound/soc/codecs/aw87390.c
@@ -11,6 +11,7 @@
 #include <linux/i2c.h>
 #include <linux/firmware.h>
 #include <linux/regmap.h>
+#include <linux/slab.h>
 #include <sound/soc.h>
 #include "aw87390.h"
 #include "aw88395/aw88395_data_type.h"
@@ -261,8 +262,7 @@ static int aw87390_request_firmware_file(struct aw87390 *aw87390)
 	dev_dbg(aw87390->aw_pa->dev, "loaded %s - size: %zu\n",
 			AW87390_ACF_FILE, cont ? cont->size : 0);
 
-	aw87390->aw_cfg = devm_kzalloc_flex(aw87390->aw_pa->dev,
-					    *aw87390->aw_cfg, data, cont->size);
+	aw87390->aw_cfg = kzalloc_flex(*aw87390->aw_cfg, data, cont->size);
 	if (!aw87390->aw_cfg)
 		return -ENOMEM;
 
@@ -372,13 +372,24 @@ static int aw87390_codec_probe(struct snd_soc_component *component)
 	int ret;
 
 	ret = aw87390_request_firmware_file(aw87390);
-	if (ret)
+	if (ret) {
+		kfree(aw87390->aw_cfg);
+		aw87390->aw_cfg = NULL;
 		return dev_err_probe(aw87390->aw_pa->dev, ret,
 				"aw87390_request_firmware_file failed\n");
+	}
 
 	return 0;
 }
 
+static void aw87390_codec_remove(struct snd_soc_component *component)
+{
+	struct aw87390 *aw87390 = snd_soc_component_get_drvdata(component);
+
+	kfree(aw87390->aw_cfg);
+	aw87390->aw_cfg = NULL;
+}
+
 /*
  * Firmware typically is used to load the sequence of init commands,
  * however for the Anbernic RG-DS we don't have a firmware file just
@@ -455,6 +466,7 @@ static int aw87391_rgds_codec_probe(struct snd_soc_component *component)
 
 static const struct snd_soc_component_driver soc_codec_dev_aw87390 = {
 	.probe = aw87390_codec_probe,
+	.remove = aw87390_codec_remove,
 	.dapm_widgets = aw87390_dapm_widgets,
 	.num_dapm_widgets = ARRAY_SIZE(aw87390_dapm_widgets),
 	.dapm_routes = aw87390_dapm_routes,

-- 
Git-157)

