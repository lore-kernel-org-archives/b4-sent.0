From: Mayank Raut <msingh2127@gmail.com>
Date: Tue, 22 Dec 2026 09:07:55 +0000
Subject: [PATCH v2 3/4] clk: meson: s4: Add SC2 PLL controller data
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261222-sc2-clk-v2-3-028b71d9e1a6@gmail.com>
References: <20261222-sc2-clk-v2-0-028b71d9e1a6@gmail.com>
In-Reply-To: <20261222-sc2-clk-v2-0-028b71d9e1a6@gmail.com>
To: Neil Armstrong <neil.armstrong@linaro.org>, 
 Jerome Brunet <jbrunet@baylibre.com>, Stephen Boyd <sboyd@kernel.org>, 
 Brian Masney <bmasney+clk@redhat.com>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: Kevin Hilman <khilman@baylibre.com>, 
 Martin Blumenstingl <martin.blumenstingl@googlemail.com>, 
 Yu Tu <yu.tu@amlogic.com>, linux-amlogic@lists.infradead.org, 
 linux-clk@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, linux-kernel@vger.kernel.org, 
 Jian Hu <jian.hu@amlogic.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797930473; l=6484;
 i=msingh2127@gmail.com; s=20261216; h=from:subject:message-id;
 bh=JvMWFWewrQIMHcDkw60+XMoII/L0cK7FAN/nVUxpMHg=;
 b=gaO4ZKJfFH6oJrW43UpDkrOvzKvxTi3EPVR6FolN8yg/YS9EIyHE0UyI3Mre1s05/9HxX8IqQ
 86lqkCq/M55AeMNoACOjf3S1N2RZMYgRrs5k+oVWmISBuKxSwRjdges
X-Developer-Key: i=msingh2127@gmail.com; a=ed25519;
 pk=ovdfAebwOSneWpC4XMCc7d3WfD6+yQ/WxX4HXjHzoWc=
X-Endpoint-Received: by B4 Relay for msingh2127@gmail.com/20261216 with auth_id=1898
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The HiFi PLL uses a binary fractional base of 2^17 on SC2 rather than
the decimal base of 100000 on S4. Give each provider its own DCO and
output divider so the divider points at the correct parent. Share the
other implemented PLLs. Leave the SC2 PCIe PLL for a separate change.

Link: https://lore.kernel.org/r/e6eac847-05cb-4488-af21-0c9c62e297bf@amlogic.com
Signed-off-by: Mayank Raut <msingh2127@gmail.com>
---
 drivers/clk/meson/s4-pll.c | 129 ++++++++++++++++++++++-----------------------
 1 file changed, 64 insertions(+), 65 deletions(-)

diff --git a/drivers/clk/meson/s4-pll.c b/drivers/clk/meson/s4-pll.c
index 56ce6f566e53..69381ecc6812 100644
--- a/drivers/clk/meson/s4-pll.c
+++ b/drivers/clk/meson/s4-pll.c
@@ -361,71 +361,47 @@ static const struct reg_sequence s4_hifi_pll_init_regs[] = {
 	{ .reg = ANACTRL_HIFIPLL_CTRL6,	.def = 0x56540000 }
 };
 
