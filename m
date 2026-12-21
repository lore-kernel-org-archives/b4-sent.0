From: Erik Peterson <emcp@enser.io>
Date: Mon, 21 Dec 2026 08:10:27 +0000
Subject: [PATCH 2/2] pinctrl: mediatek: common: use the first syscon for
 MT8135 GPIO and mode
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261221-b4-mt8135-pinctrl-fixes-v1-2-054e384f8299@enser.io>
References: <20261221-b4-mt8135-pinctrl-fixes-v1-0-054e384f8299@enser.io>
In-Reply-To: <20261221-b4-mt8135-pinctrl-fixes-v1-0-054e384f8299@enser.io>
To: Sean Wang <sean.wang@kernel.org>, Linus Walleij <linusw@kernel.org>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 Bartosz Golaszewski <brgl@kernel.org>
Cc: Akari Tsuyukusa <akkun11.open@gmail.com>, 
 linux-mediatek@lists.infradead.org, linux-gpio@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 Erik Peterson <emcp@enser.io>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797840636; l=3144;
 i=emcp@enser.io; s=ultron; h=from:subject:message-id;
 bh=ik+eNRkxilsdmUCZ1rh0usLfT3BruN6yhBUUnlPMB7M=;
 b=HmYasWuXFfvWHYl24dpvrwowrL5+EePZgzoaty5BEHpTTeXk4JcmEogQF9kHKVxbSplgCq+WM
 n7nYEE0z1tECBaC1GpLDgrZh7bMPvsGoct2Eu5r6K/PAE3Ed5l8fpV2
X-Developer-Key: i=emcp@enser.io; a=ed25519;
 pk=5sG48Lul+Vn7OzXu3VZrCWk5uvEFPYMXYnAV0TZR/tY=
X-Endpoint-Received: by B4 Relay for emcp@enser.io/ultron with auth_id=1598
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

MT8135 splits its pin registers over two syscons. mtk_get_regmap()
returns the second one for pins 34 to 148. That is right for the pull,
input-enable, schmitt and driving registers of these pins, but the
direction, data and mode registers of all pins are in the first syscon.
mtk_gpio_get() and mtk_gpio_get_direction() already read them there.

Setting the direction, output value or mode of pins 34 to 148 therefore
writes to the wrong syscon and has no effect on the pin.

Use the first syscon for these three writes. MT8135 is the only SoC with
a non-empty type1 range, so no other SoC changes behaviour.

On an Amazon Fire HD 7 (2014), the backlight enable on GPIO76 stayed low,
so the LP8557 backlight controller did not answer and the panel did not
probe. With this patch both work.

Prepared with help from an AI coding assistant.

Fixes: a6df410d420a ("pinctrl: mediatek: Add Pinctrl/GPIO driver for mt8135.")
Signed-off-by: Erik Peterson <emcp@enser.io>
---
 drivers/pinctrl/mediatek/pinctrl-mtk-common.c | 16 ++++++++--------
 1 file changed, 8 insertions(+), 8 deletions(-)

diff --git a/drivers/pinctrl/mediatek/pinctrl-mtk-common.c b/drivers/pinctrl/mediatek/pinctrl-mtk-common.c
index 88bca5966ef7..adc771261b24 100644
--- a/drivers/pinctrl/mediatek/pinctrl-mtk-common.c
+++ b/drivers/pinctrl/mediatek/pinctrl-mtk-common.c
@@ -43,10 +43,11 @@ static const char * const mtk_gpio_functions[] = {
 };
 
 /*
- * There are two base address for pull related configuration
- * in mt8135, and different GPIO pins use different base address.
- * When pin number greater than type1_start and less than type1_end,
- * should use the second base address.
+ * Register block for a pin's pull, input-enable, schmitt and driving
+ * settings. On MT8135, the only SoC with a non-empty type1 range, pins
+ * 34..148 keep those in the second block. Their direction, data and mode
+ * registers are in the first block like every other pin's: use regmap1 for
+ * those directly.
  */
 static struct regmap *mtk_get_regmap(struct mtk_pinctrl *pctl,
 		unsigned long pin)
@@ -83,7 +84,7 @@ static int mtk_pmx_gpio_set_direction(struct pinctrl_dev *pctldev,
 	else
 		reg_addr = SET_ADDR(reg_addr, pctl);
 
-	regmap_write(mtk_get_regmap(pctl, offset), reg_addr, bit);
+	regmap_write(pctl->regmap1, reg_addr, bit);
 	return 0;
 }
 
@@ -101,7 +102,7 @@ static int mtk_gpio_set(struct gpio_chip *chip, unsigned int offset, int value)
 	else
 		reg_addr = CLR_ADDR(reg_addr, pctl);
 
-	return regmap_write(mtk_get_regmap(pctl, offset), reg_addr, bit);
+	return regmap_write(pctl->regmap1, reg_addr, bit);
 }
 
 static int mtk_pconf_set_ies_smt(struct mtk_pinctrl *pctl, unsigned pin,
@@ -724,8 +725,7 @@ static int mtk_pmx_set_mode(struct pinctrl_dev *pctldev,
 	bit = pin % pctl->devdata->mode_per_reg;
 	mask <<= (GPIO_MODE_BITS * bit);
 	val = (mode << (GPIO_MODE_BITS * bit));
-	return regmap_update_bits(mtk_get_regmap(pctl, pin),
-			reg_addr, mask, val);
+	return regmap_update_bits(pctl->regmap1, reg_addr, mask, val);
 }
 
 static const struct mtk_desc_pin *

-- 
2.56.1

