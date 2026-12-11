From: Valery Teslenko <teslenko.70@mail.ru>
Date: Fri, 11 Dec 2026 21:33:43 +0400
Subject: [PATCH] ASoC: amd: acp3x-es83xx: Add HP GPIO active-low quirk for
 Huawei BOM-WXX9
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261211-for-next-v1-1-17a958c7598f@mail.ru>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQqAIBCF4avIrBMcFyFdJVqUjTUtNNQiCO+e1
 fKD/70bEkWmBJ24IdLJiYOvwEaAXUe/kOS5GrTSLWpE6UKUnq4slVbGoZoNEkLN90iOr++qH36
 nY9rI5ncPpTwe/GP3bAAAAA==
X-Change-ID: 20261211-for-next-0208f10d81e1
To: Vijendar Mukunda <Vijendar.Mukunda@amd.com>, 
 Venkata Prasad Potturu <venkataprasad.potturu@amd.com>, 
 Liam Girdwood <lgirdwood@gmail.com>, Mark Brown <broonie@kernel.org>, 
 Jaroslav Kysela <perex@perex.cz>, Takashi Iwai <tiwai@suse.com>
Cc: linux-sound@vger.kernel.org, Valery Teslenko <teslenko.70@mail.ru>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797010431; l=2093;
 i=teslenko.70@mail.ru; s=20261211; h=from:subject:message-id;
 bh=VJkIaW5nXWP4sdODftttfPj2YO6JfcAxu43PeGqkEvs=;
 b=CbNB47jv2DLW6t1liqs+CwEvQkvLX0E3WZcHcKTipfiHizirDZxS66Bzcjc7I2okEIejE8wXV
 8bw5ip+xroKCuI/vOyBJOhE/ZdtaApjds6ttznOD5QgOgsuq6DZyz5x
X-Developer-Key: i=teslenko.70@mail.ru; a=ed25519;
 pk=FBrjmQ7YCgEgjHXYqVy9ZaVOH58+EL9HXhZXxN8FgXs=
X-Endpoint-Received: by B4 Relay for teslenko.70@mail.ru/20261211 with auth_id=1843
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

On the Huawei BOM-WXX9 (M1010) the headphone amplifier enable GPIO
(_CRS GpioIo entry 1) is active low, while the driver unconditionally
configures it as active high. As a result the headphone amplifier is
driven with inverted polarity and there is no sound from the headphone
jack.

Add an ES83XX_HP_ACTIVE_LOW quirk bit and enable it for this model.
Speaker GPIO polarity is unchanged.

Tested on Huawei BOM-WXX9 (M1010) with kernel 7.3.8: with the quirk
applied, headphone output works.

Signed-off-by: Valery Teslenko <teslenko.70@mail.ru>
---
 sound/soc/amd/acp/acp3x-es83xx/acp3x-es83xx.c | 6 ++++--
 1 file changed, 4 insertions(+), 2 deletions(-)

diff --git a/sound/soc/amd/acp/acp3x-es83xx/acp3x-es83xx.c b/sound/soc/amd/acp/acp3x-es83xx/acp3x-es83xx.c
index d0ba84182..e5a0205d5 100644
--- a/sound/soc/amd/acp/acp3x-es83xx/acp3x-es83xx.c
+++ b/sound/soc/amd/acp/acp3x-es83xx/acp3x-es83xx.c
@@ -30,6 +30,7 @@
 
 #define ES83XX_ENABLE_DMIC	BIT(4)
 #define ES83XX_48_MHZ_MCLK	BIT(5)
+#define ES83XX_HP_ACTIVE_LOW	BIT(6)
 
 struct acp3x_es83xx_private {
 	bool speaker_on;
@@ -237,7 +238,7 @@ static int acp3x_es83xx_configure_gpios(struct acp3x_es83xx_private *priv)
 	priv->enable_hp_gpio.crs_entry_index = 1;
 
 	priv->enable_spk_gpio.active_low = false;
-	priv->enable_hp_gpio.active_low = false;
+	priv->enable_hp_gpio.active_low = !!(priv->quirk & ES83XX_HP_ACTIVE_LOW);
 
 	priv->gpio_mapping[0].name = "speakers-enable-gpios";
 	priv->gpio_mapping[0].data = &priv->enable_spk_gpio;
@@ -364,7 +365,8 @@ static const struct dmi_system_id acp3x_es83xx_dmi_table[] = {
 			DMI_EXACT_MATCH(DMI_PRODUCT_NAME, "BOM-WXX9"),
 			DMI_EXACT_MATCH(DMI_PRODUCT_VERSION, "M1010"),
 		},
-		.driver_data = (void *)(ES83XX_ENABLE_DMIC|ES83XX_48_MHZ_MCLK),
+		.driver_data = (void *)(ES83XX_ENABLE_DMIC | ES83XX_48_MHZ_MCLK |
+					ES83XX_HP_ACTIVE_LOW),
 	},
 	{
 		.matches = {

---
base-commit: 14dad104f01665a81d402cfb57179b36516b5271
change-id: 20261211-for-next-0208f10d81e1

Best regards,
--  
valery teslenko <teslenko.70@mail.ru>

