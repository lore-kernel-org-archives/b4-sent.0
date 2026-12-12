From: Ronald Claveau <linux-kernel-dev@aliel.fr>
Date: Sat, 12 Dec 2026 21:45:01 +0100
Subject: [PATCH RFC/RFT v2 04/18] clk: meson: gxbb: enable rate setting for
 HDMI PLL
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261212-aml_pll_clock-v2-4-e23b60e8a3d8@aliel.fr>
References: <20261212-aml_pll_clock-v2-0-e23b60e8a3d8@aliel.fr>
In-Reply-To: <20261212-aml_pll_clock-v2-0-e23b60e8a3d8@aliel.fr>
To: Neil Armstrong <neil.armstrong@linaro.org>, 
 Jerome Brunet <jbrunet@baylibre.com>, Stephen Boyd <sboyd@kernel.org>, 
 Brian Masney <bmasney+clk@redhat.com>, Kevin Hilman <khilman@baylibre.com>, 
 Martin Blumenstingl <martin.blumenstingl@googlemail.com>, 
 Jian Hu <jian.hu@amlogic.com>, David Airlie <airlied@gmail.com>, 
 Simona Vetter <simona@ffwll.ch>, 
 Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: linux-amlogic@lists.infradead.org, linux-clk@vger.kernel.org, 
 Ronald Claveau <linux-kernel-dev@aliel.fr>, 
 linux-arm-kernel@lists.infradead.org, linux-kernel@vger.kernel.org, 
 dri-devel@lists.freedesktop.org, devicetree@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=3897;
 i=linux-kernel-dev@aliel.fr; h=from:subject:message-id;
 bh=IrvPjPUbSFkor3uds/TszxMYFCHhHQtX/gfYVHTT2iA=;
 b=owGbwMvMwCWm1SvKXP3cUInxtFoSQ7bsptyTSa5Pj2+07c6d/9pupUmk5P9rC5Lf8O1fXvrhZ
 NO3qhcWHaUsDGJcDLJiiiz9cy1PvLt89MzXPeopMHNYmUCGMHBxCsBEZJ8z/Pc/KJraznXo3Yqf
 x+QVPL2uHxF/wmAS2m57IvHY+e8cMr8Z/jtMWGwusvhzs8jqJflrxLemf676nHA7nbOWkXHlXbu
 UrRwA
X-Developer-Key: i=linux-kernel-dev@aliel.fr; a=openpgp;
 fpr=DFD863F61375BF917F0012173953305EF1D0EC3E
X-Endpoint-Received: by B4 Relay for linux-kernel-dev@aliel.fr/default with auth_id=744
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Currently, the GXBB HDMI PLL and its output dividers are registered
with read-only operations, leaving HDMI clock configuration to the
display driver via direct register writes.

Configure the multiplier range, initialization register sequence, and
`frac_mode` parameter for `gxbb_hdmi_pll_dco`, and switch it along with
the `hdmi_pll_od`, `hdmi_pll_od2`, and `hdmi_pll` dividers from read-only
to read-write clock ops.

Also drop `CLK_SET_RATE_PARENT` from the output dividers so they can
scale independently without always propagating rate changes up to the
DCO.

Signed-off-by: Ronald Claveau <linux-kernel-dev@aliel.fr>
---
 drivers/clk/meson/gxbb.c | 37 +++++++++++++++++++++++++++++--------
 1 file changed, 29 insertions(+), 8 deletions(-)

diff --git a/drivers/clk/meson/gxbb.c b/drivers/clk/meson/gxbb.c
index 69ba06c367f2..e33d35505692 100644
--- a/drivers/clk/meson/gxbb.c
+++ b/drivers/clk/meson/gxbb.c
@@ -233,6 +233,18 @@ static struct clk_regmap gxbb_hdmi_prediv = {
 	},
 };
 
