From: Han Gao <gaohan@iscas.ac.cn>
Date: Wed, 16 Dec 2026 20:45:38 +0800
Subject: [PATCH 05/12] clk: sophgo: sg2042: Keep registered clocks local to
 each controller
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261216-sg2042-pisces-v1-5-f0466c2bda53@iscas.ac.cn>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797425350; l=15882;
 i=gaohan@iscas.ac.cn; s=20261021; h=from:subject:message-id;
 bh=xYMC1/e29DMeTe7lNDiZDH7gDb7g5EzDjX6VwEMCvt0=;
 b=ru92qJ+Pu409KCygfV9uOHPQUcMp3CL1OMoVD/WfitaZ18GEwRlOqEPMFHlZlQO7PumD9KcWx
 Xy9DGYiu3/dBwcEEJHNUtUkIvwBz5OoB7kluVzl40BWzUhgfHvdp/cb
X-Developer-Key: i=gaohan@iscas.ac.cn; a=ed25519;
 pk=J8WHEK3filS86QaCaIHDGafqhxKyQ4K7+vFgRirTIiY=
X-Endpoint-Received: by B4 Relay for gaohan@iscas.ac.cn/20261021 with auth_id=1262
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The clock core clears hw->init at registration. Registering the static
PLL and divider clocks a second time therefore exposes a NULL init
pointer. Copy the templates for each device.

Resolve local parents in the provider's onecell array. This also
removes the shared parent pointers updated by probe. Keep firmware
inputs and the existing clock tables unchanged.

Signed-off-by: Han Gao <gaohan@iscas.ac.cn>
---
 drivers/clk/sophgo/clk-sg2042-clkgen.c | 171 ++++++++++++++++-----------------
 drivers/clk/sophgo/clk-sg2042-pll.c    |  23 +++--
 2 files changed, 96 insertions(+), 98 deletions(-)

diff --git a/drivers/clk/sophgo/clk-sg2042-clkgen.c b/drivers/clk/sophgo/clk-sg2042-clkgen.c
index 8a381dca24eadcf88c4d933e51967d9e13815249..31bb65274e701aa38c19f9d6ae78bd73e39a227b 100644
--- a/drivers/clk/sophgo/clk-sg2042-clkgen.c
+++ b/drivers/clk/sophgo/clk-sg2042-clkgen.c
@@ -72,6 +72,7 @@
  * struct sg2042_divider_clock - Divider clock
  * @hw:			clk_hw for initialization
  * @id:			used to map clk_onecell_data
+ * @parent_id:		local clock ID for a gate or mux parent
  * @reg:		used for readl/writel.
  *			**NOTE**: DIV registers are ALL in CLOCK!
  * @lock:		spinlock to protect register access, modification of
