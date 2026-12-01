From: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
Date: Tue, 01 Dec 2026 23:22:52 +0400
Subject: [PATCH 2/3] ASoC: codecs: es8375: Disable core supplies on unbind
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261201-s2p-asoc-es-v1-2-a628a12e89ad@mbzuai.ac.ae>
References: <20261201-s2p-asoc-es-v1-0-a628a12e89ad@mbzuai.ac.ae>
In-Reply-To: <20261201-s2p-asoc-es-v1-0-a628a12e89ad@mbzuai.ac.ae>
To: Liam Girdwood <lgirdwood@gmail.com>, Mark Brown <broonie@kernel.org>, 
 Jaroslav Kysela <perex@perex.cz>, Takashi Iwai <tiwai@suse.com>, 
 Binbin Zhou <zhoubinbin@loongson.cn>, Zhang Yi <zhangyi@everest-semi.com>, 
 David Yang <yangxiaohua@everest-semi.com>
Cc: linux-sound@vger.kernel.org, 
 Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796152973; l=1898;
 i=arina.kharlamova@mbzuai.ac.ae; s=20261123; h=from:subject:message-id;
 bh=7tWVoxCFyTLAzaafC73HUICIfYvS9ndetDbZJNLhfZU=;
 b=WrFV4zLbAjI+QqrFGrcr4UupGD7IH2ZMws6EZ0cuuqpouJpILeWhO9QZQjbprBvlvzmTPbwvu
 ur+kC3b7IO0DnVBj4Egd242xNf7w0mROxOZG+quR07trl3dVL+xTIml
X-Developer-Key: i=arina.kharlamova@mbzuai.ac.ae; a=ed25519;
 pk=DzQWwMpUtJvSDuzprqvRdbrC72n4Sq8dW6cq3NRt2Mk=
X-Endpoint-Received: by B4 Relay for arina.kharlamova@mbzuai.ac.ae/20261123 with auth_id=1625
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

es8375_read_device_properities() enables the vddd and vdda supplies and
only es8375_i2c_shutdown() disables them. The driver has no remove
callback, so the supplies are still enabled when the i2c device is
unbound or when devm_snd_soc_register_component() fails in probe. The
devres release of devm_regulator_bulk_get() then puts regulators that
are still enabled and hits the WARN_ON() in _regulator_put().

Add a devres action that disables the supplies. It is registered before
the component, so it runs after the component is unregistered and
before the regulators are put.

The mclk enable is not touched. es8375_set_bias_level() drops it on the
first transition to SND_SOC_BIAS_STANDBY after a card is bound, so a
disable on unbind would not be balanced.

Fixes: de2b3119f9f7 ("ASoC: codecs: add support for ES8375")
Signed-off-by: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
---
 sound/soc/codecs/es8375.c | 13 +++++++++++++
 1 file changed, 13 insertions(+)

diff --git a/sound/soc/codecs/es8375.c b/sound/soc/codecs/es8375.c
index 7bb6c8d3a778..14361e5fcab5 100644
--- a/sound/soc/codecs/es8375.c
+++ b/sound/soc/codecs/es8375.c
@@ -662,6 +662,13 @@ static struct snd_soc_component_driver es8375_codec_driver = {
 	.suspend_bias_off = 1,
 };
 
+static void es8375_disable_supplies(void *data)
+{
+	struct es8375_priv *es8375 = data;
+
+	regulator_bulk_disable(ARRAY_SIZE(es8375_core_supplies), es8375->core_supply);
+}
+
 static int es8375_read_device_properities(struct device *dev, struct es8375_priv *es8375)
 {
 	int ret, i;
@@ -698,6 +705,12 @@ static int es8375_read_device_properities(struct device *dev, struct es8375_priv
 		return ret;
 	}
 
+	ret = devm_add_action_or_reset(dev, es8375_disable_supplies, es8375);
+	if (ret) {
+		clk_disable_unprepare(es8375->mclk);
+		return ret;
+	}
+
 	return 0;
 }
 

-- 
Git-157)

