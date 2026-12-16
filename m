From: Han Gao <gaohan@iscas.ac.cn>
Date: Wed, 16 Dec 2026 20:45:40 +0800
Subject: [PATCH 07/12] clk: sophgo: sg2042: Prefix the clock names of the
 second socket
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261216-sg2042-pisces-v1-7-f0466c2bda53@iscas.ac.cn>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797425350; l=7319;
 i=gaohan@iscas.ac.cn; s=20261021; h=from:subject:message-id;
 bh=PMqH1nv2CYDY4pdAepTzmAbAewMRQ3hZ2UTwpC9DuAQ=;
 b=HfDEkypTGABxXpE2jXaKgMMiUwHHViFCi1uP6f2fJcOZZTBdSZ/QjRKvK52xi5rXqD88uJ9++
 qf+gwolJwtlBXCer+PVovwZ9kdKSYoczYwMO52DaY++NzRnlif53+Ur
X-Developer-Key: i=gaohan@iscas.ac.cn; a=ed25519;
 pk=J8WHEK3filS86QaCaIHDGafqhxKyQ4K7+vFgRirTIiY=
X-Endpoint-Received: by B4 Relay for gaohan@iscas.ac.cn/20261021 with auth_id=1262
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A dual-socket SG2042 system has a PLL controller, a clock generator and
an RP gate controller in each socket. Clock names must be unique, so
the controllers of the second socket cannot register the same names.

An SG2042 system has at most two sockets, and the registers of the
second socket are in the upper half of the 40-bit physical address
space. Prefix the clock names of controllers at these addresses with
"s1-". The clock names of the first socket do not change.

Signed-off-by: Han Gao <gaohan@iscas.ac.cn>
---
 drivers/clk/sophgo/clk-sg2042-clkgen.c | 12 ++++++++----
 drivers/clk/sophgo/clk-sg2042-pll.c    |  6 +++++-
 drivers/clk/sophgo/clk-sg2042-rpgate.c |  7 +++++--
 drivers/clk/sophgo/clk-sg2042.h        | 26 +++++++++++++++++++++++++-
 4 files changed, 43 insertions(+), 8 deletions(-)

