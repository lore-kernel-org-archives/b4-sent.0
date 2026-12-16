From: Han Gao <gaohan@iscas.ac.cn>
Date: Wed, 16 Dec 2026 20:45:37 +0800
Subject: [PATCH 04/12] clk: sophgo: sg2042: Watch the input divider for
 rate changes
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261216-sg2042-pisces-v1-4-f0466c2bda53@iscas.ac.cn>
References: <20261216-sg2042-pisces-v1-0-f0466c2bda53@iscas.ac.cn>
In-Reply-To: <20261216-sg2042-pisces-v1-0-f0466c2bda53@iscas.ac.cn>
To: Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Chen Wang <chen.wang@linux.dev>, 
 Inochi Amaoto <inochiama@gmail.com>, Chao Wei <chao.wei@sophgo.com>, 
 Daniel Lezcano <daniel.lezcano@kernel.org>, 
 Thomas Gleixner <tglx@kernel.org>, Stephen Boyd <sboyd@kernel.org>, 
 Brian Masney <bmasney+clk@redhat.com>, 
 Jerome Brunet <jbrunet+clk@baylibre.com>, 
 Lorenzo Pieralisi <lpieralisi@kernel.org>, 
 =?utf-8?q?Krzysztof_Wilczy=C5=84ski?= <kwilczynski@kernel.org>, 
 Manivannan Sadhasivam <mani@kernel.org>, 
 Bjorn Helgaas <bhelgaas@google.com>, Paul Walmsley <pjw@kernel.org>, 
 Palmer Dabbelt <palmer@dabbelt.com>, Albert Ou <aou@eecs.berkeley.edu>, 
 Alexandre Ghiti <alex@ghiti.fr>, Richard Cochran <richardcochran@gmail.com>
Cc: Chen Wang <unicorn_wang@outlook.com>, devicetree@vger.kernel.org, 
 sophgo@lists.linux.dev, linux-kernel@vger.kernel.org, 
 linux-clk@vger.kernel.org, linux-pci@vger.kernel.org, 
 linux-riscv@lists.infradead.org, Icenowy Zheng <uwu@icenowy.me>, 
 Yao Zi <me@ziyao.cc>, Han Gao <rabenda.cn@gmail.com>, 
 netdev@vger.kernel.org, Han Gao <gaohan@iscas.ac.cn>
X-Mailer: b4 0.14.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797425350; l=5660;
 i=gaohan@iscas.ac.cn; s=20261021; h=from:subject:message-id;
 bh=aHkKafCddZzvFp8xNy8zmDRda5Llwma8M9qipIEub9A=;
 b=743PRzKWYkrJ8pMh87NftkFXNAiKpHHkIBbQxxvTFzbL+vch44rHxtEBzTJB1whiKdfAzdFNx
 ev35SBYSr9+BMIWF5PKzyMHzVwYCOsxJTT9qIz1RNzzlHeUTOiphhGR
X-Developer-Key: i=gaohan@iscas.ac.cn; a=ed25519;
 pk=J8WHEK3filS86QaCaIHDGafqhxKyQ4K7+vFgRirTIiY=
X-Endpoint-Received: by B4 Relay for gaohan@iscas.ac.cn/20261021 with auth_id=1262
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A rate notifier on the mux also runs when the caller changes its
parent. Restoring the previous input then undoes the requested switch.

Watch the main PLL divider instead. Switch to the fixed input while
the divider rate changes and restore the input on completion or abort
only if this notifier switched it. Pass CLK_MUX_READ_ONLY to the mux
helper for the two read-only muxes.

Fixes: 48cf7e01386e ("clk: sophgo: Add SG2042 clock driver")
Signed-off-by: Han Gao <gaohan@iscas.ac.cn>
---
 drivers/clk/sophgo/clk-sg2042-clkgen.c | 61 ++++++++++++++++++----------------
 1 file changed, 32 insertions(+), 29 deletions(-)