@@ -97,6 +98,7 @@ struct sg2042_divider_clock {
 	struct clk_hw hw;
 
 	unsigned int id;
+	unsigned int parent_id;
 
 	void __iomem *reg;
 	/* protect register access */
@@ -116,6 +118,7 @@ struct sg2042_divider_clock {
  * struct sg2042_gate_clock - Gate clock
  * @hw:			clk_hw for initialization
  * @id:			used to map clk_onecell_data
+ * @parent_id:		local clock ID for a gate or mux parent
  * @offset_enable:	offset of gate enable registers
  * @bit_idx:		which bit in the register controls gating of this clock
  */
@@ -123,6 +126,7 @@ struct sg2042_gate_clock {
 	struct clk_hw hw;
 
 	unsigned int id;
+	unsigned int parent_id;
 
 	u32 offset_enable;
 	u8 bit_idx;
@@ -265,8 +269,8 @@ static const struct clk_ops sg2042_clk_divider_ro_ops = {
 /*
  * Clock initialization macro naming rules:
  * FW: use CLK_HW_INIT_FW_NAME
- * HW: use CLK_HW_INIT_HW
- * HWS: use CLK_HW_INIT_HWS
+ * HW: the parent is a divider template
+ * HWS: use the parent ID in the local provider's hws array
  * RO: means Read-Only
  */
 #define SG2042_DIV_FW(_id, _name, _parent,				\
@@ -337,9 +341,9 @@ static const struct clk_ops sg2042_clk_divider_ro_ops = {
 		       _r_ctrl, _shift, _width,				\
 		       _div_flag, _initval) {				\
 		.id = _id,						\
-		.hw.init = CLK_HW_INIT_HWS(				\
+		.parent_id = _parent,					\
+		.hw.init = CLK_HW_INIT_NO_PARENT(			\
 				_name,					\
-				_parent,				\
 				&sg2042_clk_divider_ops,		\
 				0),					\
 		.offset_ctrl = _r_ctrl,					\
@@ -353,9 +357,9 @@ static const struct clk_ops sg2042_clk_divider_ro_ops = {
 			  _r_ctrl, _shift, _width,			\
 			  _div_flag, _initval) {			\
 		.id = _id,						\
-		.hw.init = CLK_HW_INIT_HWS(				\
+		.parent_id = _parent,					\
+		.hw.init = CLK_HW_INIT_NO_PARENT(			\
 				_name,					\
-				_parent,				\
 				&sg2042_clk_divider_ro_ops,		\
 				0),					\
 		.offset_ctrl = _r_ctrl,					\
@@ -368,9 +372,9 @@ static const struct clk_ops sg2042_clk_divider_ro_ops = {
 #define SG2042_GATE_HWS(_id, _name, _parent, _flags,	\
 			_r_enable, _bit_idx) {		\
 		.id = _id,				\
-		.hw.init = CLK_HW_INIT_HWS(		\
+		.parent_id = _parent,					\
+		.hw.init = CLK_HW_INIT_NO_PARENT(	\
 				_name,			\
-				_parent,		\
 				NULL,			\
 				_flags),		\
 		.offset_enable = _r_enable,		\
@@ -418,15 +422,15 @@ static const struct clk_ops sg2042_clk_divider_ro_ops = {
  * from top to bottom, from upstream to downstream. Read TRM for details.
  */
 
-/* updated during probe/registration */
-static const struct clk_hw *clk_gate_ddr01_div0[] = { NULL };
-static const struct clk_hw *clk_gate_ddr01_div1[] = { NULL };
-static const struct clk_hw *clk_gate_ddr23_div0[] = { NULL };
-static const struct clk_hw *clk_gate_ddr23_div1[] = { NULL };
-static const struct clk_hw *clk_gate_rp_cpu_normal_div0[] = { NULL };
-static const struct clk_hw *clk_gate_rp_cpu_normal_div1[] = { NULL };
-static const struct clk_hw *clk_gate_axi_ddr_div0[] = { NULL };
-static const struct clk_hw *clk_gate_axi_ddr_div1[] = { NULL };
+/* Local parent IDs */
+#define clk_gate_ddr01_div0		GATE_CLK_DDR01_DIV0
+#define clk_gate_ddr01_div1		GATE_CLK_DDR01_DIV1
+#define clk_gate_ddr23_div0		GATE_CLK_DDR23_DIV0
+#define clk_gate_ddr23_div1		GATE_CLK_DDR23_DIV1
+#define clk_gate_rp_cpu_normal_div0	GATE_CLK_RP_CPU_NORMAL_DIV0
+#define clk_gate_rp_cpu_normal_div1	GATE_CLK_RP_CPU_NORMAL_DIV1
+#define clk_gate_axi_ddr_div0		GATE_CLK_AXI_DDR_DIV0
+#define clk_gate_axi_ddr_div1		GATE_CLK_AXI_DDR_DIV1
 
 static const struct sg2042_gate_clock sg2042_gate_clks_level_1[] = {
 	SG2042_GATE_FW(GATE_CLK_DDR01_DIV0, "clk_gate_ddr01_div0", "dpll0",
@@ -462,7 +466,7 @@ static const struct sg2042_gate_clock sg2042_gate_clks_level_1[] = {
 
 #define DEF_DIVFLAG (CLK_DIVIDER_ONE_BASED | CLK_DIVIDER_ALLOW_ZERO)
 
-static struct sg2042_divider_clock sg2042_div_clks_level_1[] = {
+static const struct sg2042_divider_clock sg2042_div_clks_level_1[] = {
 	SG2042_DIV_HWS_RO(DIV_CLK_DPLL0_DDR01_0,
 			  "clk_div_ddr01_0", clk_gate_ddr01_div0,
 			  R_CLKDIVREG27, 16, 5, DEF_DIVFLAG, 1),
@@ -543,11 +547,11 @@ static const struct clk_hw *clk_mux_axi_ddr_p[] = {
 	clk_div_axi_ddr_1,
 };
 
-/* Mux clocks to be updated during probe/registration */
-static const struct clk_hw *clk_mux_ddr01[] = { NULL };
-static const struct clk_hw *clk_mux_ddr23[] = { NULL };
-static const struct clk_hw *clk_mux_rp_cpu_normal[] = { NULL };
-static const struct clk_hw *clk_mux_axi_ddr[] = { NULL };
+/* Local parent IDs */
+#define clk_mux_ddr01			MUX_CLK_DDR01
+#define clk_mux_ddr23			MUX_CLK_DDR23
+#define clk_mux_rp_cpu_normal		MUX_CLK_RP_CPU_NORMAL
+#define clk_mux_axi_ddr			MUX_CLK_AXI_DDR
 
 static const struct sg2042_mux_clock sg2042_mux_clks[] = {
 	SG2042_MUX(MUX_CLK_DDR01, "clk_mux_ddr01", clk_mux_ddr01_p,
@@ -589,7 +593,7 @@ static const struct sg2042_mux_clock sg2042_mux_clks[] = {
 #define clk_div_gpio_db		(&sg2042_div_clks_level_2[21].hw)
 #define clk_div_top_axi_hsperi	(&sg2042_div_clks_level_2[22].hw)
 
-static struct sg2042_divider_clock sg2042_div_clks_level_2[] = {
+static const struct sg2042_divider_clock sg2042_div_clks_level_2[] = {
 	SG2042_DIV_HWS(DIV_CLK_FPLL_TOP_RP_CMN_DIV2,
 		       "clk_div_top_rp_cmn_div2", clk_mux_rp_cpu_normal,
 		       R_CLKDIVREG3, 16, 16, DEF_DIVFLAG, 2),
@@ -651,9 +655,9 @@ static struct sg2042_divider_clock sg2042_div_clks_level_2[] = {
 		      R_CLKDIVREG24, 16, 5, DEF_DIVFLAG, 4),
 };
 
-/* Gate clocks to be updated during probe/registration */
-static const struct clk_hw *clk_gate_rp_cpu_normal[] = { NULL };
-static const struct clk_hw *clk_gate_top_rp_cmn_div2[] = { NULL };
+/* Local parent IDs */
+#define clk_gate_rp_cpu_normal		GATE_CLK_RP_CPU_NORMAL
+#define clk_gate_top_rp_cmn_div2	GATE_CLK_TOP_RP_CMN_DIV2
 
 static const struct sg2042_gate_clock sg2042_gate_clks_level_2[] = {
 	SG2042_GATE_HWS(GATE_CLK_DDR01, "clk_gate_ddr01", clk_mux_ddr01,
@@ -803,17 +807,41 @@ static const struct sg2042_gate_clock sg2042_gate_clks_level_2[] = {
 
 static DEFINE_SPINLOCK(sg2042_clk_lock);
 
+/* Static parent_hws entries refer to divider templates. */
+static struct clk_hw *sg2042_div_hw(struct sg2042_clk_data *data, const struct clk_hw *hw)
+{
+	return data->onecell_data.hws[to_sg2042_clk_divider(hw)->id];
+}
+
 static int sg2042_clk_register_divs(struct device *dev,
 				    struct sg2042_clk_data *clk_data,
-				    struct sg2042_divider_clock div_clks[],
+				    const struct sg2042_divider_clock div_clks[],
 				    int num_div_clks)
 {
-	struct sg2042_divider_clock *div;
+	struct sg2042_divider_clock *divs, *div;
 	struct clk_hw *hw;
 	int i, ret = 0;
 
+	divs = devm_kmemdup_array(dev, div_clks, num_div_clks, sizeof(*div_clks), GFP_KERNEL);
+	if (!divs)
+		return -ENOMEM;
+
 	for (i = 0; i < num_div_clks; i++) {
-		div = &div_clks[i];
+		struct clk_init_data init = *div_clks[i].hw.init;
+		const struct clk_hw *parent;
+
+		div = &divs[i];
+		if (!init.parent_data) {
+			if (init.parent_hws)
+				parent = sg2042_div_hw(clk_data, init.parent_hws[0]);
+			else
+				parent = clk_data->onecell_data.hws[div->parent_id];
+			if (!parent)
+				return -EINVAL;
+			init.parent_hws = &parent;
+			init.num_parents = 1;
+		}
+		div->hw.init = &init;
 
 		if (div->div_flags & CLK_DIVIDER_HIWORD_MASK) {
 			if (div->width + div->shift > 16) {
@@ -829,7 +857,7 @@ static int sg2042_clk_register_divs(struct device *dev,
 		hw = &div->hw;
 		ret = devm_clk_hw_register(dev, hw);
 		if (ret) {
-			pr_err("failed to register clock %s\n", div->hw.init->name);
+			pr_err("failed to register clock %s\n", init.name);
 			break;
 		}
 
@@ -849,13 +877,22 @@ static int sg2042_clk_register_gates(struct device *dev,
 	int i, ret = 0;
 
 	for (i = 0; i < num_gate_clks; i++) {
+		const struct clk_hw *parent;
+
 		gate = &gate_clks[i];
+		if (gate->hw.init->parent_hws)
+			parent = sg2042_div_hw(clk_data, gate->hw.init->parent_hws[0]);
+		else
+			parent = clk_data->onecell_data.hws[gate->parent_id];
+		if (!parent)
+			return -EINVAL;
+
 		hw = __devm_clk_hw_register_gate
 			(dev,
 			 NULL,
 			 gate->hw.init->name,
 			 NULL,
-			 gate->hw.init->parent_hws[0],
+			 parent,
 			 NULL,
 			 gate->hw.init->flags,
 			 clk_data->iobase + gate->offset_enable,
@@ -869,16 +906,6 @@ static int sg2042_clk_register_gates(struct device *dev,
 		}
 
 		clk_data->onecell_data.hws[gate->id] = hw;
-
-		/* Updated some clocks which take the role of parent */
-		switch (gate->id) {
-		case GATE_CLK_RP_CPU_NORMAL:
-			*clk_gate_rp_cpu_normal = hw;
-			break;
-		case GATE_CLK_TOP_RP_CMN_DIV2:
-			*clk_gate_top_rp_cmn_div2 = hw;
-			break;
-		}
 	}
 
 	return ret;
@@ -911,34 +938,6 @@ static int sg2042_clk_register_gates_fw(struct device *dev,
 		}
 
 		clk_data->onecell_data.hws[gate->id] = hw;
-
-		/* Updated some clocks which take the role of parent */
-		switch (gate->id) {
-		case GATE_CLK_DDR01_DIV0:
-			*clk_gate_ddr01_div0 = hw;
-			break;
-		case GATE_CLK_DDR01_DIV1:
-			*clk_gate_ddr01_div1 = hw;
-			break;
-		case GATE_CLK_DDR23_DIV0:
-			*clk_gate_ddr23_div0 = hw;
-			break;
-		case GATE_CLK_DDR23_DIV1:
-			*clk_gate_ddr23_div1 = hw;
-			break;
-		case GATE_CLK_RP_CPU_NORMAL_DIV0:
-			*clk_gate_rp_cpu_normal_div0 = hw;
-			break;
-		case GATE_CLK_RP_CPU_NORMAL_DIV1:
-			*clk_gate_rp_cpu_normal_div1 = hw;
-			break;
-		case GATE_CLK_AXI_DDR_DIV0:
-			*clk_gate_axi_ddr_div0 = hw;
-			break;
-		case GATE_CLK_AXI_DDR_DIV1:
-			*clk_gate_axi_ddr_div1 = hw;
-			break;
-		}
 	}
 
 	return ret;
@@ -984,18 +983,27 @@ static int sg2042_clk_register_muxs(struct device *dev,
 	int i, ret = 0;
 
 	for (i = 0; i < num_mux_clks; i++) {
+		const struct clk_hw *parents[2];
 		unsigned long flags;
+		unsigned int j;
 
 		mux = &mux_clks[i];
+		if (mux->hw.init->num_parents != ARRAY_SIZE(parents))
+			return -EINVAL;
 		flags = mux->hw.init->flags;
+		for (j = 0; j < ARRAY_SIZE(parents); j++) {
+			parents[j] = sg2042_div_hw(clk_data, mux->hw.init->parent_hws[j]);
+			if (!parents[j])
+				return -EINVAL;
+		}
 
 		hw = __devm_clk_hw_register_mux
 			(dev,
 			 NULL,
 			 mux->hw.init->name,
-			 mux->hw.init->num_parents,
+			 ARRAY_SIZE(parents),
 			 NULL,
-			 mux->hw.init->parent_hws,
+			 parents,
 			 NULL,
 			 flags & ~CLK_MUX_READ_ONLY,
 			 clk_data->iobase + mux->offset_select,
@@ -1012,22 +1020,6 @@ static int sg2042_clk_register_muxs(struct device *dev,
 
 		clk_data->onecell_data.hws[mux->id] = hw;
 
-		/* Updated some clocks which takes the role of parent */
-		switch (mux->id) {
-		case MUX_CLK_DDR01:
-			*clk_mux_ddr01 = hw;
-			break;
-		case MUX_CLK_DDR23:
-			*clk_mux_ddr23 = hw;
-			break;
-		case MUX_CLK_RP_CPU_NORMAL:
-			*clk_mux_rp_cpu_normal = hw;
-			break;
-		case MUX_CLK_AXI_DDR:
-			*clk_mux_axi_ddr = hw;
-			break;
-		}
-
 		if (!(flags & CLK_MUX_READ_ONLY)) {
 			struct sg2042_mux_notifier *notifier;
 
@@ -1038,8 +1030,7 @@ static int sg2042_clk_register_muxs(struct device *dev,
 			/* Watch the divider so changing the mux parent stays independent. */
 			notifier->hw = hw;
 			notifier->nb.notifier_call = sg2042_mux_notifier_cb;
-			ret = devm_clk_notifier_register(dev, mux->hw.init->parent_hws[0]->clk,
-							 &notifier->nb);
+			ret = devm_clk_notifier_register(dev, parents[0]->clk, &notifier->nb);
 			if (ret) {
 				pr_err("failed to register clock notifier for %s\n",
 				       mux->hw.init->name);
diff --git a/drivers/clk/sophgo/clk-sg2042-pll.c b/drivers/clk/sophgo/clk-sg2042-pll.c
index 4f2eed02eb59fdb11e7dacf702b43a1cc0270110..9f4be81bb8cf98f96f24870305b90a361c233bab 100644
--- a/drivers/clk/sophgo/clk-sg2042-pll.c
+++ b/drivers/clk/sophgo/clk-sg2042-pll.c
@@ -114,7 +114,7 @@ static inline void sg2042_pll_enable(struct sg2042_pll_clock *pll, bool en)
 					      ((value >> pll->shift_status_lock) & 0x1),
 					      0,
 					      100000))
-			pr_warn("%s not locked\n", pll->hw.init->name);
+			pr_warn("%s not locked\n", clk_hw_get_name(&pll->hw));
 
 		/* wait pll updating */
 		if (readl_poll_timeout_atomic(pll->base + R_PLL_STAT,
@@ -122,7 +122,7 @@ static inline void sg2042_pll_enable(struct sg2042_pll_clock *pll, bool en)
 					      !((value >> pll->shift_status_updating) & 0x1),
 					      0,
 					      100000))
-			pr_warn("%s still updating\n", pll->hw.init->name);
+			pr_warn("%s still updating\n", clk_hw_get_name(&pll->hw));
 
 		/* enable pll */
 		value = readl(pll->base + R_PLL_CLKEN_CONTROL);
@@ -389,7 +389,7 @@ static int sg2042_clk_pll_set_rate(struct clk_hw *hw,
 
 	ret = sg2042_get_pll_ctl_setting(&pctrl_table, rate, parent_rate);
 	if (ret) {
-		pr_warn("%s: Can't find a proper pll setting\n", pll->hw.init->name);
+		pr_warn("%s: Can't find a proper pll setting\n", clk_hw_get_name(&pll->hw));
 		goto out;
 	}
 
@@ -452,7 +452,7 @@ static const struct clk_ops sg2042_clk_pll_ro_ops = {
 		.shift_enable = _shift,					\
 	}
 
-static struct sg2042_pll_clock sg2042_pll_clks[] = {
+static const struct sg2042_pll_clock sg2042_pll_clks[] = {
 	SG2042_PLL_FW(MPLL_CLK, "mpll_clock", "cgi_main", R_MPLL_CONTROL, 0),
 	SG2042_PLL_FW_RO(FPLL_CLK, "fpll_clock", "cgi_main", R_FPLL_CONTROL, 3),
 	SG2042_PLL_FW_RO(DPLL0_CLK, "dpll0_clock", "cgi_dpll0", R_DPLL0_CONTROL, 4),
@@ -463,15 +463,22 @@ static DEFINE_SPINLOCK(sg2042_clk_lock);
 
 static int sg2042_clk_register_plls(struct device *dev,
 				    struct sg2042_clk_data *clk_data,
-				    struct sg2042_pll_clock pll_clks[],
+				    const struct sg2042_pll_clock pll_clks[],
 				    int num_pll_clks)
 {
-	struct sg2042_pll_clock *pll;
+	struct sg2042_pll_clock *plls, *pll;
 	struct clk_hw *hw;
 	int i, ret = 0;
 
+	plls = devm_kmemdup_array(dev, pll_clks, num_pll_clks, sizeof(*pll_clks), GFP_KERNEL);
+	if (!plls)
+		return -ENOMEM;
+
 	for (i = 0; i < num_pll_clks; i++) {
-		pll = &pll_clks[i];
+		struct clk_init_data init = *pll_clks[i].hw.init;
+
+		pll = &plls[i];
+		pll->hw.init = &init;
 		/* assign these for ops usage during registration */
 		pll->base = clk_data->iobase;
 		pll->lock = &sg2042_clk_lock;
@@ -479,7 +486,7 @@ static int sg2042_clk_register_plls(struct device *dev,
 		hw = &pll->hw;
 		ret = devm_clk_hw_register(dev, hw);
 		if (ret) {
-			pr_err("failed to register clock %s\n", pll->hw.init->name);
+			pr_err("failed to register clock %s\n", init.name);
 			break;
 		}
 

-- 
2.47.3