diff --git a/drivers/clk/sophgo/clk-sg2042-clkgen.c b/drivers/clk/sophgo/clk-sg2042-clkgen.c
index f87294fb2b4245eb64bc7d82ecdba81c2286b2cc..b63afd6236f41ccb742082fb544e9c977c7b3535 100644
--- a/drivers/clk/sophgo/clk-sg2042-clkgen.c
+++ b/drivers/clk/sophgo/clk-sg2042-clkgen.c
@@ -829,6 +829,7 @@ static int sg2042_clk_register_divs(struct device *dev,
 		const struct clk_hw *parent;
 
 		div = &divs[i];
+		init.name = sg2042_clk_name(dev, clk_data, init.name);
 		if (!init.parent_data) {
 			if (init.parent_hws)
 				parent = sg2042_div_hw(clk_data, init.parent_hws[0]);
@@ -888,7 +889,7 @@ static int sg2042_clk_register_gates(struct device *dev,
 		hw = __devm_clk_hw_register_gate
 			(dev,
 			 NULL,
-			 gate->hw.init->name,
+			 sg2042_clk_name(dev, clk_data, gate->hw.init->name),
 			 NULL,
 			 parent,
 			 NULL,
@@ -922,7 +923,7 @@ static int sg2042_clk_register_gates_fw(struct device *dev,
 		gate = &gate_clks[i];
 		hw = devm_clk_hw_register_gate_parent_data
 			(dev,
-			 gate->hw.init->name,
+			 sg2042_clk_name(dev, clk_data, gate->hw.init->name),
 			 gate->hw.init->parent_data,
 			 gate->hw.init->flags,
 			 clk_data->iobase + gate->offset_enable,
@@ -998,7 +999,7 @@ static int sg2042_clk_register_muxs(struct device *dev,
 		hw = __devm_clk_hw_register_mux
 			(dev,
 			 NULL,
-			 mux->hw.init->name,
+			 sg2042_clk_name(dev, clk_data, mux->hw.init->name),
 			 ARRAY_SIZE(parents),
 			 NULL,
 			 parents,
@@ -1045,16 +1046,19 @@ static int sg2042_init_clkdata(struct platform_device *pdev,
 			       struct sg2042_clk_data **pp_clk_data)
 {
 	struct sg2042_clk_data *clk_data = NULL;
+	struct resource *res;
 
 	clk_data = devm_kzalloc_flex(&pdev->dev, *clk_data, onecell_data.hws,
 				     num_clks);
 	if (!clk_data)
 		return -ENOMEM;
 
-	clk_data->iobase = devm_platform_ioremap_resource(pdev, 0);
+	clk_data->iobase = devm_platform_get_and_ioremap_resource(pdev, 0, &res);
 	if (WARN_ON(IS_ERR(clk_data->iobase)))
 		return PTR_ERR(clk_data->iobase);
 
+	clk_data->socket1 = res->start & SG2042_SOCKET1_BASE;
+
 	spin_lock_init(&clk_data->lock);
 	clk_data->onecell_data.num = num_clks;
 
diff --git a/drivers/clk/sophgo/clk-sg2042-pll.c b/drivers/clk/sophgo/clk-sg2042-pll.c
index 774dda1bbed6bc201d554f596609f8925c1ccf7d..c269dcf68bf7d6238e8ce031a5ef6378f12d86b0 100644
--- a/drivers/clk/sophgo/clk-sg2042-pll.c
+++ b/drivers/clk/sophgo/clk-sg2042-pll.c
@@ -475,6 +475,7 @@ static int sg2042_clk_register_plls(struct device *dev,
 	for (i = 0; i < num_pll_clks; i++) {
 		struct clk_init_data init = *pll_clks[i].hw.init;
 
+		init.name = sg2042_clk_name(dev, clk_data, init.name);
 		pll = &plls[i];
 		pll->hw.init = &init;
 		/* assign these for ops usage during registration */
@@ -499,16 +500,19 @@ static int sg2042_init_clkdata(struct platform_device *pdev,
 			       struct sg2042_clk_data **pp_clk_data)
 {
 	struct sg2042_clk_data *clk_data;
+	struct resource *res;
 
 	clk_data = devm_kzalloc_flex(&pdev->dev, *clk_data, onecell_data.hws,
 				     num_clks);
 	if (!clk_data)
 		return -ENOMEM;
 
-	clk_data->iobase = devm_platform_ioremap_resource(pdev, 0);
+	clk_data->iobase = devm_platform_get_and_ioremap_resource(pdev, 0, &res);
 	if (WARN_ON(IS_ERR(clk_data->iobase)))
 		return PTR_ERR(clk_data->iobase);
 
+	clk_data->socket1 = res->start & SG2042_SOCKET1_BASE;
+
 	spin_lock_init(&clk_data->lock);
 	clk_data->onecell_data.num = num_clks;
 
diff --git a/drivers/clk/sophgo/clk-sg2042-rpgate.c b/drivers/clk/sophgo/clk-sg2042-rpgate.c
index fb86f86bd67e27d55922003bdd62ebd10f3464d3..4d08c9b2d63d396aa60b3753534d228065c568a5 100644
--- a/drivers/clk/sophgo/clk-sg2042-rpgate.c
+++ b/drivers/clk/sophgo/clk-sg2042-rpgate.c
@@ -200,7 +200,7 @@ static int sg2042_clk_register_rpgates(struct device *dev,
 		gate = &gate_clks[i];
 		hw = devm_clk_hw_register_gate_parent_data
 			(dev,
-			 gate->hw.init->name,
+			 sg2042_clk_name(dev, clk_data, gate->hw.init->name),
 			 gate->hw.init->parent_data,
 			 gate->hw.init->flags,
 			 clk_data->iobase + gate->offset_enable,
@@ -224,16 +224,19 @@ static int sg2042_init_clkdata(struct platform_device *pdev,
 			       struct sg2042_clk_data **pp_clk_data)
 {
 	struct sg2042_clk_data *clk_data;
+	struct resource *res;
 
 	clk_data = devm_kzalloc_flex(&pdev->dev, *clk_data, onecell_data.hws,
 				     num_clks);
 	if (!clk_data)
 		return -ENOMEM;
 
-	clk_data->iobase = devm_platform_ioremap_resource(pdev, 0);
+	clk_data->iobase = devm_platform_get_and_ioremap_resource(pdev, 0, &res);
 	if (WARN_ON(IS_ERR(clk_data->iobase)))
 		return PTR_ERR(clk_data->iobase);
 
+	clk_data->socket1 = res->start & SG2042_SOCKET1_BASE;
+
 	spin_lock_init(&clk_data->lock);
 	clk_data->onecell_data.num = num_clks;
 
diff --git a/drivers/clk/sophgo/clk-sg2042.h b/drivers/clk/sophgo/clk-sg2042.h
index ed06beb6f7b72b1b9303af390ead7015537155fa..b77467a0a7f6c70e063735f7c83bd1be6525a235 100644
--- a/drivers/clk/sophgo/clk-sg2042.h
+++ b/drivers/clk/sophgo/clk-sg2042.h
@@ -2,20 +2,44 @@
 #ifndef _CLK_SOPHGO_SG2042_H_
 #define _CLK_SOPHGO_SG2042_H_
 
+#include <linux/bits.h>
+#include <linux/clk-provider.h>
+#include <linux/device.h>
 #include <linux/io.h>
 #include <linux/spinlock.h>
-#include <linux/clk-provider.h>
+
+/*
+ * An SG2042 system has at most two sockets. The registers of the second
+ * socket are in the upper half of the 40-bit physical address space.
+ */
+#define SG2042_SOCKET1_BASE	BIT_ULL(39)
 
 /**
  * struct sg2042_clk_data - Common data of clock-controller
  * @iobase: base address of clock-controller
+ * @socket1: the controller belongs to the second socket
  * @lock: protects the registers of the controller
  * @onecell_data: used for adding providers.
  */
 struct sg2042_clk_data {
 	void __iomem *iobase;
+	bool socket1;
 	spinlock_t lock;	/* protects the controller registers */
 	struct clk_hw_onecell_data onecell_data;
 };
 
+/*
+ * Clock names must be unique, so prefix the names of the second socket.
+ * If the allocation fails, the NULL name makes the registration fail.
+ */
+static inline const char *sg2042_clk_name(struct device *dev,
+					  const struct sg2042_clk_data *data,
+					  const char *name)
+{
+	if (!data->socket1)
+		return name;
+
+	return devm_kasprintf(dev, GFP_KERNEL, "s1-%s", name);
+}
+
 #endif /* _CLK_SOPHGO_SG2042_H_ */

-- 
2.47.3

