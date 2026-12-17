From: Ronald Claveau <linux-kernel-dev@aliel.fr>
Date: Thu, 17 Dec 2026 19:23:52 +0100
Subject: [PATCH RFT v3 03/11] clk: meson: vid-pll-div: add set_rate and
 determine_rate support
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261217-aml_pll_clock-v3-3-a4a73d5a8d9a@aliel.fr>
References: <20261217-aml_pll_clock-v3-0-a4a73d5a8d9a@aliel.fr>
In-Reply-To: <20261217-aml_pll_clock-v3-0-a4a73d5a8d9a@aliel.fr>
To: Neil Armstrong <neil.armstrong@linaro.org>, 
 Jerome Brunet <jbrunet@baylibre.com>, Stephen Boyd <sboyd@kernel.org>, 
 Brian Masney <bmasney+clk@redhat.com>, Kevin Hilman <khilman@baylibre.com>, 
 Martin Blumenstingl <martin.blumenstingl@googlemail.com>, 
 Jian Hu <jian.hu@amlogic.com>
Cc: Lucas Tanure <tanure@linux.com>, linux-amlogic@lists.infradead.org, 
 linux-clk@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-kernel@vger.kernel.org, Ronald Claveau <linux-kernel-dev@aliel.fr>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=4742;
 i=linux-kernel-dev@aliel.fr; h=from:subject:message-id;
 bh=EL9AoqT1QUN4V8aoc63eNpLItB4X9iXUU6zITHtTVek=;
 b=owGbwMvMwCWm1SvKXP3cUInxtFoSQ7aKxtH21M/mP+Su8Lw/aKN46s7uBL75l4Mlj3Kv5T0o8
 Za3g3FHRykLgxgXg6yYIkv/XMsT7y4fPfN1j3oKzBxWJpAhDFycAjCR3laG/06MBmLuB7ONE8SX
 t7yU8Xl970r0oTtb254E5vB5reS2y2VkeHjDYFdtuU1A/EL1U2a3+N6XBiwwCdjPXlAql/hyx61
 37AA=
X-Developer-Key: i=linux-kernel-dev@aliel.fr; a=openpgp;
 fpr=DFD863F61375BF917F0012173953305EF1D0EC3E
X-Endpoint-Received: by B4 Relay for linux-kernel-dev@aliel.fr/default with auth_id=744
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Currently, the Amlogic video PLL divider driver only provides read-only
clock operations (`meson_vid_pll_div_ro_ops`).

Add a `preset` parameter to `struct meson_vid_pll_div_data` and implement
`determine_rate()` and `set_rate()` callbacks to allow changing the
divider ratio at runtime. Export the new `meson_vid_pll_div_ops`
under the `CLK_MESON` namespace.

Signed-off-by: Ronald Claveau <linux-kernel-dev@aliel.fr>
---
 drivers/clk/meson/vid-pll-div.c | 97 ++++++++++++++++++++++++++++++++++++++++-
 drivers/clk/meson/vid-pll-div.h |  2 +
 2 files changed, 98 insertions(+), 1 deletion(-)

diff --git a/drivers/clk/meson/vid-pll-div.c b/drivers/clk/meson/vid-pll-div.c
index 2a3cdbe6d86a..0a5aad8b2f8d 100644
--- a/drivers/clk/meson/vid-pll-div.c
+++ b/drivers/clk/meson/vid-pll-div.c
@@ -5,6 +5,7 @@
  */
 
 #include <linux/clk-provider.h>
+#include <linux/delay.h>
 #include <linux/module.h>
 
 #include "clk-regmap.h"
@@ -72,6 +73,13 @@ static const struct vid_pll_div *_get_table_val(unsigned int shift_val,
 	return NULL;
 }
 
