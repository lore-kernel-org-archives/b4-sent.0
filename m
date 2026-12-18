From: Minase Ray <nemu1.2500.o.o@gmail.com>
Date: Fri, 18 Dec 2026 11:54:59 +0900
Subject: [PATCH v2 1/3] pinctrl: mediatek: mt7623: Fix pull settings of
 some MSDC pins
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261218-mt7623-sort-pull-tables-v2-1-c82592633af8@gmail.com>
References: <20261218-mt7623-sort-pull-tables-v2-0-c82592633af8@gmail.com>
In-Reply-To: <20261218-mt7623-sort-pull-tables-v2-0-c82592633af8@gmail.com>
To: Sean Wang <sean.wang@kernel.org>, Linus Walleij <linusw@kernel.org>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>
Cc: linux-mediatek@lists.infradead.org, linux-gpio@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 Minase Ray <nemu1.2500.o.o@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797562498; l=5535;
 i=nemu1.2500.o.o@gmail.com; s=20261215; h=from:subject:message-id;
 bh=j8OyEXJv9r9nYj/55vj8bLWjkKggys2TNIEqXexBb9Y=;
 b=vXkkUMThFhU6AEkXDV8PsDU7zZ1BW/f+B2awSL+uog8f/KbCmbwqPM+tXW46OtE7drDHoMWGU
 kX5hY2/6vlLCZhoBkjhwIqaJK5EFRZ1KEhCN5mbNlmJq+Nf9x3uxWUd
X-Developer-Key: i=nemu1.2500.o.o@gmail.com; a=ed25519;
 pk=9wd0CUTSeF6wZ8XfZxKudI3ko8o+Fe2XFmlv3pc3Q4M=
X-Endpoint-Received: by B4 Relay for nemu1.2500.o.o@gmail.com/20261215 with auth_id=1884
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Some entries of the PUPD, R1 and R0 tables point to the bits of another
pin or to another register:

- Pin 110 (MSDC1_DAT3) uses register 0xc60 instead of 0xd60.
- Pin 108 (MSDC1_DAT1) uses the bits of pin 109, with PUPD and R0
  swapped, and pin 109 (MSDC1_DAT2) uses the bits of pin 108.
- Pins 88 and 89 (MSDC2_DAT1 and DAT2) have the same problem in
  register 0xdc0.
- The R0 bit of pin 257 (MSDC0E_DAT0) is 5, which is the R1 bit of
  pin 256. It should be 2.

Each of these pins has its PUPD, R1 and R0 bits next to each other,
followed by its SMT bit. The SMT table of this driver has these
positions for the pins above, for example bits 7, 11 and 15 of 0xd60
for pins 108 to 110, and so does the datasheet, where MSDC0E is called
MSDC3. Correct the entries to match.

The entries of pins 88, 89 and 257 are used by the lookup today, so a
pull setting on one of these pins changes the bits of its neighbour.
The entries of pins 108 to 110 cannot be found by the lookup at the
moment, because the tables are not sorted by pin number. Fix them
before the tables are sorted, so that the sort does not make the wrong
bits take effect. The Sashiko AI review of an earlier version of the
sort pointed out the wrong register of pin 110.

No device tree in the kernel uses this driver, as mt7623.dtsi binds to
the MT2701 driver. The bug was not seen on a real board.

Found by code inspection with the help of Claude Code, which also
drafted the fix and this message. Only compile tested.

Fixes: e7507f57a93a ("pinctrl: mediatek: add MT7623 pinctrl driver based on generic pinctrl binding")
Link: https://sashiko.dev/#/patchset/20261218-mt7623-sort-pull-tables-v1-1-972332186dcd@gmail.com?part=1
Link: https://cdn.hackaday.io/files/1598986841076032/MT7623N_Public_Datasheet_for_Development_Board_v1.1.pdf # MT7623N datasheet, pages 208, 212 and 220
Signed-off-by: Minase Ray <nemu1.2500.o.o@gmail.com>
---
 drivers/pinctrl/mediatek/pinctrl-mt7623.c | 32 +++++++++++++++----------------
 1 file changed, 16 insertions(+), 16 deletions(-)

