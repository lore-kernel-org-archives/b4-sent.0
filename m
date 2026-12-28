From: Xingjian Du <xingjian.du97@gmail.com>
Date: Sun, 27 Dec 2026 23:38:42 -0500
Subject: [PATCH 4/6] pinctrl: pxa27x: make the LCD and I2S clock output
 functions selectable
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261227-b4-series-1-pxa27x-fixes-v1-4-a63c1416be8d@gmail.com>
References: <20261227-b4-series-1-pxa27x-fixes-v1-0-a63c1416be8d@gmail.com>
In-Reply-To: <20261227-b4-series-1-pxa27x-fixes-v1-0-a63c1416be8d@gmail.com>
To: Daniel Mack <daniel@zonque.org>, 
 Haojian Zhuang <haojian.zhuang@gmail.com>, 
 Robert Jarzmik <robert.jarzmik@free.fr>, 
 Russell King <linux@armlinux.org.uk>, Stephen Boyd <sboyd@kernel.org>, 
 Brian Masney <bmasney+clk@redhat.com>, 
 Jerome Brunet <jbrunet+clk@baylibre.com>, Linus Walleij <linusw@kernel.org>, 
 Bartosz Golaszewski <brgl@kernel.org>, 
 Dominik Brodowski <linux@dominikbrodowski.net>
Cc: Arnd Bergmann <arnd@kernel.org>, soc@kernel.org, 
 linux-arm-kernel@lists.infradead.org, linux-clk@vger.kernel.org, 
 linux-gpio@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Xingjian Du <xingjian.du97@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798432719; l=4429;
 i=xingjian.du97@gmail.com; s=20261228; h=from:subject:message-id;
 bh=dM0QdPFSEIGNjT3UHqMk14kSn8iAusO2SY8FEYFnHX0=;
 b=S5Fn2gntIBXD39/4SEecl5trLTRzHfdJjgDoNRyBiLMWp7h8dRv7gbGHAhFycGNsA7I2idlZK
 X2VVWfcw6FkBN9PKzL/RhMTtQ1gcK9/z/+Dlu3Ecmn6aILrsyjtiPCt
X-Developer-Key: i=xingjian.du97@gmail.com; a=ed25519;
 pk=GpFy4vAWEcPF9KpjB4bG0NmCI97UaWCgbQow8i5E0gc=
X-Endpoint-Received: by B4 Relay for xingjian.du97@gmail.com/20261228 with auth_id=2024
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

On PXA27x, the 16 LCD data lines (LDD<0..15> on pins 58..73) and
I2S_BITCLK (pin 28) each have both an input entry (dir = 0) and an
output entry (dir = 1) in pxa27x_pins[], and both entries currently
share the exact same function name.

Because pxa_desc_by_func_group() in pinctrl-pxa2xx.c scans the pin's
function list in order and returns the first name match, it always
selects the earlier input entry. As a result, a Device Tree pinctrl
state can never configure LDD<0..15> or I2S_BITCLK as outputs, leaving
the pins stuck as inputs.

Rename the output variants to I2S_BITCLK_OUT and LDD<0..15>_OUT so
Device Tree boards can select them explicitly. No in-tree Device Tree
currently references these PXA27x pin functions, so this does not break
any existing board.

Signed-off-by: Xingjian Du <xingjian.du97@gmail.com>
---
 drivers/pinctrl/pxa/pinctrl-pxa27x.c | 34 +++++++++++++++++-----------------
 1 file changed, 17 insertions(+), 17 deletions(-)

