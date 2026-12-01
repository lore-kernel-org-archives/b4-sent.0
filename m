From: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
Date: Tue, 01 Dec 2026 23:24:55 +0400
Subject: [PATCH 6/6] ASoC: codecs: aw88399: Free firmware copy on component
 remove
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261201-awinic-reprobe-v1-6-febeb9df7d6a@mbzuai.ac.ae>
References: <20261201-awinic-reprobe-v1-0-febeb9df7d6a@mbzuai.ac.ae>
In-Reply-To: <20261201-awinic-reprobe-v1-0-febeb9df7d6a@mbzuai.ac.ae>
To: Jaroslav Kysela <perex@perex.cz>, Takashi Iwai <tiwai@suse.com>, 
 Weidong Wang <wangweidong.a@awinic.com>, 
 anish kumar <yesanishhere@gmail.com>, Liam Girdwood <lgirdwood@gmail.com>, 
 Mark Brown <broonie@kernel.org>
Cc: linux-sound@vger.kernel.org, Marco Giunta <marco_giunta@outlook.it>, 
 Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796153096; l=1858;
 i=arina.kharlamova@mbzuai.ac.ae; s=20261123; h=from:subject:message-id;
 bh=/99Lf5ninJkl+DMvuPkeckErr8GN2mnXrpdTu8O3lMs=;
 b=odqFCjN0sgFYCWww9a64gkkiyOGU5NFmznPXzR4mibCceCg5wDNwxNenDC3DOOo/Wb1O3egaZ
 1LKBZrG/Uf5BsF6snyD/MNbdOY0xfe2DuZaf7GIF6bJOKrUyvFgw/pX
X-Developer-Key: i=arina.kharlamova@mbzuai.ac.ae; a=ed25519;
 pk=DzQWwMpUtJvSDuzprqvRdbrC72n4Sq8dW6cq3NRt2Mk=
X-Endpoint-Received: by B4 Relay for arina.kharlamova@mbzuai.ac.ae/20261123 with auth_id=1625
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

aw88399_codec_probe() calls aw88399_request_firmware_file(), which
copies the firmware file into a buffer allocated with
devm_kzalloc_flex() on the I2C device. The component probe runs on
every card bind, but the buffer is freed only when the I2C device is
unbound, so each card bind leaves another copy allocated.

The copy has to stay while the component is bound, because the profile
descriptors point into it. The allocation is in the library shared
with the HDA driver, so keep it and release the buffer with
devm_kfree() in aw88399_codec_remove(), after the start work is
cancelled, and when the component probe fails.

Fixes: 8ade6cc7e261 ("ASoC: codecs: Add aw88399 amplifier driver")
Signed-off-by: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
---
 sound/soc/codecs/aw88399.c | 7 ++++++-
 1 file changed, 6 insertions(+), 1 deletion(-)

diff --git a/sound/soc/codecs/aw88399.c b/sound/soc/codecs/aw88399.c
index 28a9803a693f..1050c56497d6 100644
--- a/sound/soc/codecs/aw88399.c
+++ b/sound/soc/codecs/aw88399.c
@@ -728,8 +728,11 @@ static int aw88399_codec_probe(struct snd_soc_component *component)
 	INIT_DELAYED_WORK(&aw88399->start_work, aw88399_startup_work);
 
 	ret = aw88399_request_firmware_file(aw88399, AW88399_ACF_FILE);
-	if (ret)
+	if (ret) {
 		dev_err(aw88399->aw_pa->dev, "%s failed\n", __func__);
+		devm_kfree(aw88399->aw_pa->dev, aw88399->aw_cfg);
+		aw88399->aw_cfg = NULL;
+	}
 
 	return ret;
 }
@@ -739,6 +742,8 @@ static void aw88399_codec_remove(struct snd_soc_component *aw_codec)
 	struct aw88399 *aw88399 = snd_soc_component_get_drvdata(aw_codec);
 
 	cancel_delayed_work_sync(&aw88399->start_work);
+	devm_kfree(aw88399->aw_pa->dev, aw88399->aw_cfg);
+	aw88399->aw_cfg = NULL;
 }
 
 static const struct snd_soc_component_driver soc_codec_dev_aw88399 = {

-- 
Git-157)