diff --git a/drivers/pinctrl/mediatek/pinctrl-mt7623.c b/drivers/pinctrl/mediatek/pinctrl-mt7623.c
index 26fa489db..bb8abefd6 100644
--- a/drivers/pinctrl/mediatek/pinctrl-mt7623.c
+++ b/drivers/pinctrl/mediatek/pinctrl-mt7623.c
@@ -288,15 +288,15 @@ static const struct mtk_pin_field_calc mt7623_pin_pupd_range[] = {
 	PIN_FIELD16(105, 105, 0xd40, 0x10, 8, 1),
 	PIN_FIELD16(106, 106, 0xd30, 0x10, 8, 1),
 	PIN_FIELD16(107, 107, 0xd60, 0x10, 0, 1),
-	PIN_FIELD16(108, 108, 0xd60, 0x10, 10, 1),
-	PIN_FIELD16(109, 109, 0xd60, 0x10, 4, 1),
-	PIN_FIELD16(110, 110, 0xc60, 0x10, 12, 1),
+	PIN_FIELD16(108, 108, 0xd60, 0x10, 4, 1),
+	PIN_FIELD16(109, 109, 0xd60, 0x10, 8, 1),
+	PIN_FIELD16(110, 110, 0xd60, 0x10, 12, 1),
 	/* MSDC1 */
 	PIN_FIELD16(85, 85, 0xda0, 0x10, 8, 1),
 	PIN_FIELD16(86, 86, 0xd90, 0x10, 8, 1),
 	PIN_FIELD16(87, 87, 0xdc0, 0x10, 0, 1),
-	PIN_FIELD16(88, 88, 0xdc0, 0x10, 10, 1),
-	PIN_FIELD16(89, 89, 0xdc0, 0x10, 4, 1),
+	PIN_FIELD16(88, 88, 0xdc0, 0x10, 4, 1),
+	PIN_FIELD16(89, 89, 0xdc0, 0x10, 8, 1),
 	PIN_FIELD16(90, 90, 0xdc0, 0x10, 12, 1),
 	/* MSDC0E */
 	PIN_FIELD16(249, 249, 0x140, 0x10, 0, 1),
@@ -330,15 +330,15 @@ static const struct mtk_pin_field_calc mt7623_pin_r1_range[] = {
 	PIN_FIELD16(105, 105, 0xd40, 0x10, 9, 1),
 	PIN_FIELD16(106, 106, 0xd30, 0x10, 9, 1),
 	PIN_FIELD16(107, 107, 0xd60, 0x10, 1, 1),
-	PIN_FIELD16(108, 108, 0xd60, 0x10, 9, 1),
-	PIN_FIELD16(109, 109, 0xd60, 0x10, 5, 1),
-	PIN_FIELD16(110, 110, 0xc60, 0x10, 13, 1),
+	PIN_FIELD16(108, 108, 0xd60, 0x10, 5, 1),
+	PIN_FIELD16(109, 109, 0xd60, 0x10, 9, 1),
+	PIN_FIELD16(110, 110, 0xd60, 0x10, 13, 1),
 	/* MSDC2 */
 	PIN_FIELD16(85, 85, 0xda0, 0x10, 9, 1),
 	PIN_FIELD16(86, 86, 0xd90, 0x10, 9, 1),
 	PIN_FIELD16(87, 87, 0xdc0, 0x10, 1, 1),
-	PIN_FIELD16(88, 88, 0xdc0, 0x10, 9, 1),
-	PIN_FIELD16(89, 89, 0xdc0, 0x10, 5, 1),
+	PIN_FIELD16(88, 88, 0xdc0, 0x10, 5, 1),
+	PIN_FIELD16(89, 89, 0xdc0, 0x10, 9, 1),
 	PIN_FIELD16(90, 90, 0xdc0, 0x10, 13, 1),
 	/* MSDC0E */
 	PIN_FIELD16(249, 249, 0x140, 0x10, 1, 1),
@@ -372,15 +372,15 @@ static const struct mtk_pin_field_calc mt7623_pin_r0_range[] = {
 	PIN_FIELD16(105, 105, 0xd40, 0x10, 10, 1),
 	PIN_FIELD16(106, 106, 0xd30, 0x10, 10, 1),
 	PIN_FIELD16(107, 107, 0xd60, 0x10, 2, 1),
-	PIN_FIELD16(108, 108, 0xd60, 0x10, 8, 1),
-	PIN_FIELD16(109, 109, 0xd60, 0x10, 6, 1),
-	PIN_FIELD16(110, 110, 0xc60, 0x10, 14, 1),
+	PIN_FIELD16(108, 108, 0xd60, 0x10, 6, 1),
+	PIN_FIELD16(109, 109, 0xd60, 0x10, 10, 1),
+	PIN_FIELD16(110, 110, 0xd60, 0x10, 14, 1),
 	/* MSDC2 */
 	PIN_FIELD16(85, 85, 0xda0, 0x10, 10, 1),
 	PIN_FIELD16(86, 86, 0xd90, 0x10, 10, 1),
 	PIN_FIELD16(87, 87, 0xdc0, 0x10, 2, 1),
-	PIN_FIELD16(88, 88, 0xdc0, 0x10, 8, 1),
-	PIN_FIELD16(89, 89, 0xdc0, 0x10, 6, 1),
+	PIN_FIELD16(88, 88, 0xdc0, 0x10, 6, 1),
+	PIN_FIELD16(89, 89, 0xdc0, 0x10, 10, 1),
 	PIN_FIELD16(90, 90, 0xdc0, 0x10, 14, 1),
 	/* MSDC0E */
 	PIN_FIELD16(249, 249, 0x140, 0x10, 2, 1),
@@ -391,7 +391,7 @@ static const struct mtk_pin_field_calc mt7623_pin_r0_range[] = {
 	PIN_FIELD16(254, 254, 0xf40, 0x10, 14, 1),
 	PIN_FIELD16(255, 255, 0xf40, 0x10, 10, 1),
 	PIN_FIELD16(256, 256, 0xf40, 0x10, 6, 1),
-	PIN_FIELD16(257, 257, 0xf40, 0x10, 5, 1),
+	PIN_FIELD16(257, 257, 0xf40, 0x10, 2, 1),
 	PIN_FIELD16(258, 258, 0xcb0, 0x10, 10, 1),
 	PIN_FIELD16(259, 259, 0xc90, 0x10, 10, 1),
 	PIN_FIELD16(261, 261, 0x140, 0x10, 10, 1),

-- 
2.53.0

