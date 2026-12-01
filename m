From: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
Date: Tue, 01 Dec 2026 23:24:54 +0400
Subject: [PATCH 5/6] ASoC: codecs: aw88166: Free firmware copy on component
 remove
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261201-awinic-reprobe-v1-5-febeb9df7d6a@mbzuai.ac.ae>
References: <20261201-awinic-reprobe-v1-0-febeb9df7d6a@mbzuai.ac.ae>
In-Reply-To: <20261201-awinic-reprobe-v1-0-febeb9df7d6a@mbzuai.ac.ae>
To: Jaroslav Kysela <perex@perex.cz>, Takashi Iwai <tiwai@suse.com>, 
 Weidong Wang <wangweidong.a@awinic.com>, 
 anish kumar <yesanishhere@gmail.com>, Liam Girdwood <lgirdwood@gmail.com>, 
 Mark Brown <broonie@kernel.org>
Cc: linux-sound@vger.kernel.org, Marco Giunta <marco_giunta@outlook.it>, 
 Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796153096; l=2310;
 i=arina.kharlamova@mbzuai.ac.ae; s=20261123; h=from:subject:message-id;
 bh=4VJUOFL36bRvYu7I9HBciIIYl9+6NVDm+CgxoDa8SqU=;
 b=HcYRwjg9v6gzQqsZyhJD0CyL6iVT0ZzbHd1EtxaCK7Q/KbL94IdEEtFf6iXQ+6ftPQuFS8RyF
 M+y0S0oOZnFAp3kq6Y8ArwSV94+nxB7lkfyIdq05RfwJ4iJRkldHpex
X-Developer-Key: i=arina.kharlamova@mbzuai.ac.ae; a=ed25519;
 pk=DzQWwMpUtJvSDuzprqvRdbrC72n4Sq8dW6cq3NRt2Mk=
X-Endpoint-Received: by B4 Relay for arina.kharlamova@mbzuai.ac.ae/20261123 with auth_id=1625
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

aw88166_codec_probe() copies the firmware file into a buffer allocated
with devm_kzalloc_flex() on the I2C device. The component probe runs
on every card bind, but the buffer is freed only when the I2C device
is unbound, so each card bind leaves another copy allocated.

The copy has to stay while the component is bound, because the profile
descriptors point into it. Allocate it with kzalloc_flex() and free it
in aw88166_codec_remove(), after the start work is cancelled, and when
the component probe fails.

Fixes: 94e412c28e61 ("ASoC: codecs: Add aw88166 amplifier driver")
Signed-off-by: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
---
 sound/soc/codecs/aw88166.c | 11 ++++++++---
 1 file changed, 8 insertions(+), 3 deletions(-)

diff --git a/sound/soc/codecs/aw88166.c b/sound/soc/codecs/aw88166.c
index 319aac057d44..6b64442e704f 100644
--- a/sound/soc/codecs/aw88166.c
+++ b/sound/soc/codecs/aw88166.c
@@ -14,6 +14,7 @@
 #include <linux/i2c.h>
 #include <linux/minmax.h>
 #include <linux/regmap.h>
+#include <linux/slab.h>
 #include <sound/soc.h>
 #include "aw88166.h"
 #include "aw88395/aw88395_device.h"
@@ -1588,8 +1589,7 @@ static int aw88166_request_firmware_file(struct aw88166 *aw88166)
 	dev_dbg(aw88166->aw_pa->dev, "loaded %s - size: %zu\n",
 			fw_name, cont ? cont->size : 0);
 
-	aw88166->aw_cfg = devm_kzalloc_flex(aw88166->aw_pa->dev,
-					    *aw88166->aw_cfg, data, cont->size);
+	aw88166->aw_cfg = kzalloc_flex(*aw88166->aw_cfg, data, cont->size);
 	if (!aw88166->aw_cfg)
 		return -ENOMEM;
 
@@ -1674,8 +1674,11 @@ static int aw88166_codec_probe(struct snd_soc_component *component)
 	INIT_DELAYED_WORK(&aw88166->start_work, aw88166_startup_work);
 
 	ret = aw88166_request_firmware_file(aw88166);
-	if (ret)
+	if (ret) {
 		dev_err(aw88166->aw_pa->dev, "%s failed\n", __func__);
+		kfree(aw88166->aw_cfg);
+		aw88166->aw_cfg = NULL;
+	}
 
 	return ret;
 }
@@ -1685,6 +1688,8 @@ static void aw88166_codec_remove(struct snd_soc_component *aw_codec)
 	struct aw88166 *aw88166 = snd_soc_component_get_drvdata(aw_codec);
 
 	cancel_delayed_work_sync(&aw88166->start_work);
+	kfree(aw88166->aw_cfg);
+	aw88166->aw_cfg = NULL;
 }
 
 static const struct snd_soc_component_driver soc_codec_dev_aw88166 = {

-- 
Git-157)