+static unsigned long vid_pll_div_calc_rate(unsigned long parent_rate,
+					   const struct vid_pll_div *div)
+{
+	return DIV_ROUND_UP_ULL((u64)parent_rate * div->multiplier,
+				div->divider);
+}
+
 static unsigned long meson_vid_pll_div_recalc_rate(struct clk_hw *hw,
 						   unsigned long parent_rate)
 {
@@ -86,9 +94,96 @@ static unsigned long meson_vid_pll_div_recalc_rate(struct clk_hw *hw,
 		return 0;
 	}
 
-	return DIV_ROUND_UP_ULL(parent_rate * div->multiplier, div->divider);
+	return vid_pll_div_calc_rate(parent_rate, div);
+}
+
+static int meson_vid_pll_div_determine_rate(struct clk_hw *hw,
+					    struct clk_rate_request *req)
+{
+	const struct vid_pll_div *div, *best = NULL;
+	unsigned long best_rate = 0, rate;
+	unsigned long best_diff = ULONG_MAX, diff;
+	int i;
+
+	for (i = 0; i < ARRAY_SIZE(vid_pll_div_table); i++) {
+		div = &vid_pll_div_table[i];
+		rate = vid_pll_div_calc_rate(req->best_parent_rate, div);
+		if (rate < req->min_rate || rate > req->max_rate)
+			continue;
+		diff = abs_diff(rate, req->rate);
+		if (!best || diff < best_diff) {
+			best_diff = diff;
+			best = div;
+			best_rate = rate;
+		}
+	}
+
+	if (!best)
+		return -EINVAL;
+
+	req->rate = best_rate;
+	return 0;
+}
+
+static const struct vid_pll_div *meson_vid_pll_div_get_div(unsigned long rate,
+							    unsigned long parent_rate)
+{
+	const struct vid_pll_div *div;
+	int i;
+
+	for (i = 0; i < ARRAY_SIZE(vid_pll_div_table); i++) {
+		div = &vid_pll_div_table[i];
+
+		if (vid_pll_div_calc_rate(parent_rate, div) == rate)
+			return div;
+	}
+
+	return NULL;
 }
 
+static int meson_vid_pll_div_set_rate(struct clk_hw *hw, unsigned long rate,
+				      unsigned long parent_rate)
+{
+	struct clk_regmap *clk = to_clk_regmap(hw);
+	struct meson_vid_pll_div_data *pll_div = meson_vid_pll_div_data(clk);
+	const struct vid_pll_div *div = meson_vid_pll_div_get_div(rate, parent_rate);
+
+	if (!div)
+		return -EINVAL;
+
+	/* Clear sel, preset, val */
+	meson_parm_write(clk->map, &pll_div->sel, 0);
+	meson_parm_write(clk->map, &pll_div->val, 0);
+
+	if (MESON_PARM_APPLICABLE(&pll_div->preset)) {
+		meson_parm_write(clk->map, &pll_div->preset, 1);
+		usleep_range(10, 20);
+		meson_parm_write(clk->map, &pll_div->preset, 0);
+		usleep_range(10, 20);
+	}
+
+	/* Setup sel, then val under preset */
+	meson_parm_write(clk->map, &pll_div->sel, div->shift_sel);
+	meson_parm_write(clk->map, &pll_div->val, div->shift_val);
+
+	if (MESON_PARM_APPLICABLE(&pll_div->preset)) {
+		meson_parm_write(clk->map, &pll_div->preset, 1);
+		usleep_range(10, 20);
+		meson_parm_write(clk->map, &pll_div->preset, 0);
+		usleep_range(10, 20);
+	}
+
+	return 0;
+}
+
+const struct clk_ops meson_vid_pll_div_ops = {
+	.init		= clk_regmap_init,
+	.recalc_rate	= meson_vid_pll_div_recalc_rate,
+	.determine_rate	= meson_vid_pll_div_determine_rate,
+	.set_rate	= meson_vid_pll_div_set_rate,
+};
+EXPORT_SYMBOL_NS_GPL(meson_vid_pll_div_ops, "CLK_MESON");
+
 const struct clk_ops meson_vid_pll_div_ro_ops = {
 	.init		= clk_regmap_init,
 	.recalc_rate	= meson_vid_pll_div_recalc_rate,
diff --git a/drivers/clk/meson/vid-pll-div.h b/drivers/clk/meson/vid-pll-div.h
index c0128e33ccf9..297d05302dad 100644
--- a/drivers/clk/meson/vid-pll-div.h
+++ b/drivers/clk/meson/vid-pll-div.h
@@ -12,9 +12,11 @@
 
 struct meson_vid_pll_div_data {
 	struct parm val;
+	struct parm preset;
 	struct parm sel;
 };
 
+extern const struct clk_ops meson_vid_pll_div_ops;
 extern const struct clk_ops meson_vid_pll_div_ro_ops;
 
 #endif /* __MESON_VID_PLL_DIV_H */

-- 
2.56.1

