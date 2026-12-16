From: Han Gao <gaohan@iscas.ac.cn>
Date: Wed, 16 Dec 2026 20:45:36 +0800
Subject: [PATCH 03/12] clocksource/drivers/sg2042: Add the SG2042 shared
 timer driver
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261216-sg2042-pisces-v1-3-f0466c2bda53@iscas.ac.cn>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797425350; l=5205;
 i=gaohan@iscas.ac.cn; s=20261021; h=from:subject:message-id;
 bh=pw2rGHp0h/lkjY9K0YEeNMMzq+HAP4OZAh6u6yCEi8g=;
 b=E3emuEbFKVdxgWo9icjbPkb9JfobWhyQETTeCRztifkONt5ROItTGY+vPwnevQbGPQc43iMt2
 jp49BFz8t3CCvmrYPy0RXeSUQ0fTo0ajLKyvJU39z8XCdmC+qB5Syqt
X-Developer-Key: i=gaohan@iscas.ac.cn; a=ed25519;
 pk=J8WHEK3filS86QaCaIHDGafqhxKyQ4K7+vFgRirTIiY=
X-Endpoint-Received: by B4 Relay for gaohan@iscas.ac.cn/20261021 with auth_id=1262
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Each socket on a dual-socket SG2042 system has its own ACLINT MTIMER.
Register the shared DesignWare APB timer as a clocksource and as
sched_clock. Give it a higher rating than the RISC-V timer so both
sockets use the same counter for timekeeping.

The APB clocksource has no vDSO clock mode. High-resolution
clock_gettime() calls fall back to a system call. Coarse clocks
remain available through the vDSO.

Signed-off-by: Han Gao <gaohan@iscas.ac.cn>
---
 drivers/clocksource/Kconfig        | 12 +++++
 drivers/clocksource/Makefile       |  1 +
 drivers/clocksource/timer-sg2042.c | 93 ++++++++++++++++++++++++++++++++++++++
 3 files changed, 106 insertions(+)

diff --git a/drivers/clocksource/Kconfig b/drivers/clocksource/Kconfig
index da83483296d5a0aacb9b857b0cb02626f0e1bd0b..cb921f0b3318ce0fde076e55d8ce1a89f569202b 100644
--- a/drivers/clocksource/Kconfig
+++ b/drivers/clocksource/Kconfig
@@ -73,6 +73,18 @@ config DW_APB_TIMER_OF
 	select DW_APB_TIMER
 	select TIMER_OF
 
+config SG2042_TIMER
+	bool "Sophgo SG2042 shared timer" if COMPILE_TEST
+	depends on (ARCH_SOPHGO && RISCV) || COMPILE_TEST
+	depends on OF && COMMON_CLK && HAS_IOMEM
+	select DW_APB_TIMER
+	default ARCH_SOPHGO && RISCV
+	help
+	  Use the DesignWare APB timer of the Sophgo SG2042 as clocksource
+	  and sched_clock. On a dual-socket SG2042 system, the harts of both
+	  sockets then use one counter for timekeeping, instead of the
+	  MTIMER of each socket.
+
 config ECONET_EN751221_TIMER
 	bool "EcoNet EN751221 High Precision Timer" if COMPILE_TEST
 	depends on HAS_IOMEM
diff --git a/drivers/clocksource/Makefile b/drivers/clocksource/Makefile
index 464ec6690ab6630437656495b4928f6e050c36d9..85c291634dc77a43302eca28d3235bd3fc65d614 100644
--- a/drivers/clocksource/Makefile
+++ b/drivers/clocksource/Makefile
@@ -22,6 +22,7 @@ obj-$(CONFIG_OMAP_DM_TIMER)	+= timer-ti-dm.o
 obj-$(CONFIG_OMAP_DM_SYSTIMER)	+= timer-ti-dm-systimer.o
 obj-$(CONFIG_DW_APB_TIMER)	+= dw_apb_timer.o
 obj-$(CONFIG_DW_APB_TIMER_OF)	+= dw_apb_timer_of.o
