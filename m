From: Jiang Tianyou <jiangtianyou189@gmail.com>
Date: Sat, 26 Dec 2026 11:49:41 +0000
Subject: [PATCH v5 2/4] clk: samsung: exynos7: Keep the PERIS bus clock
 enabled
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261226-clk-exynos7-peric-mct-aud-v5-2-7487c87b6e8a@gmail.com>
References: <20261226-clk-exynos7-peric-mct-aud-v5-0-7487c87b6e8a@gmail.com>
In-Reply-To: <20261226-clk-exynos7-peric-mct-aud-v5-0-7487c87b6e8a@gmail.com>
To: krzk@kernel.org, conor+dt@kernel.org, s.nawrocki@samsung.com, 
 peter.griffin@linaro.org, cw00.choi@samsung.com, bmasney+clk@redhat.com, 
 robh@kernel.org, sboyd@kernel.org, jbrunet+clk@baylibre.com
Cc: linux-arm-kernel@lists.infradead.org, linux-kernel@vger.kernel.org, 
 alim.akhtar@samsung.com, linux-clk@vger.kernel.org, 
 devicetree@vger.kernel.org, linux-samsung-soc@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798285779; l=2130;
 i=jiangtianyou189@gmail.com; s=default; h=from:subject:message-id;
 bh=4ie+ykLSGmAQJDa0sYn69wB4EcCNmNeB3kfHHHfE1zU=;
 b=7BtVfCYcwS8gjRL2OTg9R99NJm4wpyD9gGYhEiuGJOGfOAAxioYt5i+/owwFf02F/ASs136MS
 QO0U1H4Y3KJBYDJFoA3elog7VC6Y1RMQq6dZP8E21r0yhmz5Yf1dEOn
X-Developer-Key: i=jiangtianyou189@gmail.com; a=ed25519;
 pk=4uLehdKTyYvyZDq7e33C2k5cY7Jo95krjI//yU5NOKo=
X-Endpoint-Received: by B4 Relay for jiangtianyou189@gmail.com/default with auth_id=1914
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The TOPC gate feeding the PERIS user mux can be disabled when the
last peripheral clock is released. If the mux selects this input,
subsequent accesses to the CMU registers can hang. The gate can
also be disabled during unused clock cleanup.

Mark aclk_peris_66 critical and save all three modeled CMU_TOPC gate
enable registers (ENABLE_ACLK_TOPC0, ENABLE_ACLK_TOPC1 and
ENABLE_SCLK_TOPC1) across suspend, matching the vendor clk-exynos7420.c
save list. This also covers the already-critical aclk_ccore_133 gate
and the nine SCLK_*_PLL gates upstream of TOP0/TOP1. Leave
aclk_mscl_532 unflagged: CMU_MSCL belongs to a separate multimedia
domain not instantiated in exynos7.dtsi and left non-critical in the
vendor driver.

This also protects boards using the original PERIS clocks without any
MCT consumer.

Fixes: 2cbb51574557 ("clk: samsung: exynos7: Adds missing clocks gates of CMU_TOPC")
Fixes: 6ce0f5cf11a1 ("clk: samsung: exynos7: Correct CMU_PERIS clocks names")
Signed-off-by: Jiang Tianyou <jiangtianyou189@gmail.com>
---
 drivers/clk/samsung/clk-exynos7.c | 6 +++++-
 1 file changed, 5 insertions(+), 1 deletion(-)

diff --git a/drivers/clk/samsung/clk-exynos7.c b/drivers/clk/samsung/clk-exynos7.c
index 15f4e28..f9622a9 100644
--- a/drivers/clk/samsung/clk-exynos7.c
+++ b/drivers/clk/samsung/clk-exynos7.c
@@ -95,6 +95,9 @@ static const unsigned long topc_clk_regs[] __initconst = {
 	DIV_TOPC0,
 	DIV_TOPC1,
 	DIV_TOPC3,
+	ENABLE_ACLK_TOPC0,
+	ENABLE_ACLK_TOPC1,
+	ENABLE_SCLK_TOPC1,
 };
 
 static const struct samsung_mux_clock topc_mux_clks[] __initconst = {
@@ -159,8 +162,9 @@ static const struct samsung_gate_clock topc_gate_clks[] __initconst = {
 	GATE(ACLK_MSCL_532, "aclk_mscl_532", "dout_aclk_mscl_532",
 		ENABLE_ACLK_TOPC1, 20, 0, 0),
 
+	/* Keep the PERIS register bus accessible after the last user. */
 	GATE(ACLK_PERIS_66, "aclk_peris_66", "dout_aclk_peris_66",
-		ENABLE_ACLK_TOPC1, 24, 0, 0),
+		ENABLE_ACLK_TOPC1, 24, CLK_IS_CRITICAL, 0),
 
 	GATE(SCLK_AUD_PLL, "sclk_aud_pll", "dout_sclk_aud_pll",
 		ENABLE_SCLK_TOPC1, 20, 0, 0),

-- 
2.98.0

