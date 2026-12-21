From: Jiang Tianyou <jiangtianyou189@gmail.com>
Date: Mon, 21 Dec 2026 13:27:21 +0000
Subject: [PATCH v4 2/4] clk: samsung: exynos7: Keep the PERIS bus clock
 enabled
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261221-clk-exynos7-peric-mct-aud-v4-2-9de60e4c7917@gmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797859639; l=1669;
 i=jiangtianyou189@gmail.com; s=default; h=from:subject:message-id;
 bh=SR/38r+VotyszICo9dmIQTYxK6HrWj7lgnAlyVs7ETc=;
 b=eTs2IGAmSX59ZhkCE4/ZahaBPlkBvBErSSQWOnXqu6jlGKHlSvwoQweNwVJttJNyHDh4iQhrt
 VQiE2hSryI9CxYQVL1uW20n/I22C8eYF1cZ4ZUBq+YFh81P3pw8nkip
X-Developer-Key: i=jiangtianyou189@gmail.com; a=ed25519;
 pk=4uLehdKTyYvyZDq7e33C2k5cY7Jo95krjI//yU5NOKo=
X-Endpoint-Received: by B4 Relay for jiangtianyou189@gmail.com/default with auth_id=1914
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The TOPC gate feeding the PERIS user mux can be disabled when the
last peripheral clock is released. If the mux selects this input,
subsequent accesses to the CMU registers can hang. The gate can
also be disabled during unused clock cleanup.

Mark aclk_peris_66 critical and save its enable register across
suspend. This also protects boards using the original PERIS clocks
without any MCT consumer.

Fixes: 2cbb51574557 ("clk: samsung: exynos7: Adds missing clocks gates of CMU_TOPC")
Fixes: 6ce0f5cf11a1 ("clk: samsung: exynos7: Correct CMU_PERIS clocks names")
Signed-off-by: Jiang Tianyou <jiangtianyou189@gmail.com>
---
 drivers/clk/samsung/clk-exynos7.c | 4 +++-
 1 file changed, 3 insertions(+), 1 deletion(-)

diff --git a/drivers/clk/samsung/clk-exynos7.c b/drivers/clk/samsung/clk-exynos7.c
index cea010e..cd86196 100644
--- a/drivers/clk/samsung/clk-exynos7.c
+++ b/drivers/clk/samsung/clk-exynos7.c
@@ -95,6 +95,7 @@ static const unsigned long topc_clk_regs[] __initconst = {
 	DIV_TOPC0,
 	DIV_TOPC1,
 	DIV_TOPC3,
+	ENABLE_ACLK_TOPC1,
 };
 
 static const struct samsung_mux_clock topc_mux_clks[] __initconst = {
@@ -159,8 +160,9 @@ static const struct samsung_gate_clock topc_gate_clks[] __initconst = {
 	GATE(ACLK_MSCL_532, "aclk_mscl_532", "dout_aclk_mscl_532",
 		ENABLE_ACLK_TOPC1, 20, 0, 0),
 
+	/* Keep the PERIS register bus accessible after the last user. */
 	GATE(ACLK_PERIS_66, "aclk_peris_66", "dout_aclk_peris_66",
-		ENABLE_ACLK_TOPC1, 24, 0, 0),
+		ENABLE_ACLK_TOPC1, 24, CLK_IS_CRITICAL, 0),
 
 	GATE(SCLK_AUD_PLL, "sclk_aud_pll", "dout_sclk_aud_pll",
 		ENABLE_SCLK_TOPC1, 20, 0, 0),

-- 
2.56.1

