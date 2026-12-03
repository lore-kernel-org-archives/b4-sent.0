From: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
Date: Thu, 03 Dec 2026 15:12:34 +0400
Subject: [PATCH v2 2/2] ASoC: tas2552: Enable the supplies in the I2C probe
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261203-tas2552-rpm-v2-2-7292beb88b1f@mbzuai.ac.ae>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796296374; l=2887;
 i=arina.kharlamova@mbzuai.ac.ae; s=20261123; h=from:subject:message-id;
 bh=qkOf0957NvRajKkpUB0s4HpZfPQdoJ5D+coBtwn42Pk=;
 b=9EHs9Dik1nB57Gfb4zwcQGf6f1JFxXj9/sl87rpi/b/ffTQqpo2y6D4kiJgYgVjn0l/bXy6fF
 WMJFFBb8xJ7AUaC+1ORGJu76xoMGnMMXLWk5U0gpNEHZD0E7d8I++Nh
X-Developer-Key: i=arina.kharlamova@mbzuai.ac.ae; a=ed25519;
 pk=DzQWwMpUtJvSDuzprqvRdbrC72n4Sq8dW6cq3NRt2Mk=
X-Endpoint-Received: by B4 Relay for arina.kharlamova@mbzuai.ac.ae/20261123 with auth_id=1625
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

tas2552_component_probe() enables the supplies, but
tas2552_component_remove() never disables them. Each card unbind and
rebind raises the regulator enable count by one, the supplies stay on
after the card is gone, and unbinding the codec then hits the
WARN_ON() in _regulator_put().

Disabling them in tas2552_component_remove() is not enough. The device
is still runtime active there, and the runtime PM callbacks access the
chip over I2C both after the card is removed and when the codec is
unbound.

Enable the supplies in the I2C probe instead and disable them from a
devm action, as max98396 and da7213 do. The supplies then stay on while
the driver is bound, except across system suspend with a card bound,
and runtime PM keeps controlling only the enable GPIO and the register
cache.

Fixes: 5df7f71d5cdf ("ASoC: tas2552: Support TI TAS2552 Amplifier")
Signed-off-by: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
---
 sound/soc/codecs/tas2552.c | 30 +++++++++++++++++++-----------
 1 file changed, 19 insertions(+), 11 deletions(-)

diff --git a/sound/soc/codecs/tas2552.c b/sound/soc/codecs/tas2552.c
index 0f0c6f1afde7..af270acfd74f 100644
--- a/sound/soc/codecs/tas2552.c
+++ b/sound/soc/codecs/tas2552.c
@@ -596,15 +596,6 @@ static int tas2552_component_probe(struct snd_soc_component *component)
 
 	tas2552->component = component;
 
-	ret = regulator_bulk_enable(ARRAY_SIZE(tas2552->supplies),
-				    tas2552->supplies);
-
-	if (ret != 0) {
-		dev_err(component->dev, "Failed to enable supplies: %d\n",
-			ret);
-		return ret;
-	}
-
 	gpiod_set_value_cansleep(tas2552->enable_gpio, 1);
 
 	ret = pm_runtime_resume_and_get(component->dev);
@@ -632,8 +623,6 @@ probe_fail:
 	pm_runtime_put_noidle(component->dev);
 	gpiod_set_value_cansleep(tas2552->enable_gpio, 0);
 
-	regulator_bulk_disable(ARRAY_SIZE(tas2552->supplies),
-					tas2552->supplies);
 	return ret;
 }
 
@@ -706,6 +695,14 @@ static const struct regmap_config tas2552_regmap_config = {
 	.cache_type = REGCACHE_RBTREE,
 };
 
+static void tas2552_disable_supplies(void *data)
+{
+	struct tas2552_data *tas2552 = data;
+
+	regulator_bulk_disable(ARRAY_SIZE(tas2552->supplies),
+			       tas2552->supplies);
+}
+
 static int tas2552_probe(struct i2c_client *client)
 {
 	struct device *dev;
@@ -742,6 +739,17 @@ static int tas2552_probe(struct i2c_client *client)
 		return ret;
 	}
 
+	ret = regulator_bulk_enable(ARRAY_SIZE(data->supplies),
+				    data->supplies);
+	if (ret != 0) {
+		dev_err(dev, "Failed to enable supplies: %d\n", ret);
+		return ret;
+	}
+
+	ret = devm_add_action_or_reset(dev, tas2552_disable_supplies, data);
+	if (ret)
+		return ret;
+
 	pm_runtime_set_active(&client->dev);
 	pm_runtime_set_autosuspend_delay(&client->dev, 1000);
 	pm_runtime_use_autosuspend(&client->dev);

-- 
Git-157)

