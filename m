From: Minase Ray <nemu1.2500.o.o@gmail.com>
Date: Fri, 18 Dec 2026 03:14:54 +0900
Subject: [PATCH] pinctrl: mediatek: mt7623: Sort the PUPD, R0 and R1 tables
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261218-mt7623-sort-pull-tables-v1-1-972332186dcd@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQ6CMBBA0auQWTtJO0REr2JYlHbAMRVIpxATw
 t2tunyL/3dQTsIKt2qHxJuozFOBPVXgH24aGSUUAxlqLNkWX/nSUI06p4zLGiNm10dW5DO5YIP
 xrblCqZfEg7x/53v3t679k33+7uA4Ph876cF7AAAA
X-Change-ID: 20261218-mt7623-sort-pull-tables-e52ad1d0c809
To: Sean Wang <sean.wang@kernel.org>, Linus Walleij <linusw@kernel.org>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>
Cc: linux-mediatek@lists.infradead.org, linux-gpio@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 Minase Ray <nemu1.2500.o.o@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797531293; l=6738;
 i=nemu1.2500.o.o@gmail.com; s=20261215; h=from:subject:message-id;
 bh=ertVcDqpPGndjBOROeAcQAoaYHxQ7gbediBouf934P4=;
 b=L6xKyvj1WTkw27dyhZOo0uisPBoMDdQenrRPh2PvCFMrirw5EXVGCYcCWXei5PGSMrfcUQvGB
 rvOFXMZXn57AiV4wH4o7NfrAwOSlpU1rI8C2T9aOMi+7HMQ16FwC5wF
X-Developer-Key: i=nemu1.2500.o.o@gmail.com; a=ed25519;
 pk=9wd0CUTSeF6wZ8XfZxKudI3ko8o+Fe2XFmlv3pc3Q4M=
X-Endpoint-Received: by B4 Relay for nemu1.2500.o.o@gmail.com/20261215 with auth_id=1884
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

