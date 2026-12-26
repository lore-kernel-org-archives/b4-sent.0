From: Jiang Tianyou <jiangtianyou189@gmail.com>
Date: Sat, 26 Dec 2026 11:47:21 +0000
Subject: [PATCH 2/2] clk: samsung: exynos7: Save AUD_PLL_CON1 across
 suspend
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261226-clk-samsung-pll1460x-v1-2-b337082de12b@gmail.com>
References: <20261226-clk-samsung-pll1460x-v1-0-b337082de12b@gmail.com>
In-Reply-To: <20261226-clk-samsung-pll1460x-v1-0-b337082de12b@gmail.com>
To: peter.griffin@linaro.org, bmasney+clk@redhat.com, sboyd@kernel.org, 
 krzk@kernel.org, s.nawrocki@samsung.com, jbrunet+clk@baylibre.com, 
 cw00.choi@samsung.com
Cc: linux-clk@vger.kernel.org, alim.akhtar@samsung.com, 
 linux-arm-kernel@lists.infradead.org, linux-kernel@vger.kernel.org, 
 linux-samsung-soc@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798285640; l=1413;
 i=jiangtianyou189@gmail.com; s=default; h=from:subject:message-id;
 bh=WBGRy37NA6XOzErUhW07NWeX2AdI3zJFbTS53LPAEgc=;
 b=LQK08vOKxIdBFWn701bCY67ds5RxLvnFy+I6UP55P1AptqOYuKbfoWIJzsmEZ0R0AkaVH3HJ0
 W1Yfwx/pJY9BC7YzBJm8uWJUF34VEp+nARWbQfsj1SV2c7oC43XZjqK
X-Developer-Key: i=jiangtianyou189@gmail.com; a=ed25519;
 pk=4uLehdKTyYvyZDq7e33C2k5cY7Jo95krjI//yU5NOKo=
X-Endpoint-Received: by B4 Relay for jiangtianyou189@gmail.com/default with auth_id=1914
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Exynos7 AUD_PLL uses the pll_1460x fractional PLL type, storing its
16-bit fractional K divider in AUD_PLL_CON1 (0x0144). topc_clk_regs[]
saves AUD_PLL_LOCK and AUD_PLL_CON0 across suspend, but omits
AUD_PLL_CON1.

Add AUD_PLL_CON1 immediately before AUD_PLL_CON0 in topc_clk_regs[],
so samsung_clk_restore() writes the fractional KDIV value before
AUD_PLL_CON0 re-enables the PLL. Register coverage matches
clk-exynos5433.c and Samsung's universal7420 vendor driver
(drivers/clk/samsung/clk-exynos7420.c:579-580).

Compile-tested only; suspend/resume of AUD_PLL_CON1 has not been tested
on hardware.

Signed-off-by: Jiang Tianyou <jiangtianyou189@gmail.com>
---
 drivers/clk/samsung/clk-exynos7.c | 2 ++
 1 file changed, 2 insertions(+)

diff --git a/drivers/clk/samsung/clk-exynos7.c b/drivers/clk/samsung/clk-exynos7.c
index fe0fa5b..2ef04a9 100644
--- a/drivers/clk/samsung/clk-exynos7.c
+++ b/drivers/clk/samsung/clk-exynos7.c
@@ -20,6 +20,7 @@
 #define BUS1_DPLL_CON0		0x0120
 #define MFC_PLL_CON0		0x0130
 #define AUD_PLL_CON0		0x0140
+#define AUD_PLL_CON1		0x0144
 #define MUX_SEL_TOPC0		0x0200
 #define MUX_SEL_TOPC1		0x0204
 #define MUX_SEL_TOPC2		0x0208
@@ -74,6 +75,7 @@ static const unsigned long topc_clk_regs[] __initconst = {
 	BUS0_PLL_CON0,
 	BUS1_DPLL_CON0,
 	MFC_PLL_CON0,
+	AUD_PLL_CON1,
 	AUD_PLL_CON0,
 	MUX_SEL_TOPC0,
 	MUX_SEL_TOPC1,

-- 
2.98.0

