From: Mayank Raut <msingh2127@gmail.com>
Date: Tue, 22 Dec 2026 09:07:56 +0000
Subject: [PATCH v2 4/4] clk: meson: s4: Add SC2 peripheral controller data
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261222-sc2-clk-v2-4-028b71d9e1a6@gmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797930473; l=3718;
 i=msingh2127@gmail.com; s=20261216; h=from:subject:message-id;
 bh=dNb/G9/+7d16Ldo3xiDbLO8doZ22+rj5Hb1PQDPIaP4=;
 b=sjmW7mrv2zSdvAhYx1SaQjh/mX5VMxBE/tQmRLq10joV9Lo9BquStqbziYVFvmYh/nR/5g1bU
 3x90iUkM72cDL6L1q0sRTYiIhcx7didDBHGph6lCvd4URD8+yQYDP3L
X-Developer-Key: i=msingh2127@gmail.com; a=ed25519;
 pk=ovdfAebwOSneWpC4XMCc7d3WfD6+yQ/WxX4HXjHzoWc=
X-Endpoint-Received: by B4 Relay for msingh2127@gmail.com/20261216 with auth_id=1898
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

SC2 lacks the demodulator control register (0x200), which on S4 also
drives the external ADC clock. Keep the demodulator gate and both clock
paths on S4 only, leave their IDs empty on SC2 and share the remaining
definitions. This includes the HDCP22 gate and the HDCP22 ESM and SKP
clocks, which SC2 has at the same registers as S4.

Only expose the common subset for initial SC2 support. SC2-specific
peripherals can be added separately as their consumers are enabled.

Link: https://lore.kernel.org/r/e6eac847-05cb-4488-af21-0c9c62e297bf@amlogic.com
Link: https://lore.kernel.org/r/25249fa0-cb0c-4102-be2c-9e37f225ef1b@amlogic.com
Signed-off-by: Mayank Raut <msingh2127@gmail.com>
---
 drivers/clk/meson/s4-peripherals.c | 23 +++++++++++++++++++----
 1 file changed, 19 insertions(+), 4 deletions(-)

diff --git a/drivers/clk/meson/s4-peripherals.c b/drivers/clk/meson/s4-peripherals.c
index 0d275628e78f..5742b8fec18a 100644
--- a/drivers/clk/meson/s4-peripherals.c
+++ b/drivers/clk/meson/s4-peripherals.c
@@ -2999,8 +2999,8 @@ static S4_PCLK(s4_pwm_ef,	CLKCTRL_SYS_CLK_EN0_REG3,  9, CLK_IGNORE_UNUSED);
 static S4_PCLK(s4_pwm_gh,	CLKCTRL_SYS_CLK_EN0_REG3, 10, CLK_IGNORE_UNUSED);
 static S4_PCLK(s4_pwm_ij,	CLKCTRL_SYS_CLK_EN0_REG3, 11, CLK_IGNORE_UNUSED);
 
-/* Array of all clocks provided by this provider */
-static struct clk_hw *s4_peripherals_hw_clks[] = {
+/* Clocks shared by S4 and SC2 */
+static struct clk_hw *s4_peripherals_hw_clks[CLKID_ADC_EXTCLK_IN + 1] = {
 	[CLKID_RTC_32K_CLKIN]		= &s4_rtc_32k_by_oscin_clkin.hw,
 	[CLKID_RTC_32K_DIV]		= &s4_rtc_32k_by_oscin_div.hw,
 	[CLKID_RTC_32K_SEL]		= &s4_rtc_32k_by_oscin_sel.hw,
@@ -3211,7 +3211,6 @@ static struct clk_hw *s4_peripherals_hw_clks[] = {
 	[CLKID_RSA]			= &s4_rsa.hw,
 	[CLKID_CPU_DEBUG]		= &s4_cpu_debug.hw,
 	[CLKID_VPU_INTR]		= &s4_vpu_intr.hw,
-	[CLKID_DEMOD]			= &s4_demod.hw,
 	[CLKID_SAR_ADC]			= &s4_sar_adc.hw,
 	[CLKID_GIC]			= &s4_gic.hw,
 	[CLKID_PWM_AB]			= &s4_pwm_ab.hw,
@@ -3230,6 +3229,10 @@ static struct clk_hw *s4_peripherals_hw_clks[] = {
 	[CLKID_CDAC_SEL]		= &s4_cdac_sel.hw,
 	[CLKID_CDAC_DIV]		= &s4_cdac_div.hw,
 	[CLKID_CDAC]			= &s4_cdac.hw,
+};
+
+static struct clk_hw *s4_peripherals_soc_clks[ARRAY_SIZE(s4_peripherals_hw_clks)] = {
+	[CLKID_DEMOD]			= &s4_demod.hw,
 	[CLKID_DEMOD_CORE_SEL]		= &s4_demod_core_sel.hw,
 	[CLKID_DEMOD_CORE_DIV]		= &s4_demod_core_div.hw,
 	[CLKID_DEMOD_CORE]		= &s4_demod_core.hw,
@@ -3239,6 +3242,14 @@ static struct clk_hw *s4_peripherals_hw_clks[] = {
 };
 
 static const struct meson_clkc_data s4_peripherals_clkc_data = {
+	.hw_clks = {
+		.hws = s4_peripherals_hw_clks,
+		.num = ARRAY_SIZE(s4_peripherals_hw_clks),
+		.soc_hws = s4_peripherals_soc_clks,
+	},
+};
+
+static const struct meson_clkc_data sc2_peripherals_clkc_data = {
 	.hw_clks = {
 		.hws = s4_peripherals_hw_clks,
 		.num = ARRAY_SIZE(s4_peripherals_hw_clks),
@@ -3250,6 +3261,10 @@ static const struct of_device_id s4_peripherals_clkc_match_table[] = {
 		.compatible = "amlogic,s4-peripherals-clkc",
 		.data = &s4_peripherals_clkc_data,
 	},
+	{
+		.compatible = "amlogic,sc2-peripherals-clkc",
+		.data = &sc2_peripherals_clkc_data,
+	},
 	{}
 };
 MODULE_DEVICE_TABLE(of, s4_peripherals_clkc_match_table);
@@ -3263,7 +3278,7 @@ static struct platform_driver s4_peripherals_clkc_driver = {
 };
 module_platform_driver(s4_peripherals_clkc_driver);
 
-MODULE_DESCRIPTION("Amlogic S4 Peripherals Clock Controller driver");
+MODULE_DESCRIPTION("Amlogic S4 and SC2 Peripherals Clock Controller driver");
 MODULE_AUTHOR("Yu Tu <yu.tu@amlogic.com>");
 MODULE_LICENSE("GPL");
 MODULE_IMPORT_NS("CLK_MESON");

-- 
2.43.0

