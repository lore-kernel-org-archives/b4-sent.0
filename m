From: Minase Ray <nemu1.2500.o.o@gmail.com>
Date: Fri, 18 Dec 2026 11:55:01 +0900
Subject: [PATCH v2 3/3] pinctrl: mediatek: mt2701: Fix pull settings of
 some MSDC pins
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261218-mt7623-sort-pull-tables-v2-3-c82592633af8@gmail.com>
References: <20261218-mt7623-sort-pull-tables-v2-0-c82592633af8@gmail.com>
In-Reply-To: <20261218-mt7623-sort-pull-tables-v2-0-c82592633af8@gmail.com>
To: Sean Wang <sean.wang@kernel.org>, Linus Walleij <linusw@kernel.org>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>
Cc: linux-mediatek@lists.infradead.org, linux-gpio@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 Minase Ray <nemu1.2500.o.o@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797562498; l=2868;
 i=nemu1.2500.o.o@gmail.com; s=20261215; h=from:subject:message-id;
 bh=rYeyAwgi8q1Jm0u5iT/28QHHglbJAkGUZqVc+UqlQdE=;
 b=aH24O8q7UPXk9i8Z6oRdCO40jAoSPP1/BUwhuD3e+Aaoy7PBNzz7sXOAOVN6CIEY1ltjN3Bwb
 eSh5Ny24ZqDBPD+tzH8Li89JWw7MEG/psSm1571x5nOImCUNqBqn7mt
X-Developer-Key: i=nemu1.2500.o.o@gmail.com; a=ed25519;
 pk=9wd0CUTSeF6wZ8XfZxKudI3ko8o+Fe2XFmlv3pc3Q4M=
X-Endpoint-Received: by B4 Relay for nemu1.2500.o.o@gmail.com/20261215 with auth_id=1884
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The pull settings of some MSDC data pins use the wrong bits:

- Pin 110 (MSDC1_DAT3) uses register 0xc60 instead of 0xd60. 0xc60 is
  RDSEL_CFG4, so setting the pull changes unrelated bits and has no
  effect on the pin.
- Pin 108 (MSDC1_DAT1) uses the bits of pin 109, with PUPD and R0
  swapped, and pin 109 (MSDC1_DAT2) uses the bits of pin 108.
- Pins 88 and 89 (MSDC2_DAT1 and DAT2) have the same problem in
  register 0xdc0.

mt7623.dtsi binds to this driver, so boards with MT7623 are affected.
SD cards still work, because all data lines get a pull-up with R1R0 set
to 10. That is the reset value of pin 110, and for the other pins the
swapped bits end up with the right values.

The MT7623 driver has the same wrong entries and is fixed by the
previous patch. The values were checked against the public MT7623N
datasheet. No MT2701 document was available.

Found by code inspection with the help of Claude Code, which also
drafted the fix and this message. Only compile tested.

Fixes: 148b95eea00b ("pinctrl: mediatek: Add Pinctrl/GPIO/EINT driver for mt2701")
Link: https://cdn.hackaday.io/files/1598986841076032/MT7623N_Public_Datasheet_for_Development_Board_v1.1.pdf # MT7623N datasheet, pages 208 and 212
Signed-off-by: Minase Ray <nemu1.2500.o.o@gmail.com>
---
 drivers/pinctrl/mediatek/pinctrl-mt2701.c | 10 +++++-----
 1 file changed, 5 insertions(+), 5 deletions(-)

diff --git a/drivers/pinctrl/mediatek/pinctrl-mt2701.c b/drivers/pinctrl/mediatek/pinctrl-mt2701.c
index 9e04f5b7c..f1af56bd5 100644
--- a/drivers/pinctrl/mediatek/pinctrl-mt2701.c
+++ b/drivers/pinctrl/mediatek/pinctrl-mt2701.c
@@ -244,15 +244,15 @@ static const struct mtk_pin_spec_pupd_set_samereg mt2701_spec_pupd[] = {
 	MTK_PIN_PUPD_SPEC_SR(105, 0xd40, 8, 9, 10),	/* ms1 cmd */
 	MTK_PIN_PUPD_SPEC_SR(106, 0xd30, 8, 9, 10),	/* ms1 clk */
 	MTK_PIN_PUPD_SPEC_SR(107, 0xd60, 0, 1, 2),	/* ms1 dat0 */
-	MTK_PIN_PUPD_SPEC_SR(108, 0xd60, 10, 9, 8),	/* ms1 dat1 */
-	MTK_PIN_PUPD_SPEC_SR(109, 0xd60, 4, 5, 6),	/* ms1 dat2 */
-	MTK_PIN_PUPD_SPEC_SR(110, 0xc60, 12, 13, 14),	/* ms1 dat3 */
+	MTK_PIN_PUPD_SPEC_SR(108, 0xd60, 4, 5, 6),	/* ms1 dat1 */
+	MTK_PIN_PUPD_SPEC_SR(109, 0xd60, 8, 9, 10),	/* ms1 dat2 */
+	MTK_PIN_PUPD_SPEC_SR(110, 0xd60, 12, 13, 14),	/* ms1 dat3 */
 
 	MTK_PIN_PUPD_SPEC_SR(85, 0xda0, 8, 9, 10),	/* ms2 cmd */
 	MTK_PIN_PUPD_SPEC_SR(86, 0xd90, 8, 9, 10),	/* ms2 clk */
 	MTK_PIN_PUPD_SPEC_SR(87, 0xdc0, 0, 1, 2),	/* ms2 dat0 */
-	MTK_PIN_PUPD_SPEC_SR(88, 0xdc0, 10, 9, 8),	/* ms2 dat1 */
-	MTK_PIN_PUPD_SPEC_SR(89, 0xdc0, 4, 5, 6),	/* ms2 dat2 */
+	MTK_PIN_PUPD_SPEC_SR(88, 0xdc0, 4, 5, 6),	/* ms2 dat1 */
+	MTK_PIN_PUPD_SPEC_SR(89, 0xdc0, 8, 9, 10),	/* ms2 dat2 */
 	MTK_PIN_PUPD_SPEC_SR(90, 0xdc0, 12, 13, 14),	/* ms2 dat3 */
 
 	MTK_PIN_PUPD_SPEC_SR(249, 0x140, 0, 1, 2),	/* ms0e rstb */

-- 
2.53.0