mtk_hw_pin_field_lookup() uses a binary search since commit 3de7deefce69
("pinctrl: mediatek: Check gpio pin number and use binary search in
mtk_hw_pin_field_lookup()"), so the tables must be sorted by pin number.
The PUPD, R0 and R1 tables of MT7623 are not, and the lookup has failed
for pins 105 to 121 since then.

mtk_pinconf_adv_pull_set() ignores the error, so the
mediatek,pull-up-adv and mediatek,pull-down-adv properties silently have
no effect on these pins.

Sort the tables. Also fix the comment of the MSDC2 pins in the PUPD
table. No entry is changed.

No device tree in the kernel uses this driver, as mt7623.dtsi binds to
the MT2701 driver. The bug was not seen on a real board.

Found by code inspection with the help of Claude Code, which also
drafted the fix and this message. Only compile tested.

Fixes: 3de7deefce69 ("pinctrl: mediatek: Check gpio pin number and use binary search in mtk_hw_pin_field_lookup()")
Signed-off-by: Minase Ray <nemu1.2500.o.o@gmail.com>
---
 drivers/pinctrl/mediatek/pinctrl-mt7623.c | 84 +++++++++++++++----------------
 1 file changed, 42 insertions(+), 42 deletions(-)

diff --git a/drivers/pinctrl/mediatek/pinctrl-mt7623.c b/drivers/pinctrl/mediatek/pinctrl-mt7623.c
index 26fa489db..c2f89729a 100644
--- a/drivers/pinctrl/mediatek/pinctrl-mt7623.c
+++ b/drivers/pinctrl/mediatek/pinctrl-mt7623.c
@@ -272,6 +272,20 @@ static const struct mtk_pin_field_calc mt7623_pin_tdsel_range[] = {
 };
 
 static const struct mtk_pin_field_calc mt7623_pin_pupd_range[] = {
+	/* MSDC2 */
+	PIN_FIELD16(85, 85, 0xda0, 0x10, 8, 1),
+	PIN_FIELD16(86, 86, 0xd90, 0x10, 8, 1),
+	PIN_FIELD16(87, 87, 0xdc0, 0x10, 0, 1),
+	PIN_FIELD16(88, 88, 0xdc0, 0x10, 10, 1),
+	PIN_FIELD16(89, 89, 0xdc0, 0x10, 4, 1),
+	PIN_FIELD16(90, 90, 0xdc0, 0x10, 12, 1),
+	/* MSDC1 */
+	PIN_FIELD16(105, 105, 0xd40, 0x10, 8, 1),
+	PIN_FIELD16(106, 106, 0xd30, 0x10, 8, 1),
+	PIN_FIELD16(107, 107, 0xd60, 0x10, 0, 1),
+	PIN_FIELD16(108, 108, 0xd60, 0x10, 10, 1),
+	PIN_FIELD16(109, 109, 0xd60, 0x10, 4, 1),
+	PIN_FIELD16(110, 110, 0xc60, 0x10, 12, 1),
 	/* MSDC0 */
 	PIN_FIELD16(111, 111, 0xd00, 0x10, 12, 1),
 	PIN_FIELD16(112, 112, 0xd00, 0x10, 8, 1),
@@ -284,20 +298,6 @@ static const struct mtk_pin_field_calc mt7623_pin_pupd_range[] = {
 	PIN_FIELD16(119, 119, 0xcf0, 0x10, 8, 1),
 	PIN_FIELD16(120, 120, 0xcf0, 0x10, 4, 1),
 	PIN_FIELD16(121, 121, 0xcf0, 0x10, 0, 1),
-	/* MSDC1 */
-	PIN_FIELD16(105, 105, 0xd40, 0x10, 8, 1),
-	PIN_FIELD16(106, 106, 0xd30, 0x10, 8, 1),
-	PIN_FIELD16(107, 107, 0xd60, 0x10, 0, 1),
-	PIN_FIELD16(108, 108, 0xd60, 0x10, 10, 1),
-	PIN_FIELD16(109, 109, 0xd60, 0x10, 4, 1),
-	PIN_FIELD16(110, 110, 0xc60, 0x10, 12, 1),
-	/* MSDC1 */
-	PIN_FIELD16(85, 85, 0xda0, 0x10, 8, 1),
-	PIN_FIELD16(86, 86, 0xd90, 0x10, 8, 1),
-	PIN_FIELD16(87, 87, 0xdc0, 0x10, 0, 1),
-	PIN_FIELD16(88, 88, 0xdc0, 0x10, 10, 1),
-	PIN_FIELD16(89, 89, 0xdc0, 0x10, 4, 1),
-	PIN_FIELD16(90, 90, 0xdc0, 0x10, 12, 1),
 	/* MSDC0E */
 	PIN_FIELD16(249, 249, 0x140, 0x10, 0, 1),
 	PIN_FIELD16(250, 250, 0x130, 0x10, 12, 1),
@@ -314,6 +314,20 @@ static const struct mtk_pin_field_calc mt7623_pin_pupd_range[] = {
 };
 
 static const struct mtk_pin_field_calc mt7623_pin_r1_range[] = {
+	/* MSDC2 */
+	PIN_FIELD16(85, 85, 0xda0, 0x10, 9, 1),
+	PIN_FIELD16(86, 86, 0xd90, 0x10, 9, 1),
+	PIN_FIELD16(87, 87, 0xdc0, 0x10, 1, 1),
+	PIN_FIELD16(88, 88, 0xdc0, 0x10, 9, 1),
+	PIN_FIELD16(89, 89, 0xdc0, 0x10, 5, 1),
+	PIN_FIELD16(90, 90, 0xdc0, 0x10, 13, 1),
+	/* MSDC1 */
+	PIN_FIELD16(105, 105, 0xd40, 0x10, 9, 1),
+	PIN_FIELD16(106, 106, 0xd30, 0x10, 9, 1),
+	PIN_FIELD16(107, 107, 0xd60, 0x10, 1, 1),
+	PIN_FIELD16(108, 108, 0xd60, 0x10, 9, 1),
+	PIN_FIELD16(109, 109, 0xd60, 0x10, 5, 1),
+	PIN_FIELD16(110, 110, 0xc60, 0x10, 13, 1),
 	/* MSDC0 */
 	PIN_FIELD16(111, 111, 0xd00, 0x10, 13, 1),
 	PIN_FIELD16(112, 112, 0xd00, 0x10, 9, 1),
@@ -326,20 +340,6 @@ static const struct mtk_pin_field_calc mt7623_pin_r1_range[] = {
 	PIN_FIELD16(119, 119, 0xcf0, 0x10, 9, 1),
 	PIN_FIELD16(120, 120, 0xcf0, 0x10, 5, 1),
 	PIN_FIELD16(121, 121, 0xcf0, 0x10, 1, 1),
-	/* MSDC1 */
-	PIN_FIELD16(105, 105, 0xd40, 0x10, 9, 1),
-	PIN_FIELD16(106, 106, 0xd30, 0x10, 9, 1),
-	PIN_FIELD16(107, 107, 0xd60, 0x10, 1, 1),
-	PIN_FIELD16(108, 108, 0xd60, 0x10, 9, 1),
-	PIN_FIELD16(109, 109, 0xd60, 0x10, 5, 1),
-	PIN_FIELD16(110, 110, 0xc60, 0x10, 13, 1),
-	/* MSDC2 */
-	PIN_FIELD16(85, 85, 0xda0, 0x10, 9, 1),
-	PIN_FIELD16(86, 86, 0xd90, 0x10, 9, 1),
-	PIN_FIELD16(87, 87, 0xdc0, 0x10, 1, 1),
-	PIN_FIELD16(88, 88, 0xdc0, 0x10, 9, 1),
-	PIN_FIELD16(89, 89, 0xdc0, 0x10, 5, 1),
-	PIN_FIELD16(90, 90, 0xdc0, 0x10, 13, 1),
 	/* MSDC0E */
 	PIN_FIELD16(249, 249, 0x140, 0x10, 1, 1),
 	PIN_FIELD16(250, 250, 0x130, 0x10, 13, 1),
@@ -356,6 +356,20 @@ static const struct mtk_pin_field_calc mt7623_pin_r1_range[] = {
 };
 
 static const struct mtk_pin_field_calc mt7623_pin_r0_range[] = {
+	/* MSDC2 */
+	PIN_FIELD16(85, 85, 0xda0, 0x10, 10, 1),
+	PIN_FIELD16(86, 86, 0xd90, 0x10, 10, 1),
+	PIN_FIELD16(87, 87, 0xdc0, 0x10, 2, 1),
+	PIN_FIELD16(88, 88, 0xdc0, 0x10, 8, 1),
+	PIN_FIELD16(89, 89, 0xdc0, 0x10, 6, 1),
+	PIN_FIELD16(90, 90, 0xdc0, 0x10, 14, 1),
+	/* MSDC1 */
+	PIN_FIELD16(105, 105, 0xd40, 0x10, 10, 1),
+	PIN_FIELD16(106, 106, 0xd30, 0x10, 10, 1),
+	PIN_FIELD16(107, 107, 0xd60, 0x10, 2, 1),
+	PIN_FIELD16(108, 108, 0xd60, 0x10, 8, 1),
+	PIN_FIELD16(109, 109, 0xd60, 0x10, 6, 1),
+	PIN_FIELD16(110, 110, 0xc60, 0x10, 14, 1),
 	/* MSDC0 */
 	PIN_FIELD16(111, 111, 0xd00, 0x10, 14, 1),
 	PIN_FIELD16(112, 112, 0xd00, 0x10, 10, 1),
@@ -368,20 +382,6 @@ static const struct mtk_pin_field_calc mt7623_pin_r0_range[] = {
 	PIN_FIELD16(119, 119, 0xcf0, 0x10, 10, 1),
 	PIN_FIELD16(120, 120, 0xcf0, 0x10, 6, 1),
 	PIN_FIELD16(121, 121, 0xcf0, 0x10, 2, 1),
-	/* MSDC1 */
-	PIN_FIELD16(105, 105, 0xd40, 0x10, 10, 1),
-	PIN_FIELD16(106, 106, 0xd30, 0x10, 10, 1),
-	PIN_FIELD16(107, 107, 0xd60, 0x10, 2, 1),
-	PIN_FIELD16(108, 108, 0xd60, 0x10, 8, 1),
-	PIN_FIELD16(109, 109, 0xd60, 0x10, 6, 1),
-	PIN_FIELD16(110, 110, 0xc60, 0x10, 14, 1),
-	/* MSDC2 */
-	PIN_FIELD16(85, 85, 0xda0, 0x10, 10, 1),
-	PIN_FIELD16(86, 86, 0xd90, 0x10, 10, 1),
-	PIN_FIELD16(87, 87, 0xdc0, 0x10, 2, 1),
-	PIN_FIELD16(88, 88, 0xdc0, 0x10, 8, 1),
-	PIN_FIELD16(89, 89, 0xdc0, 0x10, 6, 1),
-	PIN_FIELD16(90, 90, 0xdc0, 0x10, 14, 1),
 	/* MSDC0E */
 	PIN_FIELD16(249, 249, 0x140, 0x10, 2, 1),
 	PIN_FIELD16(250, 250, 0x130, 0x10, 14, 1),

---
base-commit: 18bc3012f24ca15c0650f707cbaf55e49d3d64f8
change-id: 20261218-mt7623-sort-pull-tables-e52ad1d0c809

Best regards,
--  
Minase Ray <nemu1.2500.o.o@gmail.com>