diff --git a/drivers/pinctrl/pxa/pinctrl-pxa27x.c b/drivers/pinctrl/pxa/pinctrl-pxa27x.c
index b3acbaf8c..7f00cda31 100644
--- a/drivers/pinctrl/pxa/pinctrl-pxa27x.c
+++ b/drivers/pinctrl/pxa/pinctrl-pxa27x.c
@@ -105,7 +105,7 @@ static const struct pxa_desc_pin pxa27x_pins[] = {
 		     PXA_FUNCTION(0, 1, "AC97_BITCLK"),
 		     PXA_FUNCTION(0, 2, "I2S_BITCLK"),
 		     PXA_FUNCTION(0, 3, "SSPSFRM"),
-		     PXA_FUNCTION(1, 1, "I2S_BITCLK"),
+		     PXA_FUNCTION(1, 1, "I2S_BITCLK_OUT"),
 		     PXA_FUNCTION(1, 3, "SSPSFRM")),
 	PXA_GPIO_PIN(PXA_PINCTRL_PIN(29),
 		     PXA_FUNCTION(0, 1, "AC97_SDATA_IN_0"),
@@ -252,52 +252,52 @@ static const struct pxa_desc_pin pxa27x_pins[] = {
 		     PXA_FUNCTION(1, 3, "SSPTXD")),
 	PXA_GPIO_PIN(PXA_PINCTRL_PIN(58),
 		     PXA_FUNCTION(0, 2, "LDD<0>"),
-		     PXA_FUNCTION(1, 2, "LDD<0>")),
+		     PXA_FUNCTION(1, 2, "LDD<0>_OUT")),
 	PXA_GPIO_PIN(PXA_PINCTRL_PIN(59),
 		     PXA_FUNCTION(0, 2, "LDD<1>"),
-		     PXA_FUNCTION(1, 2, "LDD<1>")),
+		     PXA_FUNCTION(1, 2, "LDD<1>_OUT")),
 	PXA_GPIO_PIN(PXA_PINCTRL_PIN(60),
 		     PXA_FUNCTION(0, 2, "LDD<2>"),
-		     PXA_FUNCTION(1, 2, "LDD<2>")),
+		     PXA_FUNCTION(1, 2, "LDD<2>_OUT")),
 	PXA_GPIO_PIN(PXA_PINCTRL_PIN(61),
 		     PXA_FUNCTION(0, 2, "LDD<3>"),
-		     PXA_FUNCTION(1, 2, "LDD<3>")),
+		     PXA_FUNCTION(1, 2, "LDD<3>_OUT")),
 	PXA_GPIO_PIN(PXA_PINCTRL_PIN(62),
 		     PXA_FUNCTION(0, 2, "LDD<4>"),
-		     PXA_FUNCTION(1, 2, "LDD<4>")),
+		     PXA_FUNCTION(1, 2, "LDD<4>_OUT")),
 	PXA_GPIO_PIN(PXA_PINCTRL_PIN(63),
 		     PXA_FUNCTION(0, 2, "LDD<5>"),
-		     PXA_FUNCTION(1, 2, "LDD<5>")),
+		     PXA_FUNCTION(1, 2, "LDD<5>_OUT")),
 	PXA_GPIO_PIN(PXA_PINCTRL_PIN(64),
 		     PXA_FUNCTION(0, 2, "LDD<6>"),
-		     PXA_FUNCTION(1, 2, "LDD<6>")),
+		     PXA_FUNCTION(1, 2, "LDD<6>_OUT")),
 	PXA_GPIO_PIN(PXA_PINCTRL_PIN(65),
 		     PXA_FUNCTION(0, 2, "LDD<7>"),
-		     PXA_FUNCTION(1, 2, "LDD<7>")),
+		     PXA_FUNCTION(1, 2, "LDD<7>_OUT")),
 	PXA_GPIO_PIN(PXA_PINCTRL_PIN(66),
 		     PXA_FUNCTION(0, 2, "LDD<8>"),
-		     PXA_FUNCTION(1, 2, "LDD<8>")),
+		     PXA_FUNCTION(1, 2, "LDD<8>_OUT")),
 	PXA_GPIO_PIN(PXA_PINCTRL_PIN(67),
 		     PXA_FUNCTION(0, 2, "LDD<9>"),
-		     PXA_FUNCTION(1, 2, "LDD<9>")),
+		     PXA_FUNCTION(1, 2, "LDD<9>_OUT")),
 	PXA_GPIO_PIN(PXA_PINCTRL_PIN(68),
 		     PXA_FUNCTION(0, 2, "LDD<10>"),
-		     PXA_FUNCTION(1, 2, "LDD<10>")),
+		     PXA_FUNCTION(1, 2, "LDD<10>_OUT")),
 	PXA_GPIO_PIN(PXA_PINCTRL_PIN(69),
 		     PXA_FUNCTION(0, 2, "LDD<11>"),
-		     PXA_FUNCTION(1, 2, "LDD<11>")),
+		     PXA_FUNCTION(1, 2, "LDD<11>_OUT")),
 	PXA_GPIO_PIN(PXA_PINCTRL_PIN(70),
 		     PXA_FUNCTION(0, 2, "LDD<12>"),
-		     PXA_FUNCTION(1, 2, "LDD<12>")),
+		     PXA_FUNCTION(1, 2, "LDD<12>_OUT")),
 	PXA_GPIO_PIN(PXA_PINCTRL_PIN(71),
 		     PXA_FUNCTION(0, 2, "LDD<13>"),
-		     PXA_FUNCTION(1, 2, "LDD<13>")),
+		     PXA_FUNCTION(1, 2, "LDD<13>_OUT")),
 	PXA_GPIO_PIN(PXA_PINCTRL_PIN(72),
 		     PXA_FUNCTION(0, 2, "LDD<14>"),
-		     PXA_FUNCTION(1, 2, "LDD<14>")),
+		     PXA_FUNCTION(1, 2, "LDD<14>_OUT")),
 	PXA_GPIO_PIN(PXA_PINCTRL_PIN(73),
 		     PXA_FUNCTION(0, 2, "LDD<15>"),
-		     PXA_FUNCTION(1, 2, "LDD<15>")),
+		     PXA_FUNCTION(1, 2, "LDD<15>_OUT")),
 	PXA_GPIO_PIN(PXA_PINCTRL_PIN(74),
 		     PXA_FUNCTION(1, 2, "L_FCLK_RD")),
 	PXA_GPIO_PIN(PXA_PINCTRL_PIN(75),

-- 
2.98.0

