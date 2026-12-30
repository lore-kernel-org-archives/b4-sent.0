From: Jian Hu <jian.hu@amlogic.com>
Date: Wed, 30 Dec 2026 20:15:55 +0800
Subject: [PATCH RFT v5 16/16] clk: meson: pll: Remove the dedicated n
 parameter
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261230-meson_refactor_n-v5-16-d2400c9284d9@amlogic.com>
References: <20261230-meson_refactor_n-v5-0-d2400c9284d9@amlogic.com>
In-Reply-To: <20261230-meson_refactor_n-v5-0-d2400c9284d9@amlogic.com>
To: Stephen Boyd <sboyd@kernel.org>, Brian Masney <bmasney+clk@redhat.com>, 
 Jerome Brunet <jbrunet+clk@baylibre.com>, 
 Neil Armstrong <neil.armstrong@linaro.org>, 
 Jerome Brunet <jbrunet@baylibre.com>, Kevin Hilman <khilman@baylibre.com>, 
 Martin Blumenstingl <martin.blumenstingl@googlemail.com>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Michael Turquette <mturquette@baylibre.com>, 
 James Hogan <jhogan@kernel.org>, Michael Turquette <mturquette@linaro.org>, 
 Haojian Zhuang <haojian.zhuang@gmail.com>, Andrew Lunn <andrew@lunn.ch>, 
 Arnd Bergmann <arnd@arndb.de>, Rob Herring <rob.herring@calxeda.com>
Cc: Carlo Caione <ccaione@baylibre.com>, linux-clk@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-amlogic@lists.infradead.org, 
 linux-arm-kernel@lists.infradead.org, devicetree@vger.kernel.org, 
 Jian Hu <jian.hu@amlogic.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798632963; l=17133;
 i=jian.hu@amlogic.com; s=20260415; h=from:subject:message-id;
 bh=TBOAHO9mlNOEHOjhwghZtK2To4iUCOVpYiB/xwRZm6s=;
 b=6f3PuYHlHqiEAmif7j9MFuU7JvK8q8UQvmZy62yuLVG2u5WFc+p0A5BGJEKwZtkSdRoYHj22l
 n8ZnXLvO4d3A9Z1DWHD9qEqM3dZxPbdo3jpfwryr70Hw7/VjyT2VLt+
X-Developer-Key: i=jian.hu@amlogic.com; a=ed25519;
 pk=zHUE+rNtH9z+Sb8au1/elWknjFQmy5QDVkBoxleuOIA=
X-Endpoint-Received: by B4 Relay for jian.hu@amlogic.com/20260415 with auth_id=735
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The Meson PLL framework models the PLL pre-divider (N) using a dedicated
field in struct meson_clk_pll_data. Since the common clock framework
already provides a generic divider implementation, there is no need to
keep PLL-specific support for it.

Remove the dedicated n parameter from the framework and simplify the PLL
rate calculation accordingly.

The PLL tables are arrays of struct pll_params_table entries, which only
carry a multiplier now that the pre-divider is gone. Replace them with
0-terminated arrays of unsigned int.

Signed-off-by: Jian Hu <jian.hu@amlogic.com>
---
 drivers/clk/meson/axg.c     |  10 +--
 drivers/clk/meson/clk-pll.c | 203 +++++---------------------------------------
 drivers/clk/meson/clk-pll.h |  14 +--
 drivers/clk/meson/g12a.c    |   7 +-
 drivers/clk/meson/meson8b.c |  58 +++----------
 5 files changed, 38 insertions(+), 254 deletions(-)

diff --git a/drivers/clk/meson/axg.c b/drivers/clk/meson/axg.c
index ecd3dbf09c6c..62ca15ac2898 100644
--- a/drivers/clk/meson/axg.c
+++ b/drivers/clk/meson/axg.c
@@ -827,13 +827,7 @@ static struct clk_regmap axg_pcie_prediv = {
 	},
 };
 
