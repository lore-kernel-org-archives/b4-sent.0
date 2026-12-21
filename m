From: Jiang Tianyou <jiangtianyou189@gmail.com>
Date: Mon, 21 Dec 2026 13:27:23 +0000
Subject: [PATCH v4 4/4] clk: samsung: exynos7: Expose MCT and AUD clocks
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261221-clk-exynos7-peric-mct-aud-v4-4-9de60e4c7917@gmail.com>
References: <20261221-clk-exynos7-peric-mct-aud-v4-0-9de60e4c7917@gmail.com>
In-Reply-To: <20261221-clk-exynos7-peric-mct-aud-v4-0-9de60e4c7917@gmail.com>
To: bmasney+clk@redhat.com, s.nawrocki@samsung.com, 
 jbrunet+clk@baylibre.com, krzk@kernel.org, conor+dt@kernel.org, 
 sboyd@kernel.org, cw00.choi@samsung.com, robh@kernel.org, 
 peter.griffin@linaro.org
Cc: linux-samsung-soc@vger.kernel.org, alim.akhtar@samsung.com, 
 linux-kernel@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 devicetree@vger.kernel.org, linux-clk@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797859639; l=3390;
 i=jiangtianyou189@gmail.com; s=default; h=from:subject:message-id;
 bh=acKT0Yjxv/4uPLLsQggaS/irHj7o+OalZXYM+m+UpX8=;
 b=HjZrv6XVq1LGSHjXT6voL6rY2jE2o7zysUGEvIuPceV4xqwNdwGErMqUVNJsiq2yROzMXsjrx
 OzWbj1POrecBOwWERN4PnX2PO1Le2MpEx+O6rPZDQVcntPj9DNFaHZc
X-Developer-Key: i=jiangtianyou189@gmail.com; a=ed25519;
 pk=4uLehdKTyYvyZDq7e33C2k5cY7Jo95krjI//yU5NOKo=
X-Endpoint-Received: by B4 Relay for jiangtianyou189@gmail.com/default with auth_id=1914
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Export the existing AUD UART gates and add the audio SRAM gate next to
the DMA controller on the AUD bus. The two bus clocks supply the
Exynos7420 LPASS reset sequence.

Register the MCT APB clock at PERIS bit 5. Older device trees use the
architected timer without requesting an MCT clock, so leave the firmware
gate state alone during unused clock cleanup.

Signed-off-by: Jiang Tianyou <jiangtianyou189@gmail.com>
---
 drivers/clk/samsung/clk-exynos7.c | 14 ++++++++++----
 1 file changed, 10 insertions(+), 4 deletions(-)

diff --git a/drivers/clk/samsung/clk-exynos7.c b/drivers/clk/samsung/clk-exynos7.c
index cd86196..cb28b2b 100644
--- a/drivers/clk/samsung/clk-exynos7.c
+++ b/drivers/clk/samsung/clk-exynos7.c
@@ -38,11 +38,11 @@
 #define CLKS_NR_CCORE			(PCLK_RTC + 1)
 #define CLKS_NR_PERIC0			(PCLK_ADCIF + 1)
 #define CLKS_NR_PERIC1			(SCLK_SPDIF + 1)
-#define CLKS_NR_PERIS			(SCLK_TMU + 1)
+#define CLKS_NR_PERIS			(PCLK_MCT + 1)
 #define CLKS_NR_FSYS0			(ACLK_PDMA1 + 1)
 #define CLKS_NR_FSYS1			(MOUT_FSYS1_PHYCLK_SEL1 + 1)
 #define CLKS_NR_MSCL			(PCLK_PMU_MSCL + 1)
-#define CLKS_NR_AUD			(ACLK_ADMA + 1)
+#define CLKS_NR_AUD			(ACLK_SRAMC + 1)
 
 static const struct samsung_fixed_factor_clock topc_fixed_factor_clks[] __initconst = {
 	FFACTOR(0, "ffac_topc_bus0_pll_div2", "mout_topc_bus0_pll", 1, 2, 0),
@@ -862,6 +862,9 @@ static const struct samsung_mux_clock peris_mux_clks[] __initconst = {
 };
 
 static const struct samsung_gate_clock peris_gate_clks[] __initconst = {
+	/* Older DTs use the architected timer without an MCT consumer. */
+	GATE(PCLK_MCT, "pclk_mct", "mout_aclk_peris_66_user",
+	     ENABLE_PCLK_PERIS, 5, CLK_IGNORE_UNUSED, 0),
 	GATE(PCLK_WDT, "pclk_wdt", "mout_aclk_peris_66_user",
 		ENABLE_PCLK_PERIS, 6, 0, 0),
 	GATE(PCLK_TMU, "pclk_tmu_apbif", "mout_aclk_peris_66_user",
@@ -1293,7 +1296,8 @@ static const struct samsung_gate_clock aud_gate_clks[] __initconst = {
 			ENABLE_SCLK_AUD, 27, CLK_SET_RATE_PARENT, 0),
 	GATE(SCLK_I2S, "sclk_i2s", "dout_sclk_i2s",
 			ENABLE_SCLK_AUD, 28, CLK_SET_RATE_PARENT, 0),
-	GATE(0, "sclk_uart", "dout_sclk_uart", ENABLE_SCLK_AUD, 29, 0, 0),
+	GATE(SCLK_UART, "sclk_uart", "dout_sclk_uart",
+	     ENABLE_SCLK_AUD, 29, 0, 0),
 	GATE(0, "sclk_slimbus", "dout_sclk_slimbus",
 			ENABLE_SCLK_AUD, 30, 0, 0),
 
@@ -1302,7 +1306,8 @@ static const struct samsung_gate_clock aud_gate_clks[] __initconst = {
 	GATE(0, "pclk_wdt1", "dout_aclk_aud", ENABLE_PCLK_AUD, 22, 0, 0),
 	GATE(0, "pclk_wdt0", "dout_aclk_aud", ENABLE_PCLK_AUD, 23, 0, 0),
 	GATE(0, "pclk_slimbus", "dout_aclk_aud", ENABLE_PCLK_AUD, 24, 0, 0),
-	GATE(0, "pclk_uart", "dout_aclk_aud", ENABLE_PCLK_AUD, 25, 0, 0),
+	GATE(PCLK_UART, "pclk_uart", "dout_aclk_aud",
+	     ENABLE_PCLK_AUD, 25, 0, 0),
 	GATE(PCLK_PCM, "pclk_pcm", "dout_aclk_aud",
 			ENABLE_PCLK_AUD, 26, CLK_SET_RATE_PARENT, 0),
 	GATE(PCLK_I2S, "pclk_i2s", "dout_aclk_aud",
@@ -1313,6 +1318,7 @@ static const struct samsung_gate_clock aud_gate_clks[] __initconst = {
 	GATE(0, "aclk_smmu_aud", "dout_aclk_aud", ENABLE_ACLK_AUD, 27, 0, 0),
 	GATE(0, "aclk_acel_lh_async_si_top", "dout_aclk_aud",
 			 ENABLE_ACLK_AUD, 28, 0, 0),
+	GATE(ACLK_SRAMC, "aclk_sramc", "dout_aclk_aud", ENABLE_ACLK_AUD, 30, 0, 0),
 	GATE(ACLK_ADMA, "aclk_dmac", "dout_aclk_aud", ENABLE_ACLK_AUD, 31, 0, 0),
 };
 

-- 
2.56.1

