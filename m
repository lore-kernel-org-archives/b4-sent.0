From: Ronald Claveau <linux-kernel-dev@aliel.fr>
Date: Thu, 17 Dec 2026 19:23:59 +0100
Subject: [PATCH RFT v3 10/11] clk: meson: g12a: enable rate setting for
 HDMI PLL
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261217-aml_pll_clock-v3-10-a4a73d5a8d9a@aliel.fr>
References: <20261217-aml_pll_clock-v3-0-a4a73d5a8d9a@aliel.fr>
In-Reply-To: <20261217-aml_pll_clock-v3-0-a4a73d5a8d9a@aliel.fr>
To: Neil Armstrong <neil.armstrong@linaro.org>, 
 Jerome Brunet <jbrunet@baylibre.com>, Stephen Boyd <sboyd@kernel.org>, 
 Brian Masney <bmasney+clk@redhat.com>, Kevin Hilman <khilman@baylibre.com>, 
 Martin Blumenstingl <martin.blumenstingl@googlemail.com>, 
 Jian Hu <jian.hu@amlogic.com>
Cc: Lucas Tanure <tanure@linux.com>, linux-amlogic@lists.infradead.org, 
 linux-clk@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-kernel@vger.kernel.org, Ronald Claveau <linux-kernel-dev@aliel.fr>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=5101;
 i=linux-kernel-dev@aliel.fr; h=from:subject:message-id;
 bh=u0Z0qOdSnlndMqyrTuarH2GERHcx3mx/UOFGdjWRdZI=;
 b=owGbwMvMwCWm1SvKXP3cUInxtFoSQ7aKxplZ5uasXi7L7dc3VdXGKf71v2E/de6KhqIsV08j7
 VQvI4eOUhYGMS4GWTFFlv65lifeXT565use9RSYOaxMIEMYuDgFYCLsixn+mbKvC5wrteNiXqq9
 fVTJi5fzHH/03dizM4jh9DENtXWf1zH8M7pT6/A8WO3CeeGKfW0X9pTF3YhNvbi38OKiGeqqx6/
 MZQAA
X-Developer-Key: i=linux-kernel-dev@aliel.fr; a=openpgp;
 fpr=DFD863F61375BF917F0012173953305EF1D0EC3E
X-Endpoint-Received: by B4 Relay for linux-kernel-dev@aliel.fr/default with auth_id=744
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The G12A HDMI PLL DCO and its output dividers are currently registered
with read-only operations.

Configure the multiplier range (106 to 247), the initialization register
sequence, and provide a prepare_lock() callback to dynamically adjust
HHI_HDMI_PLL_CNTL3 through HHI_HDMI_PLL_CNTL6 depending on the computed
multiplier (m) and fractional (frac) values before locking the PLL.

Switch `g12a_hdmi_pll_dco` along with the `g12a_hdmi_pll_od`,
`g12a_hdmi_pll_od2`, and `g12a_hdmi_pll` dividers from read-only to
read-write clock ops. Also add `CLK_IGNORE_UNUSED` to the DCO so an
active display clock configured by the bootloader is not gated during
boot, and drop `CLK_SET_RATE_PARENT` from the output dividers so they
can scale independently.

The bootloader may have already enabled the HDMI PLL, in which case the
display it set up keeps running until the display driver takes over.
Resetting the PLL at probe time would interrupt it.

Set CLK_MESON_PLL_NOINIT_ENABLED so that a PLL found enabled at probe
time is left untouched, and init_regs is only applied when it is off.

Signed-off-by: Ronald Claveau <linux-kernel-dev@aliel.fr>
---
 drivers/clk/meson/g12a.c | 56 +++++++++++++++++++++++++++++++++++++++++-------
 1 file changed, 48 insertions(+), 8 deletions(-)

diff --git a/drivers/clk/meson/g12a.c b/drivers/clk/meson/g12a.c
index 667ae27dcadc..9eb1fdb35b65 100644
--- a/drivers/clk/meson/g12a.c
+++ b/drivers/clk/meson/g12a.c
@@ -851,6 +851,40 @@ static struct clk_regmap g12a_hdmi_prediv = {
 	},
 };
 
