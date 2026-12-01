From: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
Date: Tue, 01 Dec 2026 23:23:33 +0400
Subject: [PATCH 2/6] ASoC: wm8903: Use devm_gpiochip_add_data() to add the
 GPIO chip
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261201-s2p-asoc-misc-v1-2-eda774714731@mbzuai.ac.ae>
References: <20261201-s2p-asoc-misc-v1-0-eda774714731@mbzuai.ac.ae>
In-Reply-To: <20261201-s2p-asoc-misc-v1-0-eda774714731@mbzuai.ac.ae>
To: Mark Brown <broonie@kernel.org>, Jaroslav Kysela <perex@perex.cz>, 
 Takashi Iwai <tiwai@suse.com>, Frank Li <Frank.Li@nxp.com>, 
 Sascha Hauer <s.hauer@pengutronix.de>, 
 Pengutronix Kernel Team <kernel@pengutronix.de>, 
 Fabio Estevam <festevam@gmail.com>, Shawn Guo <shawnguo@kernel.org>, 
 Heiko Stuebner <heiko@sntech.de>, Sugar Zhang <sugar.zhang@rock-chips.com>, 
 Thierry Reding <thierry.reding@kernel.org>, 
 Jonathan Hunter <jonathanh@nvidia.com>, Sameer Pujar <spujar@nvidia.com>, 
 Liam Girdwood <lgirdwood@gmail.com>
Cc: linux-sound@vger.kernel.org, patches@opensource.cirrus.com, 
 imx@lists.linux.dev, linux-arm-kernel@lists.infradead.org, 
 linux-rockchip@lists.infradead.org, linux-tegra@vger.kernel.org, 
 Wentao Liang <vulab@iscas.ac.cn>, 
 Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796153016; l=2051;
 i=arina.kharlamova@mbzuai.ac.ae; s=20261123; h=from:subject:message-id;
 bh=pw6+rM+4Yl9PHXZdHAYqC0ueuexL6mDYqQNgpllMBP8=;
 b=k6M2pzTHhnSPgbV5PCRlZjcHOXtWe/SEIetpJd9E3vq5L85VvkWKChpcSI/Sk33OHUlh/ByWR
 Bml0+f/QPGHAhpWVhFbto7y9qly3SiZZ58mcCOlf9Y6lTRTXWJVtgCW
X-Developer-Key: i=arina.kharlamova@mbzuai.ac.ae; a=ed25519;
 pk=DzQWwMpUtJvSDuzprqvRdbrC72n4Sq8dW6cq3NRt2Mk=
X-Endpoint-Received: by B4 Relay for arina.kharlamova@mbzuai.ac.ae/20261123 with auth_id=1625
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

wm8903_i2c_probe() adds the GPIO chip and can still fail after that,
when the interrupt cannot be requested or the component cannot be
registered. The error path only disables the regulators, so the chip
stays registered while devres frees the wm8903_priv structure that
contains it.

wm8903_init_gpio() also only logs a failure of gpiochip_add_data(), and
wm8903_i2c_remove() calls gpiochip_remove() regardless.

Add the chip with devm_gpiochip_add_data(). It is then removed on probe
failure and on unbind, before the regmap and the driver data are
released, and only if it was added.

Fixes: 0bf79ef2c303 ("ASoC: wm8903: init GPIOs during I2C probe not codec probe")
Fixes: 7cfe56172ac1 ("ASoC: wm8903: Expose GPIOs through gpiolib")
Signed-off-by: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
---
 sound/soc/codecs/wm8903.c | 12 +-----------
 1 file changed, 1 insertion(+), 11 deletions(-)

diff --git a/sound/soc/codecs/wm8903.c b/sound/soc/codecs/wm8903.c
index 065499f33d21..d47799209727 100644
--- a/sound/soc/codecs/wm8903.c
+++ b/sound/soc/codecs/wm8903.c
@@ -1891,23 +1891,14 @@ static void wm8903_init_gpio(struct wm8903_priv *wm8903)
 	else
 		wm8903->gpio_chip.base = -1;
 
-	ret = gpiochip_add_data(&wm8903->gpio_chip, wm8903);
+	ret = devm_gpiochip_add_data(wm8903->dev, &wm8903->gpio_chip, wm8903);
 	if (ret != 0)
 		dev_err(wm8903->dev, "Failed to add GPIOs: %d\n", ret);
 }
-
-static void wm8903_free_gpio(struct wm8903_priv *wm8903)
-{
-	gpiochip_remove(&wm8903->gpio_chip);
-}
 #else
 static void wm8903_init_gpio(struct wm8903_priv *wm8903)
 {
 }
-
-static void wm8903_free_gpio(struct wm8903_priv *wm8903)
-{
-}
 #endif
 
 static const struct snd_soc_component_driver soc_component_dev_wm8903 = {
@@ -2221,7 +2212,6 @@ static void wm8903_i2c_remove(struct i2c_client *client)
 			       wm8903->supplies);
 	if (client->irq)
 		free_irq(client->irq, wm8903);
-	wm8903_free_gpio(wm8903);
 }
 
 static const struct of_device_id wm8903_of_match[] = {

-- 
Git-157)