diff --git a/drivers/clk/sophgo/clk-sg2042-clkgen.c b/drivers/clk/sophgo/clk-sg2042-clkgen.c
index 6abc2c973c4907463d4422753e340f4927bf655b..8a381dca24eadcf88c4d933e51967d9e13815249 100644
--- a/drivers/clk/sophgo/clk-sg2042-clkgen.c
+++ b/drivers/clk/sophgo/clk-sg2042-clkgen.c
@@ -136,8 +136,6 @@ struct sg2042_gate_clock {
  *			**NOTE**: MUX registers are ALL in CLOCK!
  * @shift:		shift of "Clock Select" in mux selection register
  * @width:		width of "Clock Select" in mux selection register
- * @clk_nb:		used for notification
- * @original_index:	set by notifier callback
  */
 struct sg2042_mux_clock {
 	struct clk_hw hw;
@@ -147,12 +145,13 @@ struct sg2042_mux_clock {
 	u32 offset_select;
 	u8 shift;
 	u8 width;
-
-	struct notifier_block clk_nb;
-	u8 original_index;
 };
 
-#define to_sg2042_mux_nb(_nb) container_of(_nb, struct sg2042_mux_clock, clk_nb)
+struct sg2042_mux_notifier {
+	struct notifier_block nb;
+	struct clk_hw *hw;
+	bool switched;
+};
 
 static unsigned long sg2042_clk_divider_recalc_rate(struct clk_hw *hw,
 						    unsigned long parent_rate)
@@ -550,7 +549,7 @@ static const struct clk_hw *clk_mux_ddr23[] = { NULL };
 static const struct clk_hw *clk_mux_rp_cpu_normal[] = { NULL };
 static const struct clk_hw *clk_mux_axi_ddr[] = { NULL };
 
-static struct sg2042_mux_clock sg2042_mux_clks[] = {
+static const struct sg2042_mux_clock sg2042_mux_clks[] = {
 	SG2042_MUX(MUX_CLK_DDR01, "clk_mux_ddr01", clk_mux_ddr01_p,
 		   CLK_SET_RATE_PARENT | CLK_SET_RATE_NO_REPARENT | CLK_MUX_READ_ONLY,
 		   R_CLKSELREG0, 2, 1),
@@ -949,18 +948,13 @@ static int sg2042_mux_notifier_cb(struct notifier_block *nb,
 				  unsigned long event,
 				  void *data)
 {
-	struct sg2042_mux_clock *mux = to_sg2042_mux_nb(nb);
+	struct sg2042_mux_notifier *mux = container_of(nb, struct sg2042_mux_notifier, nb);
 	const struct clk_ops *ops = &clk_mux_ops;
-	struct clk_notifier_data *ndata = data;
-	struct clk_hw *hw;
+	struct clk_hw *hw = mux->hw;
 	int ret = 0;
 
-	hw = __clk_get_hw(ndata->clk);
-
 	/* To switch to fpll before changing rate and restore after that */
 	if (event == PRE_RATE_CHANGE) {
-		mux->original_index = ops->get_parent(hw);
-
 		/*
 		 * "1" is the array index of the second parent input source of
 		 * mux. For SG2042, it's fpll for all mux clocks.
@@ -968,10 +962,13 @@ static int sg2042_mux_notifier_cb(struct notifier_block *nb,
 		 * mux, For SG2042, it's mpll.
 		 * FIXME, any good idea to avoid magic number?
 		 */
-		if (mux->original_index == 0)
+		if (!ops->get_parent(hw)) {
 			ret = ops->set_parent(hw, 1);
-	} else if (event == POST_RATE_CHANGE) {
-		ret = ops->set_parent(hw, mux->original_index);
+			mux->switched = !ret;
+		}
+	} else if (mux->switched && (event == POST_RATE_CHANGE || event == ABORT_RATE_CHANGE)) {
+		ret = ops->set_parent(hw, 0);
+		mux->switched = false;
 	}
 
 	return notifier_from_errno(ret);
@@ -979,15 +976,18 @@ static int sg2042_mux_notifier_cb(struct notifier_block *nb,
 
 static int sg2042_clk_register_muxs(struct device *dev,
 				    struct sg2042_clk_data *clk_data,
-				    struct sg2042_mux_clock mux_clks[],
+				    const struct sg2042_mux_clock mux_clks[],
 				    int num_mux_clks)
 {
-	struct sg2042_mux_clock *mux;
+	const struct sg2042_mux_clock *mux;
 	struct clk_hw *hw;
 	int i, ret = 0;
 
 	for (i = 0; i < num_mux_clks; i++) {
+		unsigned long flags;
+
 		mux = &mux_clks[i];
+		flags = mux->hw.init->flags;
 
 		hw = __devm_clk_hw_register_mux
 			(dev,
@@ -997,11 +997,11 @@ static int sg2042_clk_register_muxs(struct device *dev,
 			 NULL,
 			 mux->hw.init->parent_hws,
 			 NULL,
-			 mux->hw.init->flags,
+			 flags & ~CLK_MUX_READ_ONLY,
 			 clk_data->iobase + mux->offset_select,
 			 mux->shift,
 			 BIT(mux->width) - 1,
-			 0,
+			 flags & CLK_MUX_READ_ONLY,
 			 sg2042_mux_table,
 			 &sg2042_clk_lock);
 		if (IS_ERR(hw)) {
@@ -1028,15 +1028,18 @@ static int sg2042_clk_register_muxs(struct device *dev,
 			break;
 		}
 
-		/*
-		 * FIXME: Theoretically, we should set parent for the
-		 * mux, but seems hardware has done this for us with
-		 * default value, so we don't set parent again here.
-		 */
+		if (!(flags & CLK_MUX_READ_ONLY)) {
+			struct sg2042_mux_notifier *notifier;
+
+			notifier = devm_kzalloc(dev, sizeof(*notifier), GFP_KERNEL);
+			if (!notifier)
+				return -ENOMEM;
 
-		if (!(mux->hw.init->flags & CLK_MUX_READ_ONLY)) {
-			mux->clk_nb.notifier_call = sg2042_mux_notifier_cb;
-			ret = devm_clk_notifier_register(dev, hw->clk, &mux->clk_nb);
+			/* Watch the divider so changing the mux parent stays independent. */
+			notifier->hw = hw;
+			notifier->nb.notifier_call = sg2042_mux_notifier_cb;
+			ret = devm_clk_notifier_register(dev, mux->hw.init->parent_hws[0]->clk,
+							 &notifier->nb);
 			if (ret) {
 				pr_err("failed to register clock notifier for %s\n",
 				       mux->hw.init->name);

-- 
2.47.3

