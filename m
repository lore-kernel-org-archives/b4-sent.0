From: Jiang Tianyou <jiangtianyou189@gmail.com>
Date: Mon, 21 Dec 2026 00:35:07 +0000
Subject: [PATCH v3 2/4] clk: samsung: Handle unprogrammed PLL35xx
 predividers
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261221-clk-exynos7-fsys0-hsic-v3-2-6e9545fa24b4@gmail.com>
References: <20261221-clk-exynos7-fsys0-hsic-v3-0-6e9545fa24b4@gmail.com>
In-Reply-To: <20261221-clk-exynos7-fsys0-hsic-v3-0-6e9545fa24b4@gmail.com>
To: krzk@kernel.org, bmasney+clk@redhat.com, jbrunet+clk@baylibre.com, 
 cw00.choi@samsung.com, robh@kernel.org, s.nawrocki@samsung.com, 
 sboyd@kernel.org, conor+dt@kernel.org, peter.griffin@linaro.org
Cc: linux-samsung-soc@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 devicetree@vger.kernel.org, linux-kernel@vger.kernel.org, 
 alim.akhtar@samsung.com, linux-clk@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797813305; l=2034;
 i=jiangtianyou189@gmail.com; s=default; h=from:subject:message-id;
 bh=Z6V92k3Tf5gesKtnpokf54rCAHwe1ujxRkLSWzwiulQ=;
 b=uhb7+6EzKNetqMQKmDFnj8fGc/5zSwCOPOBlw2cZwDHNGWhAEt1lGNTUDLNM3Oi+mivAsiMf8
 2mbz5IxeDXrBmIGXYAypINvJDfJS8emDGKzHLqF6LJRw+4z60rJsB4R
X-Developer-Key: i=jiangtianyou189@gmail.com; a=ed25519;
 pk=4uLehdKTyYvyZDq7e33C2k5cY7Jo95krjI//yU5NOKo=
X-Endpoint-Received: by B4 Relay for jiangtianyou189@gmail.com/default with auth_id=1914
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Firmware may leave an unused PLL, such as the Exynos7420 HSIC PLL,
with a zero predivider. The initial rate calculation would divide
by zero. Enabling this PLL before programming a rate cannot yield
a valid clock either.

Report zero until the predivider has been programmed and reject
enable requests in this state. Keep the field check in the 35xx
operations since other PLL layouts share the enable helper.

Fixes: 1c4c5fe0b787 ("clk: samsung: add pll clock registration helper functions")
Fixes: 96a8d7536f2b ("clk: samsung: Add enable/disable support for PLL35XX clocks")
Signed-off-by: Jiang Tianyou <jiangtianyou189@gmail.com>
---
 drivers/clk/samsung/clk-pll.c | 17 ++++++++++++++++-
 1 file changed, 16 insertions(+), 1 deletion(-)

diff --git a/drivers/clk/samsung/clk-pll.c b/drivers/clk/samsung/clk-pll.c
index 286eec1..68e01df 100644
--- a/drivers/clk/samsung/clk-pll.c
+++ b/drivers/clk/samsung/clk-pll.c
@@ -228,6 +228,10 @@ static unsigned long samsung_pll35xx_recalc_rate(struct clk_hw *hw,
 	pdiv = (pll_con >> PLL35XX_PDIV_SHIFT) & PLL35XX_PDIV_MASK;
 	sdiv = (pll_con >> PLL35XX_SDIV_SHIFT) & PLL35XX_SDIV_MASK;
 
+	/* A powered-down PLL may not have been programmed yet. */
+	if (!pdiv)
+		return 0;
+
 	fvco *= mdiv;
 	do_div(fvco, (pdiv << sdiv));
 
@@ -304,11 +308,22 @@ static int samsung_pll35xx_set_rate(struct clk_hw *hw, unsigned long drate,
 	return 0;
 }
 
+static int samsung_pll35xx_enable(struct clk_hw *hw)
+{
+	struct samsung_clk_pll *pll = to_clk_pll(hw);
+	u32 val = readl_relaxed(pll->con_reg);
+
+	if (!((val >> PLL35XX_PDIV_SHIFT) & PLL35XX_PDIV_MASK))
+		return -EINVAL;
+
+	return samsung_pll3xxx_enable(hw);
+}
+
 static const struct clk_ops samsung_pll35xx_clk_ops = {
 	.recalc_rate = samsung_pll35xx_recalc_rate,
 	.determine_rate = samsung_pll_determine_rate,
 	.set_rate = samsung_pll35xx_set_rate,
-	.enable = samsung_pll3xxx_enable,
+	.enable = samsung_pll35xx_enable,
 	.disable = samsung_pll3xxx_disable,
 };
 

-- 
2.56.1