+static const struct pll_mult_range gxbb_hdmi_pll_mult_range = {
+	.min = 53,
+	.max = 123,
+};
+
+static const struct reg_sequence gxbb_hdmi_pll_init_regs[] = {
+	{ .reg = HHI_HDMI_PLL_CNTL3, .def = 0x0d5c5091 },
+	{ .reg = HHI_HDMI_PLL_CNTL4, .def = 0x801da72c },
+	{ .reg = HHI_HDMI_PLL_CNTL5, .def = 0x71486980 },
+	{ .reg = HHI_HDMI_PLL_CNTL6, .def = 0x00000e55 },
+};
+
 static struct clk_regmap gxbb_hdmi_pll_dco = {
 	.data = &(struct meson_clk_pll_data){
 		.en = {
@@ -250,6 +262,11 @@ static struct clk_regmap gxbb_hdmi_pll_dco = {
 			.shift   = 0,
 			.width   = 12,
 		},
+		.frac_mode = {
+			.reg_off = HHI_HDMI_PLL_CNTL2,
+			.shift   = 14,
+			.width   = 1,
+		},
 		.l = {
 			.reg_off = HHI_HDMI_PLL_CNTL,
 			.shift   = 31,
@@ -260,10 +277,14 @@ static struct clk_regmap gxbb_hdmi_pll_dco = {
 			.shift   = 28,
 			.width   = 1,
 		},
+		.range = &gxbb_hdmi_pll_mult_range,
+		.init_regs = gxbb_hdmi_pll_init_regs,
+		.init_count = ARRAY_SIZE(gxbb_hdmi_pll_init_regs),
+		.flags = CLK_MESON_PLL_ROUND_CLOSEST,
 	},
 	.hw.init = &(struct clk_init_data){
 		.name = "hdmi_pll_dco",
-		.ops = &meson_clk_pll_ro_ops,
+		.ops = &meson_clk_pll_ops,
 		.parent_hws = (const struct clk_hw *[]) {
 			&gxbb_hdmi_prediv.hw
 		},
@@ -272,7 +293,7 @@ static struct clk_regmap gxbb_hdmi_pll_dco = {
 		 * Display directly handle hdmi pll registers ATM, we need
 		 * NOCACHE to keep our view of the clock as accurate as possible
 		 */
-		.flags = CLK_GET_RATE_NOCACHE,
+		.flags = CLK_GET_RATE_NOCACHE | CLK_IGNORE_UNUSED,
 	},
 };
 
@@ -360,12 +381,12 @@ static struct clk_regmap gxbb_hdmi_pll_od = {
 	},
 	.hw.init = &(struct clk_init_data){
 		.name = "hdmi_pll_od",
-		.ops = &clk_regmap_divider_ro_ops,
+		.ops = &clk_regmap_divider_ops,
 		.parent_hws = (const struct clk_hw *[]) {
 			&gxbb_hdmi_pll_dco.hw
 		},
 		.num_parents = 1,
-		.flags = CLK_GET_RATE_NOCACHE | CLK_SET_RATE_PARENT,
+		.flags = CLK_GET_RATE_NOCACHE,
 	},
 };
 
@@ -378,12 +399,12 @@ static struct clk_regmap gxbb_hdmi_pll_od2 = {
 	},
 	.hw.init = &(struct clk_init_data){
 		.name = "hdmi_pll_od2",
-		.ops = &clk_regmap_divider_ro_ops,
+		.ops = &clk_regmap_divider_ops,
 		.parent_hws = (const struct clk_hw *[]) {
 			&gxbb_hdmi_pll_od.hw
 		},
 		.num_parents = 1,
-		.flags = CLK_GET_RATE_NOCACHE | CLK_SET_RATE_PARENT,
+		.flags = CLK_GET_RATE_NOCACHE,
 	},
 };
 
@@ -396,12 +417,12 @@ static struct clk_regmap gxbb_hdmi_pll = {
 	},
 	.hw.init = &(struct clk_init_data){
 		.name = "hdmi_pll",
-		.ops = &clk_regmap_divider_ro_ops,
+		.ops = &clk_regmap_divider_ops,
 		.parent_hws = (const struct clk_hw *[]) {
 			&gxbb_hdmi_pll_od2.hw
 		},
 		.num_parents = 1,
-		.flags = CLK_GET_RATE_NOCACHE | CLK_SET_RATE_PARENT,
+		.flags = CLK_GET_RATE_NOCACHE,
 	},
 };
 

-- 
2.56.1