+static void g12a_hdmi_pll_prepare_lock(struct clk_regmap *clk, unsigned int m,
+				       unsigned int frac)
+{
+	if (m >= 0xf7) {
+		if (frac < 0x10000) {
+			regmap_write(clk->map, HHI_HDMI_PLL_CNTL3, 0x6a685c00);
+			regmap_write(clk->map, HHI_HDMI_PLL_CNTL4, 0x11551293);
+		} else {
+			regmap_write(clk->map, HHI_HDMI_PLL_CNTL3, 0xea68dc00);
+			regmap_write(clk->map, HHI_HDMI_PLL_CNTL4, 0x65771290);
+		}
+		regmap_write(clk->map, HHI_HDMI_PLL_CNTL5, 0x39272000);
+		regmap_write(clk->map, HHI_HDMI_PLL_CNTL6, 0x55540000);
+	} else {
+		regmap_write(clk->map, HHI_HDMI_PLL_CNTL3, 0x0a691c00);
+		regmap_write(clk->map, HHI_HDMI_PLL_CNTL4, 0x33771290);
+		regmap_write(clk->map, HHI_HDMI_PLL_CNTL5, 0x39270000);
+		regmap_write(clk->map, HHI_HDMI_PLL_CNTL6, 0x50540000);
+	}
+}
+
+static const struct pll_mult_range g12a_hdmi_pll_mult_range = {
+	.min = 106,
+	.max = 247,
+};
+
+static const struct reg_sequence g12a_hdmi_pll_init_regs[] = {
+	{ .reg = HHI_HDMI_PLL_CNTL2, .def = 0x00000000 },
+	{ .reg = HHI_HDMI_PLL_CNTL3, .def = 0x0a691c00 },
+	{ .reg = HHI_HDMI_PLL_CNTL4, .def = 0x33771290 },
+	{ .reg = HHI_HDMI_PLL_CNTL5, .def = 0x39270000 },
+	{ .reg = HHI_HDMI_PLL_CNTL6, .def = 0x50540000 },
+};
+
 static struct clk_regmap g12a_hdmi_pll_dco = {
 	.data = &(struct meson_clk_pll_data){
 		.en = {
@@ -878,10 +912,16 @@ static struct clk_regmap g12a_hdmi_pll_dco = {
 			.shift   = 29,
 			.width   = 1,
 		},
+		.range = &g12a_hdmi_pll_mult_range,
+		.init_regs = g12a_hdmi_pll_init_regs,
+		.init_count = ARRAY_SIZE(g12a_hdmi_pll_init_regs),
+		.flags = CLK_MESON_PLL_ROUND_CLOSEST |
+			  CLK_MESON_PLL_NOINIT_ENABLED,
+		.prepare_lock = g12a_hdmi_pll_prepare_lock,
 	},
 	.hw.init = &(struct clk_init_data){
 		.name = "hdmi_pll_dco",
-		.ops = &meson_clk_pll_ro_ops,
+		.ops = &meson_clk_pll_ops,
 		.parent_hws = (const struct clk_hw *[]) {
 			&g12a_hdmi_prediv.hw
 		},
@@ -890,7 +930,7 @@ static struct clk_regmap g12a_hdmi_pll_dco = {
 		 * Display directly handle hdmi pll registers ATM, we need
 		 * NOCACHE to keep our view of the clock as accurate as possible
 		 */
-		.flags = CLK_GET_RATE_NOCACHE,
+		.flags = CLK_GET_RATE_NOCACHE | CLK_IGNORE_UNUSED,
 	},
 };
 
@@ -915,12 +955,12 @@ static struct clk_regmap g12a_hdmi_pll_od = {
 	},
 	.hw.init = &(struct clk_init_data){
 		.name = "hdmi_pll_od",
-		.ops = &clk_regmap_divider_ro_ops,
+		.ops = &clk_regmap_divider_ops,
 		.parent_hws = (const struct clk_hw *[]) {
 			&g12a_hdmi_pll_dco.hw
 		},
 		.num_parents = 1,
-		.flags = CLK_GET_RATE_NOCACHE | CLK_SET_RATE_PARENT,
+		.flags = CLK_GET_RATE_NOCACHE,
 	},
 };
 
@@ -933,12 +973,12 @@ static struct clk_regmap g12a_hdmi_pll_od2 = {
 	},
 	.hw.init = &(struct clk_init_data){
 		.name = "hdmi_pll_od2",
-		.ops = &clk_regmap_divider_ro_ops,
+		.ops = &clk_regmap_divider_ops,
 		.parent_hws = (const struct clk_hw *[]) {
 			&g12a_hdmi_pll_od.hw
 		},
 		.num_parents = 1,
-		.flags = CLK_GET_RATE_NOCACHE | CLK_SET_RATE_PARENT,
+		.flags = CLK_GET_RATE_NOCACHE,
 	},
 };
 
@@ -951,12 +991,12 @@ static struct clk_regmap g12a_hdmi_pll = {
 	},
 	.hw.init = &(struct clk_init_data){
 		.name = "hdmi_pll",
-		.ops = &clk_regmap_divider_ro_ops,
+		.ops = &clk_regmap_divider_ops,
 		.parent_hws = (const struct clk_hw *[]) {
 			&g12a_hdmi_pll_od2.hw
 		},
 		.num_parents = 1,
-		.flags = CLK_GET_RATE_NOCACHE | CLK_SET_RATE_PARENT,
+		.flags = CLK_GET_RATE_NOCACHE,
 	},
 };
 

-- 
2.56.1

