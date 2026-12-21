From: Erik Peterson <emcp@enser.io>
Date: Mon, 21 Dec 2026 08:10:26 +0000
Subject: [PATCH 1/2] pinctrl: mediatek: common: fix MT8135 input-enable and
 schmitt bits
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261221-b4-mt8135-pinctrl-fixes-v1-1-054e384f8299@enser.io>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797840636; l=2304;
 i=emcp@enser.io; s=ultron; h=from:subject:message-id;
 bh=b3pQ+ncLWRca9kaiYEL92Em8Dk/ievjRN3DOX1WjwEk=;
 b=vZ19Ij0qGsr0Y6SwtpGVR4/GJKMS3mj0wrC90od16DV6KOmrn5NI2em6tOzmn0PhgEZ2xOG/9
 FjOoP8mbjV+AYdj2mX/Xpz+IiBlLGdqaIUXTVTXL+eM0C3wLl3r2U9L
X-Developer-Key: i=emcp@enser.io; a=ed25519;
 pk=5sG48Lul+Vn7OzXu3VZrCWk5uvEFPYMXYnAV0TZR/tY=
X-Endpoint-Received: by B4 Relay for emcp@enser.io/ultron with auth_id=1598
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

mtk_pconf_set_ies_smt() has two bugs on its generic path. Only MT8135
uses that path: the other SoCs set spec_ies_smt_set or do not support
these settings.

1. The bit is derived from the register offset instead of the pin, so
   every request changes bit 0 of the port register.

2. The bit is written to the "set" or "clear" alias of the register. For
   IES and SMT on MT8135 the "set" alias stores the value instead of
   ORing it in, so each write clears the bits of the other pins.

Derive the bit from the pin, and read-modify-write the register.

On an Amazon Fire HD 7 (2014), the eMMC pins request input-enable.
Without this patch the inputs stay off and the card fails with "Card
stuck being busy". With it, the eMMC works.

Prepared with help from an AI coding assistant.

Fixes: 9f940d8ecf92 ("pinctrl: mediatek: don't hardcode mode encoding in common code")
Fixes: a6df410d420a ("pinctrl: mediatek: Add Pinctrl/GPIO driver for mt8135.")
Signed-off-by: Erik Peterson <emcp@enser.io>
---
 drivers/pinctrl/mediatek/pinctrl-mtk-common.c | 17 +++++++++--------
 1 file changed, 9 insertions(+), 8 deletions(-)

diff --git a/drivers/pinctrl/mediatek/pinctrl-mtk-common.c b/drivers/pinctrl/mediatek/pinctrl-mtk-common.c
index 9b642d3a2be0..88bca5966ef7 100644
--- a/drivers/pinctrl/mediatek/pinctrl-mtk-common.c
+++ b/drivers/pinctrl/mediatek/pinctrl-mtk-common.c
@@ -138,15 +138,16 @@ static int mtk_pconf_set_ies_smt(struct mtk_pinctrl *pctl, unsigned pin,
 	else
 		offset = pctl->devdata->smt_offset;
 
-	bit = BIT(offset & pctl->devdata->mode_mask);
-
-	if (value)
-		reg_addr = SET_ADDR(mtk_get_port(pctl, pin) + offset, pctl);
-	else
-		reg_addr = CLR_ADDR(mtk_get_port(pctl, pin) + offset, pctl);
+	bit = BIT(pin & pctl->devdata->mode_mask);
+	reg_addr = mtk_get_port(pctl, pin) + offset;
 
-	regmap_write(mtk_get_regmap(pctl, pin), reg_addr, bit);
-	return 0;
+	/*
+	 * Read-modify-write the register itself: on MT8135, the only SoC
+	 * that takes this path, the IES/SMT +port_align "set" alias stores
+	 * the written value instead of OR-ing it in.
+	 */
+	return regmap_update_bits(mtk_get_regmap(pctl, pin), reg_addr, bit,
+				  value ? bit : 0);
 }
 
 int mtk_pconf_spec_set_ies_smt_range(struct regmap *regmap,

-- 
2.56.1

