From: Jian Hu <jian.hu@amlogic.com>
Date: Wed, 30 Dec 2026 20:15:53 +0800
Subject: [PATCH RFT v5 14/16] clk: meson: s7: Model the PLL pre-divider as
 a divider clock
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261230-meson_refactor_n-v5-14-d2400c9284d9@amlogic.com>
References: <20261230-meson_refactor_n-v5-0-d2400c9284d9@amlogic.com>
In-Reply-To: <20261230-meson_refactor_n-v5-0-d2400c9284d9@amlogic.com>
To: Stephen Boyd <sboyd@kernel.org>, Brian Masney <bmasney+clk@redhat.com>, 
 Jerome Brunet <jbrunet+clk@baylibre.com>, 
 Neil Armstrong <neil.armstrong@linaro.org>, 
 Jerome Brunet <jbrunet@baylibre.com>, Kevin Hilman <khilman@baylibre.com>, 
 Martin Blumenstingl <martin.blumenstingl@googlemail.com>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Michael Turquette <mturquette@baylibre.com>, 
 James Hogan <jhogan@kernel.org>, Michael Turquette <mturquette@linaro.org>, 
 Haojian Zhuang <haojian.zhuang@gmail.com>, Andrew Lunn <andrew@lunn.ch>, 
 Arnd Bergmann <arnd@arndb.de>, Rob Herring <rob.herring@calxeda.com>
Cc: Carlo Caione <ccaione@baylibre.com>, linux-clk@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-amlogic@lists.infradead.org, 
 linux-arm-kernel@lists.infradead.org, devicetree@vger.kernel.org, 
 Jian Hu <jian.hu@amlogic.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798632963; l=2185;
 i=jian.hu@amlogic.com; s=20260415; h=from:subject:message-id;
 bh=o9NM/xRZ2K5CU+Tmj3qIMQMIeuTd62xPaReHHCfAsQM=;
 b=jWJ0HY5toMA81FylDyWOxF7C/8RsMxsgSa/36YdT+vad95WdbnvJMYveul/pM343RbOcTRC/Q
 HMo5SyGcLvVCxoAL0mvqtDGoBuejkd0Nl5+cUwdW+/YwvxP+HIfFQ8M
X-Developer-Key: i=jian.hu@amlogic.com; a=ed25519;
 pk=zHUE+rNtH9z+Sb8au1/elWknjFQmy5QDVkBoxleuOIA=
X-Endpoint-Received: by B4 Relay for jian.hu@amlogic.com/20260415 with auth_id=735
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The pre-divider is currently described by a dedicated n parameter,
although it is a plain divider between the input clock and the DCO.

Model it as a regular divider clock and make it the parent of the DCO.

Tested-by: Carlo Caione <ccaione@baylibre.com>
Signed-off-by: Jian Hu <jian.hu@amlogic.com>
---
 drivers/clk/meson/s7-pll.c | 27 ++++++++++++++++++++-------
 1 file changed, 20 insertions(+), 7 deletions(-)

diff --git a/drivers/clk/meson/s7-pll.c b/drivers/clk/meson/s7-pll.c
index 5b115c3ff35e..35ab6d13ae18 100644
--- a/drivers/clk/meson/s7-pll.c
+++ b/drivers/clk/meson/s7-pll.c
@@ -38,6 +38,23 @@
 #define HDMIPLL_CTRL3			0x1cc
 #define HDMIPLL_STS			0x1dc
 
+static struct clk_regmap s7_fixed_pll_prediv = {
+	.data = &(struct clk_regmap_div_data) {
+		.offset = FIXPLL_CTRL0,
+		.shift	= 11,
+		.width	= 5,
+		.flags	= CLK_DIVIDER_ONE_BASED | CLK_DIVIDER_INVALID_ZERO,
+	},
+	.hw.init = &(struct clk_init_data) {
+		.name = "fixed_pll_prediv",
+		.ops = &clk_regmap_divider_ro_ops,
+		.parent_data = &(const struct clk_parent_data) {
+			.fw_name = "fix",
+		},
+		.num_parents = 1,
+	},
+};
+
 static struct clk_regmap s7_fixed_pll_vco = {
 	.data = &(struct meson_clk_pll_data) {
 		.en = {
@@ -50,11 +67,6 @@ static struct clk_regmap s7_fixed_pll_vco = {
 			.shift   = 0,
 			.width   = 9,
 		},
-		.n = {
-			.reg_off = FIXPLL_CTRL0,
-			.shift   = 11,
-			.width   = 5,
-		},
 		.l = {
 			.reg_off = FIXPLL_STS,
 			.shift   = 31,
@@ -69,8 +81,8 @@ static struct clk_regmap s7_fixed_pll_vco = {
 	.hw.init = &(struct clk_init_data) {
 		.name = "fixed_pll_vco",
 		.ops = &meson_clk_pll_ro_ops,
-		.parent_data = &(const struct clk_parent_data) {
-			.fw_name = "fix",
+		.parent_hws = (const struct clk_hw *[]) {
+			&s7_fixed_pll_prediv.hw
 		},
 		.num_parents = 1,
 	},
@@ -631,6 +643,7 @@ static struct clk_regmap s7_hdmi_pll_pix = {
 };
 
 static struct clk_hw *s7_pll_hws[] = {
+	[CLKID_FIXED_PLL_PREDIV]	= &s7_fixed_pll_prediv.hw,
 	[CLKID_FIXED_PLL_VCO]		= &s7_fixed_pll_vco.hw,
 	[CLKID_FIXED_PLL]		= &s7_fixed_pll.hw,
 	[CLKID_FCLK_DIV2_DIV]		= &s7_fclk_div2_div.hw,

-- 
2.47.1

