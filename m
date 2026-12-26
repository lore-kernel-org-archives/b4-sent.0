From: Jiang Tianyou <jiangtianyou189@gmail.com>
Date: Sat, 26 Dec 2026 11:49:40 +0000
Subject: [PATCH v5 1/4] clk: samsung: exynos7: Keep the PERIC bus clocks
 enabled
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261226-clk-exynos7-peric-mct-aud-v5-1-7487c87b6e8a@gmail.com>
References: <20261226-clk-exynos7-peric-mct-aud-v5-0-7487c87b6e8a@gmail.com>
In-Reply-To: <20261226-clk-exynos7-peric-mct-aud-v5-0-7487c87b6e8a@gmail.com>
To: krzk@kernel.org, conor+dt@kernel.org, s.nawrocki@samsung.com, 
 peter.griffin@linaro.org, cw00.choi@samsung.com, bmasney+clk@redhat.com, 
 robh@kernel.org, sboyd@kernel.org, jbrunet+clk@baylibre.com
Cc: linux-arm-kernel@lists.infradead.org, linux-kernel@vger.kernel.org, 
 alim.akhtar@samsung.com, linux-clk@vger.kernel.org, 
 devicetree@vger.kernel.org, linux-samsung-soc@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798285779; l=2227;
 i=jiangtianyou189@gmail.com; s=default; h=from:subject:message-id;
 bh=cqmvk+3V9MQp+p49r8DwUy1cwFY+YBEO9aEesrE8W1k=;
 b=Zhzz+J4kL1Mdyh4VZI4ULSh3o+S4+p+G8S9C1T77KOxsJXhlpdMaTeDIX4xY7ri/hZl7VSQ83
 DmMDwiBy3SHDkARb1Q5h7DpUvp39dfC8jr4RwRQIKpeeXJQ3RYQfSjU
X-Developer-Key: i=jiangtianyou189@gmail.com; a=ed25519;
 pk=4uLehdKTyYvyZDq7e33C2k5cY7Jo95krjI//yU5NOKo=
X-Endpoint-Received: by B4 Relay for jiangtianyou189@gmail.com/default with auth_id=1914
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When a PERIC user mux selects its bus clock, releasing the last
peripheral clock (for example, when suspending a UART or I2C controller)
can propagate a disable to aclk_peric0_66 or aclk_peric1_66. The next
register access to that CMU can then hang. Skipping unused clock cleanup
alone does not prevent this last-user transition.

These CMUs are registered through CLK_OF_DECLARE via
samsung_clk_init(NULL, ...) and have no runtime PM device. Keep both
TOP0 gates critical, matching aclk_ccore_133 and clk-exynos5433, while
retaining rate propagation as for the other bus clocks. Include their
enable register in the TOP0 sleep state so a restore also covers the
two gates.

Fixes: 3f54fb1e09da ("clk: samsung: exynos7: Correct CMU_PERIC0 clocks names")
Fixes: 33b8b739ef5e ("clk: samsung: exynos7: Correct CMU_PERIC1 clocks names")
Signed-off-by: Jiang Tianyou <jiangtianyou189@gmail.com>
---
 drivers/clk/samsung/clk-exynos7.c | 8 ++++++--
 1 file changed, 6 insertions(+), 2 deletions(-)

diff --git a/drivers/clk/samsung/clk-exynos7.c b/drivers/clk/samsung/clk-exynos7.c
index 99e3095..15f4e28 100644
--- a/drivers/clk/samsung/clk-exynos7.c
+++ b/drivers/clk/samsung/clk-exynos7.c
@@ -277,6 +277,7 @@ static const unsigned long top0_clk_regs[] __initconst = {
 	DIV_TOP0_PERIC1,
 	DIV_TOP0_PERIC2,
 	DIV_TOP0_PERIC3,
+	ENABLE_ACLK_TOP03,
 	ENABLE_SCLK_TOP0_PERIC0,
 	ENABLE_SCLK_TOP0_PERIC1,
 	ENABLE_SCLK_TOP0_PERIC2,
@@ -347,10 +348,13 @@ static const struct samsung_div_clock top0_div_clks[] __initconst = {
 };
 
 static const struct samsung_gate_clock top0_gate_clks[] __initconst = {
+	/* CLK_OF_DECLARE CMUs have no runtime PM; keep their bus clocks on. */
 	GATE(CLK_ACLK_PERIC0_66, "aclk_peric0_66", "dout_aclk_peric0_66",
-		ENABLE_ACLK_TOP03, 20, CLK_SET_RATE_PARENT, 0),
+		ENABLE_ACLK_TOP03, 20, CLK_SET_RATE_PARENT |
+		CLK_IS_CRITICAL, 0),
 	GATE(CLK_ACLK_PERIC1_66, "aclk_peric1_66", "dout_aclk_peric1_66",
-		ENABLE_ACLK_TOP03, 12, CLK_SET_RATE_PARENT, 0),
+		ENABLE_ACLK_TOP03, 12, CLK_SET_RATE_PARENT |
+		CLK_IS_CRITICAL, 0),
 
 	GATE(CLK_SCLK_SPDIF, "sclk_spdif", "dout_sclk_spdif",
 		ENABLE_SCLK_TOP0_PERIC0, 4, CLK_SET_RATE_PARENT, 0),

-- 
2.98.0

