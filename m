From: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
Date: Tue, 01 Dec 2026 23:24:52 +0400
Subject: [PATCH 3/6] ASoC: codecs: aw88081: Free firmware copy on component
 remove
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261201-awinic-reprobe-v1-3-febeb9df7d6a@mbzuai.ac.ae>
References: <20261201-awinic-reprobe-v1-0-febeb9df7d6a@mbzuai.ac.ae>
In-Reply-To: <20261201-awinic-reprobe-v1-0-febeb9df7d6a@mbzuai.ac.ae>
To: Jaroslav Kysela <perex@perex.cz>, Takashi Iwai <tiwai@suse.com>, 
 Weidong Wang <wangweidong.a@awinic.com>, 
 anish kumar <yesanishhere@gmail.com>, Liam Girdwood <lgirdwood@gmail.com>, 
 Mark Brown <broonie@kernel.org>
Cc: linux-sound@vger.kernel.org, Marco Giunta <marco_giunta@outlook.it>, 
 Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796153095; l=2292;
 i=arina.kharlamova@mbzuai.ac.ae; s=20261123; h=from:subject:message-id;
 bh=Xcp2sZGo0USs7QrCbcOwV9JKZNrUaWjqkRppGmgqExM=;
 b=9bIdb8zy/VSDLTUbuvi0nsCEvMpkYrjCXGMZlEoHpbVnQX0RU4Y+IaIGNs50u9b7zoizkKBcd
 JK8vnPbpMRLA0xUoiEus0M6Wdb5CcIpcba76452cMJTzpiBrYiQ8t6x
X-Developer-Key: i=arina.kharlamova@mbzuai.ac.ae; a=ed25519;
 pk=DzQWwMpUtJvSDuzprqvRdbrC72n4Sq8dW6cq3NRt2Mk=
X-Endpoint-Received: by B4 Relay for arina.kharlamova@mbzuai.ac.ae/20261123 with auth_id=1625
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

aw88081_codec_probe() copies the firmware file into a buffer allocated
with devm_kzalloc_flex() on the I2C device. The component probe runs
on every card bind, but the buffer is freed only when the I2C device
is unbound, so each card bind leaves another copy allocated.

The copy has to stay while the component is bound, because the profile
descriptors point into it. Allocate it with kzalloc_flex() and free it
in aw88081_codec_remove(), after the start work is cancelled, and when
the component probe fails.

Fixes: 88264e4f0b66 ("ASoC: codecs: Add aw88081 amplifier driver")
Signed-off-by: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
---
 sound/soc/codecs/aw88081.c | 11 ++++++++---
 1 file changed, 8 insertions(+), 3 deletions(-)

diff --git a/sound/soc/codecs/aw88081.c b/sound/soc/codecs/aw88081.c
index 3bb59ca701fa..365c93ce3095 100644
--- a/sound/soc/codecs/aw88081.c
+++ b/sound/soc/codecs/aw88081.c
@@ -11,6 +11,7 @@
 #include <linux/firmware.h>
 #include <linux/i2c.h>
 #include <linux/regmap.h>
+#include <linux/slab.h>
 #include <sound/soc.h>
 #include "aw88081.h"
 #include "aw88395/aw88395_device.h"
@@ -1146,8 +1147,7 @@ static int aw88081_request_firmware_file(struct aw88081 *aw88081)
 	dev_dbg(aw88081->aw_pa->dev, "loaded %s - size: %zu\n",
 			AW88081_ACF_FILE, cont ? cont->size : 0);
 
-	aw_cfg = devm_kzalloc_flex(aw88081->aw_pa->dev, *aw_cfg, data,
-				   cont->size);
+	aw_cfg = kzalloc_flex(*aw_cfg, data, cont->size);
 	if (!aw_cfg)
 		return -ENOMEM;
 
@@ -1211,8 +1211,11 @@ static int aw88081_codec_probe(struct snd_soc_component *component)
 	INIT_DELAYED_WORK(&aw88081->start_work, aw88081_startup_work);
 
 	ret = aw88081_request_firmware_file(aw88081);
-	if (ret)
+	if (ret) {
 		dev_err(aw88081->aw_pa->dev, "%s: request firmware failed\n", __func__);
+		kfree(aw88081->aw_cfg);
+		aw88081->aw_cfg = NULL;
+	}
 
 	return ret;
 }
@@ -1222,6 +1225,8 @@ static void aw88081_codec_remove(struct snd_soc_component *aw_codec)
 	struct aw88081 *aw88081 = snd_soc_component_get_drvdata(aw_codec);
 
 	cancel_delayed_work_sync(&aw88081->start_work);
+	kfree(aw88081->aw_cfg);
+	aw88081->aw_cfg = NULL;
 }
 
 static const struct snd_soc_component_driver soc_codec_dev_aw88081 = {

-- 
Git-157)

