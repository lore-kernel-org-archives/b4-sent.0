From: Jian Hu <jian.hu@amlogic.com>
Date: Wed, 30 Dec 2026 20:15:45 +0800
Subject: [PATCH RFT v5 06/16] clk: meson: pll: Add parent rate negotiation
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261230-meson_refactor_n-v5-6-d2400c9284d9@amlogic.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798632963; l=8198;
 i=jian.hu@amlogic.com; s=20260415; h=from:subject:message-id;
 bh=S5PmEubzHnrwJDvohvy6m2E+7LXOdkAFG5NvtjdOoZk=;
 b=EjfPBzbO3JEq5CKAKVnd1jdgmmVjTqWuJmj48dBi7fUNQqprLQ//ExKwsEDnuXiZPHkY/4alJ
 LWBjkxb5LyeC0q2Wc4k2bcQPse1S5ubdGenKTiq2DDGZpL0z24d/lvR
X-Developer-Key: i=jian.hu@amlogic.com; a=ed25519;
 pk=zHUE+rNtH9z+Sb8au1/elWknjFQmy5QDVkBoxleuOIA=
X-Endpoint-Received: by B4 Relay for jian.hu@amlogic.com/20260415 with auth_id=735
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The PLL pre-divider is about to become a regular divider clock and the
parent of the PLL DCO. Unlike the input clock it used to be, this parent
can change rate, so the parent rate must be negotiated on every rate
request: the middle of the multiplier range is tried first, then the other
end of the range when the computed multiplier does not fit.

A multiplier below the minimum is not rejected in the negotiation: rate
negotiation is best effort, and the final rate is resolved through
meson_clk_get_pll_range() and meson_clk_get_pll_table(). Range PLLs clamp
a multiplier below the minimum to the lowest supported setting, as they
already do above the maximum; table PLLs keep the existing lookup rules.

Add the negotiation helpers and use them from determine_rate() for the PLLs
which do not have an n parameter yet. PLLs which still carry n keep the
existing path, so this change does not depend on the removal of the n
parameter and the tree stays bisectable while the SoC drivers are converted
one by one.

Signed-off-by: Jian Hu <jian.hu@amlogic.com>
---
 drivers/clk/meson/clk-pll.c | 224 ++++++++++++++++++++++++++++++++++++++++++++
 1 file changed, 224 insertions(+)

diff --git a/drivers/clk/meson/clk-pll.c b/drivers/clk/meson/clk-pll.c
index 29b5222983df..26dc7bb8c35c 100644
--- a/drivers/clk/meson/clk-pll.c
+++ b/drivers/clk/meson/clk-pll.c
@@ -31,6 +31,7 @@
 #include <linux/err.h>
 #include <linux/io.h>
 #include <linux/math64.h>
+#include <linux/minmax.h>
 #include <linux/module.h>
 
 #include "clk-regmap.h"
@@ -139,6 +140,226 @@ static bool meson_clk_pll_is_better(unsigned long rate,
 	return false;
 }
 
