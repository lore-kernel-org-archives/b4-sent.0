From: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
Date: Sun, 29 Nov 2026 11:29:10 +0400
Subject: [PATCH] ASoC: codecs: tlv320adc3xxx: Add the GPIO chip with devres
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261129-s2p-v05-v1-1-9a3802a163ee@mbzuai.ac.ae>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQ5AMBCF4avIrDVpp9HgKmJBDcYC6SAScXfF8
 kv+9y4QCkwCZXJBoIOFlznCpAn4sZkHUtxFA2p0xmChBFd16ExRa5wttEWb5xDrNVDP5/dU1b9
 lbyfy2zuH+34AZLs4OmsAAAA=
X-Change-ID: 20261129-s2p-v05-eb1639032388
To: Shenghao Ding <shenghao-ding@ti.com>, Kevin Lu <kevin-lu@ti.com>, 
 Baojun Xu <baojun.xu@ti.com>, Sen Wang <sen@ti.com>, 
 Liam Girdwood <lgirdwood@gmail.com>, Mark Brown <broonie@kernel.org>, 
 Jaroslav Kysela <perex@perex.cz>, Takashi Iwai <tiwai@suse.com>, 
 Ricard Wanderlof <ricardw@axis.com>
Cc: linux-sound@vger.kernel.org, 
 Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1795937351; l=2252;
 i=arina.kharlamova@mbzuai.ac.ae; s=20261123; h=from:subject:message-id;
 bh=oj5oIk/HFm4vllc5gDlY7YHdpmoWUW6GnI4nRAUSPbI=;
 b=OQlxb17P4ZZGfH+iXKqwNRs5UAl1yC2bXHKATFLY8SMo7KubagOd0yHDB9suEJf6eAH4pqkO8
 SGe8GN6ANB7ApdKmPPo8bbx54c+8Qh51E1c5NiDo20gWhoSTD815Rc/
X-Developer-Key: i=arina.kharlamova@mbzuai.ac.ae; a=ed25519;
 pk=DzQWwMpUtJvSDuzprqvRdbrC72n4Sq8dW6cq3NRt2Mk=
X-Endpoint-Received: by B4 Relay for arina.kharlamova@mbzuai.ac.ae/20261123 with auth_id=1625
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

adc3xxx_init_gpio() adds the GPIO chip with gpiochip_add_data() and
only logs a failure, and the probe error path after a failed
snd_soc_register_component() does not remove the chip. In the first
case remove calls gpiochip_remove() on a chip that was never added; in
the second the chip stays registered with its data in the devres
allocated struct adc3xxx, which is freed when probe fails.

Add the chip with devm_gpiochip_add_data() so that it is removed on
probe failure and on unbind, and drop adc3xxx_free_gpio().

Fixes: e9a3b57efd28 ("ASoC: codec: tlv320adc3xxx: New codec driver")
Signed-off-by: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
---
Found by the spec2patch formal prover, with the help of an AI coding
assistant (Claude); I reviewed the analysis and the fix.
---
 sound/soc/codecs/tlv320adc3xxx.c | 10 +---------
 1 file changed, 1 insertion(+), 9 deletions(-)

diff --git a/sound/soc/codecs/tlv320adc3xxx.c b/sound/soc/codecs/tlv320adc3xxx.c
index 74051795dbe5..286c5f4caf9f 100644
--- a/sound/soc/codecs/tlv320adc3xxx.c
+++ b/sound/soc/codecs/tlv320adc3xxx.c
@@ -1057,13 +1057,6 @@ static const struct gpio_chip adc3xxx_gpio_chip = {
 	.can_sleep		= 1,
 };
 
-static void adc3xxx_free_gpio(struct adc3xxx *adc3xxx)
-{
-#ifdef CONFIG_GPIOLIB
-	gpiochip_remove(&adc3xxx->gpio_chip);
-#endif
-}
-
 static void adc3xxx_init_gpio(struct adc3xxx *adc3xxx)
 {
 	int gpio, micbias;
@@ -1074,7 +1067,7 @@ static void adc3xxx_init_gpio(struct adc3xxx *adc3xxx)
 	adc3xxx->gpio_chip.parent = adc3xxx->dev;
 	adc3xxx->gpio_chip.base = -1;
 
-	ret = gpiochip_add_data(&adc3xxx->gpio_chip, adc3xxx);
+	ret = devm_gpiochip_add_data(adc3xxx->dev, &adc3xxx->gpio_chip, adc3xxx);
 	if (ret)
 		dev_err(adc3xxx->dev, "Failed to add gpios: %d\n", ret);
 
@@ -1508,7 +1501,6 @@ static void adc3xxx_i2c_remove(struct i2c_client *client)
 	struct adc3xxx *adc3xxx = i2c_get_clientdata(client);
 
 	clk_disable_unprepare(adc3xxx->mclk);
-	adc3xxx_free_gpio(adc3xxx);
 	snd_soc_unregister_component(&client->dev);
 }
 

---
base-commit: 25faec9ce61c01fb45abf812a222c5b43c3cd5c5
change-id: 20261129-s2p-v05-eb1639032388

Best regards,
--  
Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>

