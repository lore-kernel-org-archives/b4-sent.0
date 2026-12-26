From: Jiang Tianyou <jiangtianyou189@gmail.com>
Date: Sat, 26 Dec 2026 11:47:20 +0000
Subject: [PATCH 1/2] clk: samsung: pll: Sign-extend KDIV for pll_1460x and
 mask updates
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261226-clk-samsung-pll1460x-v1-1-b337082de12b@gmail.com>
References: <20261226-clk-samsung-pll1460x-v1-0-b337082de12b@gmail.com>
In-Reply-To: <20261226-clk-samsung-pll1460x-v1-0-b337082de12b@gmail.com>
To: peter.griffin@linaro.org, bmasney+clk@redhat.com, sboyd@kernel.org, 
 krzk@kernel.org, s.nawrocki@samsung.com, jbrunet+clk@baylibre.com, 
 cw00.choi@samsung.com
Cc: linux-clk@vger.kernel.org, alim.akhtar@samsung.com, 
 linux-arm-kernel@lists.infradead.org, linux-kernel@vger.kernel.org, 
 linux-samsung-soc@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798285640; l=6395;
 i=jiangtianyou189@gmail.com; s=default; h=from:subject:message-id;
 bh=oLi5orF01zr1hKHnVt64PU1HYASxunx5LpRy47CXKYo=;
 b=lw7E6IwZK4iIoEzxWXsrDswP9YXBbO5pPA+CxKojGq+hXqGTc2sUfHkGmpEclgoXHbOGP2Frb
 FEplTdps8JDCkOZgnxRkZmIEmV02AG/BHPEE7ElaSRqccNKKjxYDKwO
X-Developer-Key: i=jiangtianyou189@gmail.com; a=ed25519;
 pk=4uLehdKTyYvyZDq7e33C2k5cY7Jo95krjI//yU5NOKo=
X-Endpoint-Received: by B4 Relay for jiangtianyou189@gmail.com/default with auth_id=1914
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

For pll_1460x, the 16-bit fractional K divider in CON1 is a signed
two's-complement value, matching Samsung's universal7420 vendor driver
(drivers/clk/samsung/clk-pll.c:799-837) and mainline pll_36xx,
pll_0831x, pll_2650x and pll_2650xx. Mainline
samsung_pll46xx_recalc_rate() treats KDIV as unsigned.

On a Galaxy S6 (SM-G9209, Exynos7420), the bootloader leaves
AUD_PLL_CON0 at 0xa0210122 and AUD_PLL_CON1 at 0xffffc49c (M=33, P=1,
S=2, K=-15204). Unsigned interpretation reports fout_aud_pll as
202,608,032 Hz instead of 196,608,032 Hz, shifting dout_aud_cdclk
(101,304,016 -> 98,304,016 Hz) and sclk_i2s1 (12,663,002 ->
12,288,002 Hz).

Sign-extend KDIV as s16 for pll_1460x only. Keep pll_4600, pll_4650 and
pll_4650c unsigned because Exynos4 EPLL uses unsigned KDIV values above
32767 (for example, k=47710 in clk-exynos4.c). Also guard against
pdiv == 0 (divide-by-zero in do_div()) and compute m as s64 returning 0
when m <= 0 (preventing u32 wraparound when mdiv == 0 and kdiv < 0).

Also fix two related bugs in samsung_pll46xx_mpk_change() and
samsung_pll46xx_set_rate():
- Pass struct samsung_clk_pll * to samsung_pll46xx_mpk_change() so
  pll_1460x uses PLL1460X_MDIV_MASK (10 bits) instead of
  PLL46XX_MDIV_MASK (9 bits), pll_4650c uses PLL4650C_KDIV_MASK, and
  old_kdiv is compared against (rate->kdiv & kdiv_mask).
- Use kdiv_mask (PLL4650C_KDIV_MASK for pll_4650c, PLL46XX_KDIV_MASK
  otherwise) when clearing and writing CON1 so negative values stored
  in unsigned int do not clobber MFR/MRR or bits [23:22]/[31:29],
  matching samsung_pll0831x_set_rate() and samsung_pll2650x_set_rate().

The recalc_rate() change was verified live on a Samsung Galaxy S6
(SM-G9209, Exynos7420). The pdiv/m guards, mpk_change() and set_rate()
paths, and this v7.4-rc7 patch were compile-tested only.

Signed-off-by: Jiang Tianyou <jiangtianyou189@gmail.com>
---
 drivers/clk/samsung/clk-pll.c | 54 +++++++++++++++++++++++++++++++------------
 1 file changed, 39 insertions(+), 15 deletions(-)

