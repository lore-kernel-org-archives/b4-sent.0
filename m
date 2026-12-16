From: Han Gao <gaohan@iscas.ac.cn>
Date: Wed, 16 Dec 2026 20:45:39 +0800
Subject: [PATCH 06/12] clk: sophgo: sg2042: Use a register lock for each
 controller
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261216-sg2042-pisces-v1-6-f0466c2bda53@iscas.ac.cn>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797425350; l=5969;
 i=gaohan@iscas.ac.cn; s=20261021; h=from:subject:message-id;
 bh=L52gu7yaPPUgZ+rDE2AzX6wMaejmABXfCmGc8Eb2sJE=;
 b=EoJrKnvwXz7fiSTDkIengNyn2LKggyAiXxK0hWFJ6dDm74X1zoCJxM1KCiooT4nHkNViflwcs
 b6c8sFXbvkvC+ICP2HFSEyw2wKCtsFmlvtv5Fe3x6g8o/LXiTHBy6kG
X-Developer-Key: i=gaohan@iscas.ac.cn; a=ed25519;
 pk=J8WHEK3filS86QaCaIHDGafqhxKyQ4K7+vFgRirTIiY=
X-Endpoint-Received: by B4 Relay for gaohan@iscas.ac.cn/20261021 with auth_id=1262
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A dual-socket SG2042 system has a PLL controller, a clock generator and
an RP gate controller in each socket. The instances of a driver share
one static spinlock, although they program different registers.

Give each controller its own lock for its registers.

Signed-off-by: Han Gao <gaohan@iscas.ac.cn>
---
 drivers/clk/sophgo/clk-sg2042-clkgen.c | 11 +++++------
 drivers/clk/sophgo/clk-sg2042-pll.c    |  5 ++---
 drivers/clk/sophgo/clk-sg2042-rpgate.c |  5 ++---
 drivers/clk/sophgo/clk-sg2042.h        |  3 +++
 4 files changed, 12 insertions(+), 12 deletions(-)

diff --git a/drivers/clk/sophgo/clk-sg2042-clkgen.c b/drivers/clk/sophgo/clk-sg2042-clkgen.c
index 31bb65274e701aa38c19f9d6ae78bd73e39a227b..f87294fb2b4245eb64bc7d82ecdba81c2286b2cc 100644
--- a/drivers/clk/sophgo/clk-sg2042-clkgen.c
+++ b/drivers/clk/sophgo/clk-sg2042-clkgen.c
@@ -805,8 +805,6 @@ static const struct sg2042_gate_clock sg2042_gate_clks_level_2[] = {
 		       R_CLKENREG1, 12),
 };
 