+#define HIFI_PLL_DATA(_frac_max) {					\
+	.en = { ANACTRL_HIFIPLL_CTRL0, 28, 1 },				\
+	.m = { ANACTRL_HIFIPLL_CTRL0, 0, 8 },				\
+	.n = { ANACTRL_HIFIPLL_CTRL0, 10, 5 },				\
+	.frac = { ANACTRL_HIFIPLL_CTRL1, 0, 17 },			\
+	.l = { ANACTRL_HIFIPLL_CTRL0, 31, 1 },				\
+	.rst = { ANACTRL_HIFIPLL_CTRL0, 29, 1 },			\
+	.range = &s4_gp0_pll_mult_range,				\
+	.init_regs = s4_hifi_pll_init_regs,				\
+	.init_count = ARRAY_SIZE(s4_hifi_pll_init_regs),		\
+	.frac_max = (_frac_max),					\
+	.flags = CLK_MESON_PLL_ROUND_CLOSEST,				\
+}
+
+static struct clk_regmap_div_data hifi_pll_div_data = {
+	.offset = ANACTRL_HIFIPLL_CTRL0,
+	.shift = 16,
+	.width = 2,
+	.flags = CLK_DIVIDER_POWER_OF_TWO | CLK_DIVIDER_ROUND_CLOSEST,
+};
+
 static struct clk_regmap s4_hifi_pll_dco = {
-	.data = &(struct meson_clk_pll_data){
-		.en = {
-			.reg_off = ANACTRL_HIFIPLL_CTRL0,
-			.shift   = 28,
-			.width   = 1,
-		},
-		.m = {
-			.reg_off = ANACTRL_HIFIPLL_CTRL0,
-			.shift   = 0,
-			.width   = 8,
-		},
-		.n = {
-			.reg_off = ANACTRL_HIFIPLL_CTRL0,
-			.shift   = 10,
-			.width   = 5,
-		},
-		.frac = {
-			.reg_off = ANACTRL_HIFIPLL_CTRL1,
-			.shift   = 0,
-			.width   = 17,
-		},
-		.l = {
-			.reg_off = ANACTRL_HIFIPLL_CTRL0,
-			.shift   = 31,
-			.width   = 1,
-		},
-		.rst = {
-			.reg_off = ANACTRL_HIFIPLL_CTRL0,
-			.shift   = 29,
-			.width   = 1,
-		},
-		.range = &s4_gp0_pll_mult_range,
-		.init_regs = s4_hifi_pll_init_regs,
-		.init_count = ARRAY_SIZE(s4_hifi_pll_init_regs),
-		.frac_max = 100000,
-		.flags = CLK_MESON_PLL_ROUND_CLOSEST,
-	},
-	.hw.init = &(struct clk_init_data){
-		.name = "hifi_pll_dco",
-		.ops = &meson_clk_pll_ops,
-		.parent_data = (const struct clk_parent_data []) {
-			{ .fw_name = "xtal", }
-		},
-		.num_parents = 1,
-	},
+	.data = &(struct meson_clk_pll_data)HIFI_PLL_DATA(100000),
+	.hw.init = CLK_HW_INIT_FW_NAME("hifi_pll_dco", "xtal", &meson_clk_pll_ops, 0),
 };
 
 static struct clk_regmap s4_hifi_pll = {
-	.data = &(struct clk_regmap_div_data){
-		.offset = ANACTRL_HIFIPLL_CTRL0,
-		.shift = 16,
-		.width = 2,
-		.flags = (CLK_DIVIDER_POWER_OF_TWO |
-			  CLK_DIVIDER_ROUND_CLOSEST),
-	},
-	.hw.init = &(struct clk_init_data){
-		.name = "hifi_pll",
-		.ops = &clk_regmap_divider_ops,
-		.parent_hws = (const struct clk_hw *[]) {
-			&s4_hifi_pll_dco.hw
-		},
-		.num_parents = 1,
-		.flags = CLK_SET_RATE_PARENT,
-	},
+	.data = &hifi_pll_div_data,
+	.hw.init = CLK_HW_INIT_HW("hifi_pll", &s4_hifi_pll_dco.hw,
+				   &clk_regmap_divider_ops, CLK_SET_RATE_PARENT),
+};
+
+static struct clk_regmap sc2_hifi_pll_dco = {
+	.data = &(struct meson_clk_pll_data)HIFI_PLL_DATA(BIT(17)),
+	.hw.init = CLK_HW_INIT_FW_NAME("hifi_pll_dco", "xtal", &meson_clk_pll_ops, 0),
+};
+
+static struct clk_regmap sc2_hifi_pll = {
+	.data = &hifi_pll_div_data,
+	.hw.init = CLK_HW_INIT_HW("hifi_pll", &sc2_hifi_pll_dco.hw,
+				   &clk_regmap_divider_ops, CLK_SET_RATE_PARENT),
 };
 
 static struct clk_regmap s4_hdmi_pll_dco = {
@@ -758,7 +734,7 @@ static struct clk_regmap s4_mpll3 = {
 	},
 };
 