diff --git a/drivers/clk/samsung/clk-pll.c b/drivers/clk/samsung/clk-pll.c
index 3d837bd..e18ecb8 100644
--- a/drivers/clk/samsung/clk-pll.c
+++ b/drivers/clk/samsung/clk-pll.c
@@ -777,7 +777,9 @@ static unsigned long samsung_pll46xx_recalc_rate(struct clk_hw *hw,
 				unsigned long parent_rate)
 {
 	struct samsung_clk_pll *pll = to_clk_pll(hw);
-	u32 mdiv, pdiv, sdiv, kdiv, pll_con0, pll_con1, shift;
+	u32 mdiv, pdiv, sdiv, pll_con0, pll_con1, shift;
+	s32 kdiv;
+	s64 m;
 	u64 fvco = parent_rate;
 
 	pll_con0 = readl_relaxed(pll->con_reg);
@@ -786,29 +788,45 @@ static unsigned long samsung_pll46xx_recalc_rate(struct clk_hw *hw,
 				PLL1460X_MDIV_MASK : PLL46XX_MDIV_MASK);
 	pdiv = (pll_con0 >> PLL46XX_PDIV_SHIFT) & PLL46XX_PDIV_MASK;
 	sdiv = (pll_con0 >> PLL46XX_SDIV_SHIFT) & PLL46XX_SDIV_MASK;
-	kdiv = pll->type == pll_4650c ? pll_con1 & PLL4650C_KDIV_MASK :
-					pll_con1 & PLL46XX_KDIV_MASK;
+	if (pll->type == pll_4650c)
+		kdiv = pll_con1 & PLL4650C_KDIV_MASK;
+	else if (pll->type == pll_1460x)
+		kdiv = (s16)(pll_con1 & PLL46XX_KDIV_MASK);
+	else
+		kdiv = pll_con1 & PLL46XX_KDIV_MASK;
 
 	shift = ((pll->type == pll_4600) || (pll->type == pll_1460x)) ? 16 : 10;
 
-	fvco *= (mdiv << shift) + kdiv;
+	if (!pdiv)
+		return 0;
+
+	m = ((s64)mdiv << shift) + kdiv;
+	if (m <= 0)
+		return 0;
+
+	fvco *= m;
 	do_div(fvco, (pdiv << sdiv));
 	fvco >>= shift;
 
 	return (unsigned long)fvco;
 }
 
-static bool samsung_pll46xx_mpk_change(u32 pll_con0, u32 pll_con1,
-				const struct samsung_pll_rate_table *rate)
+static bool samsung_pll46xx_mpk_change(struct samsung_clk_pll *pll,
+				       u32 pll_con0, u32 pll_con1,
+				       const struct samsung_pll_rate_table *rate)
 {
-	u32 old_mdiv, old_pdiv, old_kdiv;
+	u32 old_mdiv, old_pdiv, old_kdiv, mdiv_mask, kdiv_mask;
 
-	old_mdiv = (pll_con0 >> PLL46XX_MDIV_SHIFT) & PLL46XX_MDIV_MASK;
+	mdiv_mask = (pll->type == pll_1460x) ? PLL1460X_MDIV_MASK :
+					       PLL46XX_MDIV_MASK;
+	kdiv_mask = (pll->type == pll_4650c) ? PLL4650C_KDIV_MASK :
+					       PLL46XX_KDIV_MASK;
+	old_mdiv = (pll_con0 >> PLL46XX_MDIV_SHIFT) & mdiv_mask;
 	old_pdiv = (pll_con0 >> PLL46XX_PDIV_SHIFT) & PLL46XX_PDIV_MASK;
-	old_kdiv = (pll_con1 >> PLL46XX_KDIV_SHIFT) & PLL46XX_KDIV_MASK;
+	old_kdiv = (pll_con1 >> PLL46XX_KDIV_SHIFT) & kdiv_mask;
 
-	return (old_mdiv != rate->mdiv || old_pdiv != rate->pdiv
-		|| old_kdiv != rate->kdiv);
+	return (old_mdiv != rate->mdiv || old_pdiv != rate->pdiv ||
+		old_kdiv != (rate->kdiv & kdiv_mask));
 }
 
 static int samsung_pll46xx_set_rate(struct clk_hw *hw, unsigned long drate,
@@ -816,7 +834,7 @@ static int samsung_pll46xx_set_rate(struct clk_hw *hw, unsigned long drate,
 {
 	struct samsung_clk_pll *pll = to_clk_pll(hw);
 	const struct samsung_pll_rate_table *rate;
-	u32 con0, con1, lock;
+	u32 con0, con1, lock, kdiv_mask;
 
 	/* Get required rate settings from table */
 	rate = samsung_get_pll_settings(pll, drate);
@@ -829,7 +847,7 @@ static int samsung_pll46xx_set_rate(struct clk_hw *hw, unsigned long drate,
 	con0 = readl_relaxed(pll->con_reg);
 	con1 = readl_relaxed(pll->con_reg + 0x4);
 
-	if (!(samsung_pll46xx_mpk_change(con0, con1, rate))) {
+	if (!(samsung_pll46xx_mpk_change(pll, con0, con1, rate))) {
 		/* If only s change, change just s value only*/
 		con0 &= ~(PLL46XX_SDIV_MASK << PLL46XX_SDIV_SHIFT);
 		con0 |= rate->sdiv << PLL46XX_SDIV_SHIFT;
@@ -862,11 +880,17 @@ static int samsung_pll46xx_set_rate(struct clk_hw *hw, unsigned long drate,
 			(rate->sdiv << PLL46XX_SDIV_SHIFT);
 
 	/* Set PLL K, MFR and MRR values. */
+	kdiv_mask = (pll->type == pll_4650c) ? PLL4650C_KDIV_MASK :
+					       PLL46XX_KDIV_MASK;
 	con1 = readl_relaxed(pll->con_reg + 0x4);
-	con1 &= ~((PLL46XX_KDIV_MASK << PLL46XX_KDIV_SHIFT) |
+	con1 &= ~((kdiv_mask << PLL46XX_KDIV_SHIFT) |
 			(PLL46XX_MFR_MASK << PLL46XX_MFR_SHIFT) |
 			(PLL46XX_MRR_MASK << PLL46XX_MRR_SHIFT));
-	con1 |= (rate->kdiv << PLL46XX_KDIV_SHIFT) |
+	/*
+	 * pll_1460x kdiv is 16-bit two's complement stored in unsigned int;
+	 * mask it so negative values do not clobber MFR/MRR or [23:22]/[31:29].
+	 */
+	con1 |= ((rate->kdiv & kdiv_mask) << PLL46XX_KDIV_SHIFT) |
 			(rate->mfr << PLL46XX_MFR_SHIFT) |
 			(rate->mrr << PLL46XX_MRR_SHIFT);
 

-- 
2.98.0