-static const struct pll_params_table axg_pcie_pll_params_table[] = {
-	{
-		.m = 200,
-		.n = 1,
-	},
-	{ /* sentinel */ },
-};
+static const unsigned int axg_pcie_pll_mult_table[] = { 200, 0 };
 
 static const struct reg_sequence axg_pcie_pll_init_regs[] = {
 	{ .reg = HHI_PCIE_PLL_CNTL1,	.def = 0x0084a2aa },
@@ -872,7 +866,7 @@ static struct clk_regmap axg_pcie_pll_dco = {
 			.shift   = 29,
 			.width   = 1,
 		},
-		.table = axg_pcie_pll_params_table,
+		.table = axg_pcie_pll_mult_table,
 		.init_regs = axg_pcie_pll_init_regs,
 		.init_count = ARRAY_SIZE(axg_pcie_pll_init_regs),
 	},
diff --git a/drivers/clk/meson/clk-pll.c b/drivers/clk/meson/clk-pll.c
index 26dc7bb8c35c..6288d962b368 100644
--- a/drivers/clk/meson/clk-pll.c
+++ b/drivers/clk/meson/clk-pll.c
@@ -14,7 +14,7 @@
  *        +--------------------------------+
  *        |                                |
  *        |             +--+               |
- *  in >>-----[ /N ]--->|  |      +-----+  |
+ *  in >>-------------->|  |      +-----+  |
  *        |             |  |------| DCO |---->> out
  *        |  +--------->|  |      +--v--+  |
  *        |  |          +--+         |     |
@@ -23,7 +23,7 @@
  *        |                                |
  *        +--------------------------------+
  *
- * out = in * (m + frac / frac_max) / n
+ * out = in * (m + frac / frac_max)
  */
 
 #include <linux/clk-provider.h>