-/* Array of all clocks provided by this provider */
+/* Clocks shared by S4 and SC2 */
 static struct clk_hw *s4_pll_hw_clks[] = {
 	[CLKID_FIXED_PLL_DCO]		= &s4_fixed_pll_dco.hw,
 	[CLKID_FIXED_PLL]		= &s4_fixed_pll.hw,
@@ -776,8 +752,6 @@ static struct clk_hw *s4_pll_hw_clks[] = {
 	[CLKID_FCLK_DIV2P5]		= &s4_fclk_div2p5.hw,
 	[CLKID_GP0_PLL_DCO]		= &s4_gp0_pll_dco.hw,
 	[CLKID_GP0_PLL]			= &s4_gp0_pll.hw,
-	[CLKID_HIFI_PLL_DCO]		= &s4_hifi_pll_dco.hw,
-	[CLKID_HIFI_PLL]		= &s4_hifi_pll.hw,
 	[CLKID_HDMI_PLL_DCO]		= &s4_hdmi_pll_dco.hw,
 	[CLKID_HDMI_PLL_OD]		= &s4_hdmi_pll_od.hw,
 	[CLKID_HDMI_PLL]		= &s4_hdmi_pll.hw,
@@ -794,6 +768,16 @@ static struct clk_hw *s4_pll_hw_clks[] = {
 	[CLKID_MPLL3]			= &s4_mpll3.hw,
 };
 
+static struct clk_hw *s4_pll_soc_clks[ARRAY_SIZE(s4_pll_hw_clks)] = {
+	[CLKID_HIFI_PLL_DCO]		= &s4_hifi_pll_dco.hw,
+	[CLKID_HIFI_PLL]		= &s4_hifi_pll.hw,
+};
+
+static struct clk_hw *sc2_pll_soc_clks[ARRAY_SIZE(s4_pll_hw_clks)] = {
+	[CLKID_HIFI_PLL_DCO]		= &sc2_hifi_pll_dco.hw,
+	[CLKID_HIFI_PLL]		= &sc2_hifi_pll.hw,
+};
+
 static const struct reg_sequence s4_pll_init_regs[] = {
 	{ .reg = ANACTRL_MPLL_CTRL0,	.def = 0x00000543 },
 };
@@ -802,6 +786,17 @@ static const struct meson_clkc_data s4_pll_clkc_data = {
 	.hw_clks = {
 		.hws = s4_pll_hw_clks,
 		.num = ARRAY_SIZE(s4_pll_hw_clks),
+		.soc_hws = s4_pll_soc_clks,
+	},
+	.init_regs = s4_pll_init_regs,
+	.init_count = ARRAY_SIZE(s4_pll_init_regs),
+};
+
+static const struct meson_clkc_data sc2_pll_clkc_data = {
+	.hw_clks = {
+		.hws = s4_pll_hw_clks,
+		.num = ARRAY_SIZE(s4_pll_hw_clks),
+		.soc_hws = sc2_pll_soc_clks,
 	},
 	.init_regs = s4_pll_init_regs,
 	.init_count = ARRAY_SIZE(s4_pll_init_regs),
@@ -812,6 +807,10 @@ static const struct of_device_id s4_pll_clkc_match_table[] = {
 		.compatible = "amlogic,s4-pll-clkc",
 		.data = &s4_pll_clkc_data,
 	},
+	{
+		.compatible = "amlogic,sc2-pll-clkc",
+		.data = &sc2_pll_clkc_data,
+	},
 	{}
 };
 MODULE_DEVICE_TABLE(of, s4_pll_clkc_match_table);
@@ -825,7 +824,7 @@ static struct platform_driver s4_pll_clkc_driver = {
 };
 module_platform_driver(s4_pll_clkc_driver);
 
-MODULE_DESCRIPTION("Amlogic S4 PLL Clock Controller driver");
+MODULE_DESCRIPTION("Amlogic S4 and SC2 PLL Clock Controller driver");
 MODULE_AUTHOR("Yu Tu <yu.tu@amlogic.com>");
 MODULE_LICENSE("GPL");
 MODULE_IMPORT_NS("CLK_MESON");

-- 
2.43.0