+static unsigned int meson_clk_pll_min_mult(struct meson_clk_pll_data *pll)
+{
+	unsigned int i, min_mult = UINT_MAX;
+
+	if (pll->range)
+		return pll->range->min;
+
+	for (i = 0; pll->table && pll->table[i].m; i++)
+		min_mult = min(min_mult, pll->table[i].m);
+
+	return min_mult == UINT_MAX ? 0 : min_mult;
+}
+
+static unsigned int meson_clk_pll_max_mult(struct meson_clk_pll_data *pll)
+{
+	unsigned int i, max_mult = 0;
+
+	if (pll->range)
+		return pll->range->max;
+
+	for (i = 0; pll->table && pll->table[i].m; i++)
+		max_mult = max(max_mult, pll->table[i].m);
+
+	return max_mult;
+}
+
+static unsigned int meson_clk_pll_rate_to_mult(unsigned long rate,
+					       unsigned long parent_rate,
+					       struct meson_clk_pll_data *pll)
+{
+	unsigned long mult = rate / parent_rate;
+
+	/*
+	 * Compute the round-closest quotient by hand: DIV_ROUND_CLOSEST_ULL()
+	 * adds divisor / 2 to the dividend and wraps for rates close to
+	 * ULONG_MAX, which the CCF hands out when a divider parent clamps an
+	 * overflowing product.
+	 */
+	if (__pll_round_closest_mult(pll) &&
+	    rate % parent_rate >= parent_rate - parent_rate / 2)
+		mult++;
+
+	return min_t(unsigned long, mult, UINT_MAX);
+}
+
+/* m_hint must be non-zero */
+static int __meson_clk_get_pll_parent_rate(struct clk_rate_request *req,
+					   unsigned int m_hint,
+					   unsigned long *parent_rate,
+					   unsigned int *m,
+					   struct meson_clk_pll_data *pll)
+{
+	unsigned long pr;
+
+	/*
+	 * Compute ceil(rate / m_hint) by hand: DIV_ROUND_UP_ULL() adds
+	 * (m_hint - 1) to the dividend and wraps to 0 for rates close to
+	 * ULONG_MAX, which a divider parent clamps to when its own product
+	 * overflows.
+	 */
+	pr = clk_hw_round_rate(req->best_parent_hw,
+			       req->rate / m_hint + !!(req->rate % m_hint));
+	if (!pr)
+		return -EINVAL;
+
+	*parent_rate = pr;
+	*m = meson_clk_pll_rate_to_mult(req->rate, pr, pll);
+
+	return 0;
+}
+
+static int meson_clk_get_pll_range(unsigned long rate,
+				   unsigned long parent_rate,
+				   unsigned int *m,
+				   struct meson_clk_pll_data *pll)
+{
+	/* Get the boundaries out the way */
+	if (rate <= pll->range->min * parent_rate) {
+		*m = pll->range->min;
+		return 0;
+	} else if (rate >= pll->range->max * parent_rate) {
+		*m = pll->range->max;
+		return 0;
+	}
+
+	*m = meson_clk_pll_rate_to_mult(rate, parent_rate, pll);
+
+	/* the pre-divider gives a multiplier too big - stop */
+	if (*m >= (1 << pll->m.width))
+		return -EINVAL;
+
+	return 0;
+}
+
+static int meson_clk_get_pll_table(unsigned long rate,
+				   unsigned long parent_rate,
+				   unsigned int *m,
+				   struct meson_clk_pll_data *pll)
+{
+	unsigned long now, best = 0;
+	unsigned int i;
+
+	for (i = 0; pll->table[i].m; i++) {
+		now = __pll_params_to_rate(parent_rate, pll->table[i].m,
+					   1, 0, pll);
+		if (meson_clk_pll_is_better(rate, best, now, pll)) {
+			best = now;
+			*m = pll->table[i].m;
+		}
+
+		if (now == rate)
+			break;
+	}
+
+	return best ? 0 : -EINVAL;
+}
+
+static int meson_clk_get_pll_mult(unsigned long rate,
+				  unsigned long parent_rate,
+				  unsigned int *m,
+				  struct meson_clk_pll_data *pll)
+{
+	if (pll->range)
+		return meson_clk_get_pll_range(rate, parent_rate, m, pll);
+	else if (pll->table)
+		return meson_clk_get_pll_table(rate, parent_rate, m, pll);
+
+	return -EINVAL;
+}
+
+/*
+ * Negotiate the parent rate of the PLL.
+ *
+ * The pre-divider is a regular clock now, so the parent rate must be
+ * negotiated. Aim for the middle of the multiplier range first, so a
+ * divider parent, which can only round down, still leaves the multiplier
+ * within [m_min, m_max]. Retry from the other end of the range when the
+ * multiplier did not fit.
+ *
+ * CCF only propagates the chosen parent rate when CLK_SET_RATE_PARENT
+ * is set, so without the flag keep the current parent rate.
+ */
+static int meson_clk_get_pll_parent_rate(struct clk_hw *hw,
+					 struct clk_rate_request *req,
+					 unsigned long *parent_rate,
+					 struct meson_clk_pll_data *pll)
+{
+	unsigned int m, m_min, m_max, mid;
+	int ret;
+
+	if (!req->best_parent_hw)
+		return -EINVAL;
+
+	m_min = meson_clk_pll_min_mult(pll);
+	m_max = meson_clk_pll_max_mult(pll);
+	if (!m_min || !m_max)
+		return -EINVAL;
+
+	if (clk_hw_get_flags(hw) & CLK_SET_RATE_PARENT) {
+		mid = DIV_ROUND_UP(m_min + m_max, 2);
+		ret = __meson_clk_get_pll_parent_rate(req, mid, parent_rate,
+						      &m, pll);
+		if (ret)
+			return ret;
+
+		if (m > m_max)
+			ret = __meson_clk_get_pll_parent_rate(req, m_min,
+							      parent_rate,
+							      &m, pll);
+		else if (m < m_min)
+			ret = __meson_clk_get_pll_parent_rate(req, m_max,
+							      parent_rate,
+							      &m, pll);
+		if (ret)
+			return ret;
+	} else {
+		if (!req->best_parent_rate)
+			return -EINVAL;
+
+		*parent_rate = req->best_parent_rate;
+	}
+
+	return 0;
+}
+
+static int meson_clk_pll_determine_rate_no_n(struct clk_hw *hw,
+					     struct clk_rate_request *req)
+{
+	struct clk_regmap *clk = to_clk_regmap(hw);
+	struct meson_clk_pll_data *pll = meson_clk_pll_data(clk);
+	unsigned int m, frac;
+	unsigned long parent_rate, round;
+	int ret;
+
+	ret = meson_clk_get_pll_parent_rate(hw, req, &parent_rate, pll);
+	if (ret)
+		return ret;
+
+	ret = meson_clk_get_pll_mult(req->rate, parent_rate, &m, pll);
+	if (ret)
+		return ret;
+
+	req->best_parent_rate = parent_rate;
+	round = __pll_params_to_rate(parent_rate, m, 1, 0, pll);
+
+	if (!MESON_PARM_APPLICABLE(&pll->frac) || req->rate == round) {
+		req->rate = round;
+		return 0;
+	}
+
+	/*
+	 * The rate provided by the setting is not an exact match, let's
+	 * try to improve the result using the fractional parameter
+	 */
+	frac = __pll_params_with_frac(req->rate, parent_rate, m, 1, pll);
+	req->rate = __pll_params_to_rate(parent_rate, m, 1, frac, pll);
+
+	return 0;
+}
+
 static int meson_clk_get_pll_table_index(unsigned int index,
 					 unsigned int *m,
 					 unsigned int *n,
@@ -254,6 +475,9 @@ static int meson_clk_pll_determine_rate(struct clk_hw *hw,
 	unsigned long round;
 	int ret;
 
+	if (!MESON_PARM_APPLICABLE(&pll->n))
+		return meson_clk_pll_determine_rate_no_n(hw, req);
+
 	ret = meson_clk_get_pll_settings(req->rate, req->best_parent_rate,
 					 &m, &n, pll);
 	if (ret)

-- 
2.47.1