-static DEFINE_SPINLOCK(sg2042_clk_lock);
-
 /* Static parent_hws entries refer to divider templates. */
 static struct clk_hw *sg2042_div_hw(struct sg2042_clk_data *data, const struct clk_hw *hw)
 {
@@ -852,7 +850,7 @@ static int sg2042_clk_register_divs(struct device *dev,
 		}
 
 		div->reg = clk_data->iobase + div->offset_ctrl;
-		div->lock = &sg2042_clk_lock;
+		div->lock = &clk_data->lock;
 
 		hw = &div->hw;
 		ret = devm_clk_hw_register(dev, hw);
@@ -898,7 +896,7 @@ static int sg2042_clk_register_gates(struct device *dev,
 			 clk_data->iobase + gate->offset_enable,
 			 gate->bit_idx,
 			 0,
-			 &sg2042_clk_lock);
+			 &clk_data->lock);
 		if (IS_ERR(hw)) {
 			pr_err("failed to register clock %s\n", gate->hw.init->name);
 			ret = PTR_ERR(hw);
@@ -930,7 +928,7 @@ static int sg2042_clk_register_gates_fw(struct device *dev,
 			 clk_data->iobase + gate->offset_enable,
 			 gate->bit_idx,
 			 0,
-			 &sg2042_clk_lock);
+			 &clk_data->lock);
 		if (IS_ERR(hw)) {
 			pr_err("failed to register clock %s\n", gate->hw.init->name);
 			ret = PTR_ERR(hw);
@@ -1011,7 +1009,7 @@ static int sg2042_clk_register_muxs(struct device *dev,
 			 BIT(mux->width) - 1,
 			 flags & CLK_MUX_READ_ONLY,
 			 sg2042_mux_table,
-			 &sg2042_clk_lock);
+			 &clk_data->lock);
 		if (IS_ERR(hw)) {
 			pr_err("failed to register clock %s\n", mux->hw.init->name);
 			ret = PTR_ERR(hw);
@@ -1057,6 +1055,7 @@ static int sg2042_init_clkdata(struct platform_device *pdev,
 	if (WARN_ON(IS_ERR(clk_data->iobase)))
 		return PTR_ERR(clk_data->iobase);
 
+	spin_lock_init(&clk_data->lock);
 	clk_data->onecell_data.num = num_clks;
 
 	*pp_clk_data = clk_data;
diff --git a/drivers/clk/sophgo/clk-sg2042-pll.c b/drivers/clk/sophgo/clk-sg2042-pll.c
index 9f4be81bb8cf98f96f24870305b90a361c233bab..774dda1bbed6bc201d554f596609f8925c1ccf7d 100644
--- a/drivers/clk/sophgo/clk-sg2042-pll.c
+++ b/drivers/clk/sophgo/clk-sg2042-pll.c
@@ -459,8 +459,6 @@ static const struct sg2042_pll_clock sg2042_pll_clks[] = {
 	SG2042_PLL_FW_RO(DPLL1_CLK, "dpll1_clock", "cgi_dpll1", R_DPLL1_CONTROL, 5),
 };
 
-static DEFINE_SPINLOCK(sg2042_clk_lock);
-
 static int sg2042_clk_register_plls(struct device *dev,
 				    struct sg2042_clk_data *clk_data,
 				    const struct sg2042_pll_clock pll_clks[],
@@ -481,7 +479,7 @@ static int sg2042_clk_register_plls(struct device *dev,
 		pll->hw.init = &init;
 		/* assign these for ops usage during registration */
 		pll->base = clk_data->iobase;
-		pll->lock = &sg2042_clk_lock;
+		pll->lock = &clk_data->lock;
 
 		hw = &pll->hw;
 		ret = devm_clk_hw_register(dev, hw);
@@ -511,6 +509,7 @@ static int sg2042_init_clkdata(struct platform_device *pdev,
 	if (WARN_ON(IS_ERR(clk_data->iobase)))
 		return PTR_ERR(clk_data->iobase);
 
+	spin_lock_init(&clk_data->lock);
 	clk_data->onecell_data.num = num_clks;
 
 	*pp_clk_data = clk_data;
diff --git a/drivers/clk/sophgo/clk-sg2042-rpgate.c b/drivers/clk/sophgo/clk-sg2042-rpgate.c
index 639fb3b4627dc47925f85ffe96d0b68a76519076..fb86f86bd67e27d55922003bdd62ebd10f3464d3 100644
--- a/drivers/clk/sophgo/clk-sg2042-rpgate.c
+++ b/drivers/clk/sophgo/clk-sg2042-rpgate.c
@@ -187,8 +187,6 @@ static const struct sg2042_rpgate_clock sg2042_gate_rp[] = {
 		       CLK_IS_CRITICAL, R_MP15_CONTROL_REG, 0),
 };
 
-static DEFINE_SPINLOCK(sg2042_clk_lock);
-
 static int sg2042_clk_register_rpgates(struct device *dev,
 				       struct sg2042_clk_data *clk_data,
 				       const struct sg2042_rpgate_clock gate_clks[],
@@ -208,7 +206,7 @@ static int sg2042_clk_register_rpgates(struct device *dev,
 			 clk_data->iobase + gate->offset_enable,
 			 gate->bit_idx,
 			 0,
-			 &sg2042_clk_lock);
+			 &clk_data->lock);
 		if (IS_ERR(hw)) {
 			pr_err("failed to register clock %s\n", gate->hw.init->name);
 			ret = PTR_ERR(hw);
@@ -236,6 +234,7 @@ static int sg2042_init_clkdata(struct platform_device *pdev,
 	if (WARN_ON(IS_ERR(clk_data->iobase)))
 		return PTR_ERR(clk_data->iobase);
 
+	spin_lock_init(&clk_data->lock);
 	clk_data->onecell_data.num = num_clks;
 
 	*pp_clk_data = clk_data;
diff --git a/drivers/clk/sophgo/clk-sg2042.h b/drivers/clk/sophgo/clk-sg2042.h
index f13fed399c6eb72b699195ae314d03f74def8059..ed06beb6f7b72b1b9303af390ead7015537155fa 100644
--- a/drivers/clk/sophgo/clk-sg2042.h
+++ b/drivers/clk/sophgo/clk-sg2042.h
@@ -3,15 +3,18 @@
 #define _CLK_SOPHGO_SG2042_H_
 
 #include <linux/io.h>
+#include <linux/spinlock.h>
 #include <linux/clk-provider.h>
 
 /**
  * struct sg2042_clk_data - Common data of clock-controller
  * @iobase: base address of clock-controller
+ * @lock: protects the registers of the controller
  * @onecell_data: used for adding providers.
  */
 struct sg2042_clk_data {
 	void __iomem *iobase;
+	spinlock_t lock;	/* protects the controller registers */
 	struct clk_hw_onecell_data onecell_data;
 };
 

-- 
2.47.3