+obj-$(CONFIG_SG2042_TIMER)	+= timer-sg2042.o
 obj-$(CONFIG_FTTMR010_TIMER)	+= timer-fttmr010.o
 obj-$(CONFIG_IXP4XX_TIMER)	+= timer-ixp4xx.o
 obj-$(CONFIG_ROCKCHIP_TIMER)      += timer-rockchip.o
diff --git a/drivers/clocksource/timer-sg2042.c b/drivers/clocksource/timer-sg2042.c
new file mode 100644
index 0000000000000000000000000000000000000000..8a3324916761fd99537601c62c56176c3fcb7942
--- /dev/null
+++ b/drivers/clocksource/timer-sg2042.c
@@ -0,0 +1,93 @@
+// SPDX-License-Identifier: GPL-2.0-only
+/*
+ * Sophgo SG2042 shared timer
+ *
+ * On a dual-socket SG2042 system, each socket has its own CLINT timer that
+ * provides the TIME counter of its harts. The SoC also has a DesignWare APB
+ * timer that all harts of both sockets read at the same address. Use it as
+ * the clocksource and sched_clock, so that timekeeping uses one counter.
+ */
+
+#include <linux/clk.h>
+#include <linux/clocksource.h>
+#include <linux/dw_apb_timer.h>
+#include <linux/io.h>
+#include <linux/mod_devicetable.h>
+#include <linux/platform_device.h>
+#include <linux/sched_clock.h>
+#include <linux/slab.h>
+
+/* Higher than the rating of the RISC-V timer clocksource */
+#define SG2042_TIMER_RATING	450
+
+#define SG2042_TIMER_CURRENT_VALUE	0x04
+
+static void __iomem *sg2042_timer_base;
+
+/* The counter counts down. */
+static u64 notrace sg2042_timer_sched_clock(void)
+{
+	return ~readl_relaxed(sg2042_timer_base + SG2042_TIMER_CURRENT_VALUE);
+}
+
+static int sg2042_timer_probe(struct platform_device *pdev)
+{
+	struct device *dev = &pdev->dev;
+	struct dw_apb_clocksource *cs;
+	void __iomem *base;
+	unsigned long rate;
+	struct clk *clk;
+	int ret;
+
+	base = devm_platform_ioremap_resource(pdev, 0);
+	if (IS_ERR(base))
+		return PTR_ERR(base);
+
+	clk = devm_clk_get_enabled(dev, "pclk");
+	if (IS_ERR(clk))
+		return dev_err_probe(dev, PTR_ERR(clk), "failed to enable the APB clock\n");
+
+	clk = devm_clk_get_enabled(dev, "timer");
+	if (IS_ERR(clk))
+		return dev_err_probe(dev, PTR_ERR(clk), "failed to enable the timer clock\n");
+
+	ret = devm_clk_rate_exclusive_get(dev, clk);
+	if (ret)
+		return dev_err_probe(dev, ret, "failed to lock the timer clock rate\n");
+
+	rate = clk_get_rate(clk);
+	if (!rate)
+		return dev_err_probe(dev, -EINVAL, "the timer clock has no rate\n");
+
+	cs = dw_apb_clocksource_init(SG2042_TIMER_RATING, "sg2042-timer", base, rate);
+	if (!cs)
+		return -ENOMEM;
+
+	dw_apb_clocksource_start(cs);
+
+	ret = clocksource_register_hz(&cs->cs, rate);
+	if (ret) {
+		kfree(cs);
+		return ret;
+	}
+
+	sg2042_timer_base = base;
+	sched_clock_register(sg2042_timer_sched_clock, 32, rate);
+
+	return 0;
+}
+
+static const struct of_device_id sg2042_timer_of_match[] = {
+	{ .compatible = "sophgo,sg2042-timer" },
+	{ }
+};
+
+static struct platform_driver sg2042_timer_driver = {
+	.probe = sg2042_timer_probe,
+	.driver = {
+		.name = "sg2042-timer",
+		.of_match_table = sg2042_timer_of_match,
+		.suppress_bind_attrs = true,
+	},
+};
+builtin_platform_driver(sg2042_timer_driver);

-- 
2.47.3