@@ -53,8 +53,7 @@ static int __pll_round_closest_mult(struct meson_clk_pll_data *pll)
 }
 
 static unsigned long __pll_params_to_rate(unsigned long parent_rate,
-					  unsigned int m, unsigned int n,
-					  unsigned int frac,
+					  unsigned int m, unsigned int frac,
 					  struct meson_clk_pll_data *pll)
 {
 	u64 rate = (u64)parent_rate * m;
@@ -67,7 +66,7 @@ static unsigned long __pll_params_to_rate(unsigned long parent_rate,
 		rate += DIV_ROUND_UP_ULL(frac_rate, frac_max);
 	}
 
-	return DIV_ROUND_UP_ULL(rate, n);
+	return rate;
 }
 
 static unsigned long meson_clk_pll_recalc_rate(struct clk_hw *hw,
@@ -75,19 +74,7 @@ static unsigned long meson_clk_pll_recalc_rate(struct clk_hw *hw,
 {
 	struct clk_regmap *clk = to_clk_regmap(hw);
 	struct meson_clk_pll_data *pll = meson_clk_pll_data(clk);
-	unsigned int m, n, frac;
-
-	n = MESON_PARM_APPLICABLE(&pll->n) ?
-		meson_parm_read(clk->map, &pll->n) :
-		1;
-
-	/*
-	 * On some HW, N is set to zero on init. This value is invalid as
-	 * it would result in a division by zero. The rate can't be
-	 * calculated in this case
-	 */
-	if (n == 0)
-		return 0;
+	unsigned int m, frac;
 
 	m = meson_parm_read(clk->map, &pll->m);
 
@@ -95,21 +82,20 @@ static unsigned long meson_clk_pll_recalc_rate(struct clk_hw *hw,
 		meson_parm_read(clk->map, &pll->frac) :
 		0;
 
-	return __pll_params_to_rate(parent_rate, m, n, frac, pll);
+	return __pll_params_to_rate(parent_rate, m, frac, pll);
 }
 
 static unsigned int __pll_params_with_frac(unsigned long rate,
 					   unsigned long parent_rate,
 					   unsigned int m,
-					   unsigned int n,
 					   struct meson_clk_pll_data *pll)
 {
 	unsigned int frac_max = pll->frac_max ? pll->frac_max :
 						(1 << pll->frac.width);
-	u64 val = (u64)rate * n;
+	u64 val = (u64)rate;
 
 	/* Bail out if we are already over the requested rate */
-	if (rate < parent_rate * m / n)
+	if (rate < parent_rate * m)
 		return 0;
 
 	if (pll->flags & CLK_MESON_PLL_ROUND_CLOSEST)
@@ -147,8 +133,8 @@ static unsigned int meson_clk_pll_min_mult(struct meson_clk_pll_data *pll)
 	if (pll->range)
 		return pll->range->min;
 
-	for (i = 0; pll->table && pll->table[i].m; i++)
-		min_mult = min(min_mult, pll->table[i].m);
+	for (i = 0; pll->table && pll->table[i]; i++)
+		min_mult = min(min_mult, pll->table[i]);
 
 	return min_mult == UINT_MAX ? 0 : min_mult;
 }
@@ -160,8 +146,8 @@ static unsigned int meson_clk_pll_max_mult(struct meson_clk_pll_data *pll)
 	if (pll->range)
 		return pll->range->max;
 
-	for (i = 0; pll->table && pll->table[i].m; i++)
-		max_mult = max(max_mult, pll->table[i].m);
+	for (i = 0; pll->table && pll->table[i]; i++)
+		max_mult = max(max_mult, pll->table[i]);
 
 	return max_mult;
 }
@@ -242,12 +228,11 @@ static int meson_clk_get_pll_table(unsigned long rate,
 	unsigned long now, best = 0;
 	unsigned int i;
 
-	for (i = 0; pll->table[i].m; i++) {
-		now = __pll_params_to_rate(parent_rate, pll->table[i].m,
-					   1, 0, pll);
+	for (i = 0; pll->table[i]; i++) {
+		now = __pll_params_to_rate(parent_rate, pll->table[i], 0, pll);
 		if (meson_clk_pll_is_better(rate, best, now, pll)) {
 			best = now;
-			*m = pll->table[i].m;
+			*m = pll->table[i];
 		}
 
 		if (now == rate)
@@ -325,8 +310,8 @@ static int meson_clk_get_pll_parent_rate(struct clk_hw *hw,
 	return 0;
 }
 
-static int meson_clk_pll_determine_rate_no_n(struct clk_hw *hw,
-					     struct clk_rate_request *req)
+static int meson_clk_pll_determine_rate(struct clk_hw *hw,
+					struct clk_rate_request *req)
 {
 	struct clk_regmap *clk = to_clk_regmap(hw);
 	struct meson_clk_pll_data *pll = meson_clk_pll_data(clk);
@@ -343,147 +328,7 @@ static int meson_clk_pll_determine_rate_no_n(struct clk_hw *hw,
 		return ret;
 
 	req->best_parent_rate = parent_rate;
-	round = __pll_params_to_rate(parent_rate, m, 1, 0, pll);
-
-	if (!MESON_PARM_APPLICABLE(&pll->frac) || req->rate == round) {
-		req->rate = round;
-		return 0;
-	}
-
-	/*
-	 * The rate provided by the setting is not an exact match, let's
-	 * try to improve the result using the fractional parameter
-	 */
-	frac = __pll_params_with_frac(req->rate, parent_rate, m, 1, pll);
-	req->rate = __pll_params_to_rate(parent_rate, m, 1, frac, pll);
-
-	return 0;
-}
-
-static int meson_clk_get_pll_table_index(unsigned int index,
-					 unsigned int *m,
-					 unsigned int *n,
-					 struct meson_clk_pll_data *pll)
-{
-	if (!pll->table[index].n)
-		return -EINVAL;
-
-	*m = pll->table[index].m;
-	*n = pll->table[index].n;
-
-	return 0;
-}
-
-static unsigned int meson_clk_get_pll_range_m(unsigned long rate,
-					      unsigned long parent_rate,
-					      unsigned int n,
-					      struct meson_clk_pll_data *pll)
-{
-	u64 val = (u64)rate * n;
-
-	if (__pll_round_closest_mult(pll))
-		return DIV_ROUND_CLOSEST_ULL(val, parent_rate);
-
-	return div_u64(val,  parent_rate);
-}
-
-static int meson_clk_get_pll_range_index(unsigned long rate,
-					 unsigned long parent_rate,
-					 unsigned int index,
-					 unsigned int *m,
-					 unsigned int *n,
-					 struct meson_clk_pll_data *pll)
-{
-	*n = index + 1;
-
-	/* Check the predivider range */
-	if (*n >= (MESON_PARM_APPLICABLE(&pll->n) ? 1 << pll->n.width : 2))
-		return -EINVAL;
-
-	if (*n == 1) {
-		/* Get the boundaries out the way */
-		if (rate <= pll->range->min * parent_rate) {
-			*m = pll->range->min;
-			return -ENODATA;
-		} else if (rate >= pll->range->max * parent_rate) {
-			*m = pll->range->max;
-			return -ENODATA;
-		}
-	}
-
-	*m = meson_clk_get_pll_range_m(rate, parent_rate, *n, pll);
-
-	/* the pre-divider gives a multiplier too big - stop */
-	if (*m >= (1 << pll->m.width))
-		return -EINVAL;
-
-	return 0;
-}
-
-static int meson_clk_get_pll_get_index(unsigned long rate,
-				       unsigned long parent_rate,
-				       unsigned int index,
-				       unsigned int *m,
-				       unsigned int *n,
-				       struct meson_clk_pll_data *pll)
-{
-	if (pll->range)
-		return meson_clk_get_pll_range_index(rate, parent_rate,
-						     index, m, n, pll);
-	else if (pll->table)
-		return meson_clk_get_pll_table_index(index, m, n, pll);
-
-	return -EINVAL;
-}
-
-static int meson_clk_get_pll_settings(unsigned long rate,
-				      unsigned long parent_rate,
-				      unsigned int *best_m,
-				      unsigned int *best_n,
-				      struct meson_clk_pll_data *pll)
-{
-	unsigned long best = 0, now = 0;
-	unsigned int i, m, n;
-	int ret;
-
-	for (i = 0, ret = 0; !ret; i++) {
-		ret = meson_clk_get_pll_get_index(rate, parent_rate,
-						  i, &m, &n, pll);
-		if (ret == -EINVAL)
-			break;
-
-		now = __pll_params_to_rate(parent_rate, m, n, 0, pll);
-		if (meson_clk_pll_is_better(rate, best, now, pll)) {
-			best = now;
-			*best_m = m;
-			*best_n = n;
-
-			if (now == rate)
-				break;
-		}
-	}
-
-	return best ? 0 : -EINVAL;
-}
-
-static int meson_clk_pll_determine_rate(struct clk_hw *hw,
-					struct clk_rate_request *req)
-{
-	struct clk_regmap *clk = to_clk_regmap(hw);
-	struct meson_clk_pll_data *pll = meson_clk_pll_data(clk);
-	unsigned int m, n, frac;
-	unsigned long round;
-	int ret;
-
-	if (!MESON_PARM_APPLICABLE(&pll->n))
-		return meson_clk_pll_determine_rate_no_n(hw, req);
-
-	ret = meson_clk_get_pll_settings(req->rate, req->best_parent_rate,
-					 &m, &n, pll);
-	if (ret)
-		return ret;
-
-	round = __pll_params_to_rate(req->best_parent_rate, m, n, 0, pll);
+	round = __pll_params_to_rate(parent_rate, m, 0, pll);
 
 	if (!MESON_PARM_APPLICABLE(&pll->frac) || req->rate == round) {
 		req->rate = round;
@@ -494,8 +339,8 @@ static int meson_clk_pll_determine_rate(struct clk_hw *hw,
 	 * The rate provided by the setting is not an exact match, let's
 	 * try to improve the result using the fractional parameter
 	 */
-	frac = __pll_params_with_frac(req->rate, req->best_parent_rate, m, n, pll);
-	req->rate = __pll_params_to_rate(req->best_parent_rate, m, n, frac, pll);
+	frac = __pll_params_with_frac(req->rate, parent_rate, m, pll);
+	req->rate = __pll_params_to_rate(parent_rate, m, frac, pll);
 
 	return 0;
 }
@@ -664,7 +509,7 @@ static int meson_clk_pll_set_rate(struct clk_hw *hw, unsigned long rate,
 {
 	struct clk_regmap *clk = to_clk_regmap(hw);
 	struct meson_clk_pll_data *pll = meson_clk_pll_data(clk);
-	unsigned int enabled, m, n, frac = 0;
+	unsigned int enabled, m, frac = 0;
 	unsigned long old_rate;
 	int ret;
 
@@ -673,7 +518,7 @@ static int meson_clk_pll_set_rate(struct clk_hw *hw, unsigned long rate,
 
 	old_rate = clk_hw_get_rate(hw);
 
-	ret = meson_clk_get_pll_settings(rate, parent_rate, &m, &n, pll);
+	ret = meson_clk_get_pll_mult(rate, parent_rate, &m, pll);
 	if (ret)
 		return ret;
 
@@ -681,12 +526,10 @@ static int meson_clk_pll_set_rate(struct clk_hw *hw, unsigned long rate,
 	if (enabled)
 		meson_clk_pll_disable(hw);
 
-	if (MESON_PARM_APPLICABLE(&pll->n))
-		meson_parm_write(clk->map, &pll->n, n);
 	meson_parm_write(clk->map, &pll->m, m);
 
 	if (MESON_PARM_APPLICABLE(&pll->frac)) {
-		frac = __pll_params_with_frac(rate, parent_rate, m, n, pll);
+		frac = __pll_params_with_frac(rate, parent_rate, m, pll);
 		meson_parm_write(clk->map, &pll->frac, frac);
 	}
 
diff --git a/drivers/clk/meson/clk-pll.h b/drivers/clk/meson/clk-pll.h
index 8384b75ae38d..1100bd795056 100644
--- a/drivers/clk/meson/clk-pll.h
+++ b/drivers/clk/meson/clk-pll.h
@@ -11,22 +11,11 @@
 #include <linux/regmap.h>
 #include "parm.h"
 
-struct pll_params_table {
-	unsigned int	m;
-	unsigned int	n;
-};
-
 struct pll_mult_range {
 	unsigned int	min;
 	unsigned int	max;
 };
 
-#define PLL_PARAMS(_m, _n)						\
-	{								\
-		.m		= (_m),					\
-		.n		= (_n),					\
-	}
-
 #define CLK_MESON_PLL_ROUND_CLOSEST	BIT(0)
 #define CLK_MESON_PLL_NOINIT_ENABLED	BIT(1)
 #define CLK_MESON_PLL_RST_ACTIVE_LOW	BIT(2)
@@ -34,7 +23,6 @@ struct pll_mult_range {
 struct meson_clk_pll_data {
 	struct parm en;
 	struct parm m;
-	struct parm n;
 	struct parm frac;
 	struct parm l;
 	struct parm rst;
@@ -42,7 +30,7 @@ struct meson_clk_pll_data {
 	struct parm l_detect;
 	const struct reg_sequence *init_regs;
 	unsigned int init_count;
-	const struct pll_params_table *table;
+	const unsigned int *table;
 	const struct pll_mult_range *range;
 	unsigned int frac_max;
 	u8 flags;
diff --git a/drivers/clk/meson/g12a.c b/drivers/clk/meson/g12a.c
index 1bc27aff7140..ae952b65f256 100644
--- a/drivers/clk/meson/g12a.c
+++ b/drivers/clk/meson/g12a.c
@@ -740,10 +740,7 @@ static const struct reg_sequence g12a_pcie_pll_init_regs[] = {
 };
 
 /* Keep a single entry table for recalc/round_rate() ops */
-static const struct pll_params_table g12a_pcie_pll_table[] = {
-	PLL_PARAMS(150, 1),
-	{0, 0},
-};
+static const unsigned int g12a_pcie_pll_mult_table[] = { 150, 0 };
 
 static struct clk_regmap g12a_pcie_pll_dco = {
 	.data = &(struct meson_clk_pll_data){
@@ -772,7 +769,7 @@ static struct clk_regmap g12a_pcie_pll_dco = {
 			.shift   = 29,
 			.width   = 1,
 		},
-		.table = g12a_pcie_pll_table,
+		.table = g12a_pcie_pll_mult_table,
 		.init_regs = g12a_pcie_pll_init_regs,
 		.init_count = ARRAY_SIZE(g12a_pcie_pll_init_regs),
 	},
diff --git a/drivers/clk/meson/meson8b.c b/drivers/clk/meson/meson8b.c
index 974941f7f467..670b89479906 100644
--- a/drivers/clk/meson/meson8b.c
+++ b/drivers/clk/meson/meson8b.c
@@ -95,28 +95,9 @@ struct meson8b_clk_reset {
 	struct regmap *regmap;
 };
 
-static const struct pll_params_table sys_pll_params_table[] = {
-	PLL_PARAMS(50, 1),
-	PLL_PARAMS(51, 1),
-	PLL_PARAMS(52, 1),
-	PLL_PARAMS(53, 1),
-	PLL_PARAMS(54, 1),
-	PLL_PARAMS(55, 1),
-	PLL_PARAMS(56, 1),
-	PLL_PARAMS(57, 1),
-	PLL_PARAMS(58, 1),
-	PLL_PARAMS(59, 1),
-	PLL_PARAMS(60, 1),
-	PLL_PARAMS(61, 1),
-	PLL_PARAMS(62, 1),
-	PLL_PARAMS(63, 1),
-	PLL_PARAMS(64, 1),
-	PLL_PARAMS(65, 1),
-	PLL_PARAMS(66, 1),
-	PLL_PARAMS(67, 1),
-	PLL_PARAMS(68, 1),
-	PLL_PARAMS(84, 1),
-	{ /* sentinel */ },
+static const unsigned int sys_pll_mult_table[] = {
+	50, 51, 52, 53, 54, 55, 56, 57, 58, 59, 60,
+	61, 62, 63, 64, 65, 66, 67, 68, 84, 0
 };
 
 static struct clk_regmap meson8b_fixed_prediv = {
@@ -251,25 +232,9 @@ static const struct reg_sequence meson8b_hdmi_pll_init_regs[] = {
 	{ .reg = HHI_VID2_PLL_CNTL2,	.def = 0x0430a800 },
 };
 
-static const struct pll_params_table meson8b_hdmi_pll_params_table[] = {
-	PLL_PARAMS(40, 1),
-	PLL_PARAMS(42, 1),
-	PLL_PARAMS(44, 1),
-	PLL_PARAMS(45, 1),
-	PLL_PARAMS(49, 1),
-	PLL_PARAMS(52, 1),
-	PLL_PARAMS(54, 1),
-	PLL_PARAMS(56, 1),
-	PLL_PARAMS(59, 1),
-	PLL_PARAMS(60, 1),
-	PLL_PARAMS(61, 1),
-	PLL_PARAMS(62, 1),
-	PLL_PARAMS(64, 1),
-	PLL_PARAMS(66, 1),
-	PLL_PARAMS(68, 1),
-	PLL_PARAMS(71, 1),
-	PLL_PARAMS(82, 1),
-	{ /* sentinel */ }
+static const unsigned int meson8b_hdmi_pll_mult_table[] = {
+	40, 42, 44, 45, 49, 52, 54, 56, 59,
+	60, 61, 62, 64, 66, 68, 71, 82, 0
 };
 
 static struct clk_regmap meson8b_hdmi_pll_dco = {
@@ -299,7 +264,7 @@ static struct clk_regmap meson8b_hdmi_pll_dco = {
 			.shift   = 29,
 			.width   = 1,
 		},
-		.table = meson8b_hdmi_pll_params_table,
+		.table = meson8b_hdmi_pll_mult_table,
 		.init_regs = meson8b_hdmi_pll_init_regs,
 		.init_count = ARRAY_SIZE(meson8b_hdmi_pll_init_regs),
 	},
@@ -393,7 +358,7 @@ static struct clk_regmap meson8b_sys_pll_dco = {
 			.shift   = 29,
 			.width   = 1,
 		},
-		.table = sys_pll_params_table,
+		.table = sys_pll_mult_table,
 	},
 	.hw.init = &(struct clk_init_data){
 		.name = "sys_pll_dco",
@@ -2115,10 +2080,7 @@ static const struct reg_sequence meson8m2_gp_pll_init_regs[] = {
 	{ .reg = HHI_GP_PLL_CNTL5,	.def = 0x00003000 },
 };
 
-static const struct pll_params_table meson8m2_gp_pll_params_table[] = {
-	PLL_PARAMS(182, 1),
-	{ /* sentinel */ },
-};
+static const unsigned int meson8m2_gp_pll_mult_table[] = { 182, 0 };
 
 static struct clk_regmap meson8m2_gp_pll_dco = {
 	.data = &(struct meson_clk_pll_data){
@@ -2142,7 +2104,7 @@ static struct clk_regmap meson8m2_gp_pll_dco = {
 			.shift   = 29,
 			.width   = 1,
 		},
-		.table = meson8m2_gp_pll_params_table,
+		.table = meson8m2_gp_pll_mult_table,
 		.init_regs = meson8m2_gp_pll_init_regs,
 		.init_count = ARRAY_SIZE(meson8m2_gp_pll_init_regs),
 	},

-- 
2.47.1

