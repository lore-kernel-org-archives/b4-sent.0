From: Igor Velkov <iav@iav.lv>
Date: Thu, 17 Dec 2026 06:13:01 +0000
Subject: [PATCH] clk: meson: g12a: restore the CPU clocks after a firmware
 suspend
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261217-b4-g12a-cpu-clk-resume-v1-1-6a48319e3514@iav.lv>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/x3MTQqDMBBA4avIrDvgDCaCVyldpOM0HfypJEQK4
 t0NLr/FewdkTaYZhuaApLtl+60V9GhAvmGNijZWA7fsicnhu8NIHFC2gjJPmDSXRVHGTpzzFJh
 7qPGW9GP/e/x8necFuF7EbGgAAAA=
X-Change-ID: 20261215-b4-g12a-cpu-clk-resume-cd4c5561a227
To: Neil Armstrong <neil.armstrong@linaro.org>, 
 Jerome Brunet <jbrunet@baylibre.com>, Stephen Boyd <sboyd@kernel.org>, 
 Brian Masney <bmasney+clk@redhat.com>, Kevin Hilman <khilman@baylibre.com>, 
 Martin Blumenstingl <martin.blumenstingl@googlemail.com>
Cc: linux-amlogic@lists.infradead.org, linux-clk@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, linux-kernel@vger.kernel.org, 
 stable@vger.kernel.org, Igor Velkov <iav@iav.lv>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=openpgp-sha256; l=11792; i=iav@iav.lv;
 h=from:subject:message-id; bh=nEBJMxVOvU4gymRCz7kEtGcO2gOqy5FsOAEB0yfZ0jM=;
 b=owGbwMvMwCVmNH1q96v4SmbG02pJDNnKtQXv/6e1d5k+zRW5IaqSrLJ7QqrQ5E2L857r8/lof
 cw648LcUcrCIMbFICumyDLhkMatjCVX//p7mD+AmcPKBDKEgYtTACai9Y7hn8mCqRdZo4TuZYql
 FB/fbvLbuiTeYtEy5mNeIWoZh09X7GT4K7K3cFHd7sNWfRvyd9XofKthXGhw+6/67VM3D8S7pcd
 lMwIA
X-Developer-Key: i=iav@iav.lv; a=openpgp;
 fpr=90C228DA68A4D5FD4F4837E03297958BEA5F7903
X-Endpoint-Received: by B4 Relay for iav@iav.lv/default with auth_id=1060
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

After PSCI SYSTEM_SUSPEND the firmware leaves the CPU clocks in a state
CCF does not know about. On SM1 (ODROID-HC4) cpu_clk_dyn0_sel ends up
on the xtal (HHI_SYS_CPU_CLK_CNTL0 0x80000801 -> 0x80000800 across a
suspend entered at 2.1 GHz), and after a suspend entered at 1 GHz
sys_pll is disabled and in reset (HHI_SYS_PLL_CNTL0 0xd80104af ->
0x280104af). The 1 GHz OPP then runs from the 24 MHz xtal (a 3.46 s
busy loop takes 163.9 s), and the first switch above 1 GHz moves the
CPU to the stopped PLL and hangs: sys_pll_dco is CLK_IS_CRITICAL, so
CCF never calls its enable op again, and meson_clk_pll_set_rate() does
not start a disabled PLL.

Save the CPU clock and PLL control registers on suspend and restore
them after a firmware resume: both dyn channels and the dyn mux when
any of them differs, each channel while it is not selected; then, if
needed, the PLL with the CPU on the dyn path; then the final mux,
unless the PLL failed to lock. Before the first write and after each
mux write, the hook polls the read-only state bits (31, 30, 28 per the
S905X3 and S922X datasheets) for up to 1 ms; on timeout it warns and
waits 100 us more.

The cluster with the boot CPU is handled in syscore hooks, before the
secondary CPUs come up. The G12B A73 cluster is handled in the noirq
callbacks of the clock controller: its HHI_SYS_CPUB_CLK_CNTL reads 0
once its CPUs are offline, and after a firmware suspend the CPU_ON that
brings them back during resume sets 50 MHz and disables sys_pll, both
outside the syscore window. If the A73 cluster is offline at suspend,
0 is saved and still read at resume, so only its sys_pll is restored.

The hooks do nothing after a hibernation restore, which is not a
firmware resume. struct syscore is not available in 6.18 and older.

Fixes: ffae8475b90c ("clk: meson: g12a: add notifiers to handle cpu clock change")
Cc: stable@vger.kernel.org # 6.19.x
Signed-off-by: Igor Velkov <iav@iav.lv>
---
Tested on Armbian's 7.4-rc6 meson64 kernel; its patches do not touch
drivers/clk/meson, but add the 2016 and 2100 MHz OPPs on SM1.
 - HC4 (SM1): 20 suspend-to-RAM cycles, two entered at each OPP from
   1 to 2.1 GHz, each followed by an OPP switch.
 - N2 (G12B): 25 at 1 GHz followed by a switch to the top OPP; 16, two
   entered at each OPP, each followed by an OPP switch; 4 with the A73
   cluster offline, 3 of them followed by bringing it back and raising
   it to the top OPP.
After every resume the PLLs were locked and a busy loop ran at the
speed of the selected OPP. G12A is not tested.
---
 drivers/clk/meson/g12a.c | 199 ++++++++++++++++++++++++++++++++++++++++++++++-
 1 file changed, 197 insertions(+), 2 deletions(-)

diff --git a/drivers/clk/meson/g12a.c b/drivers/clk/meson/g12a.c
index beed610e4a82..0e3c01e96cec 100644
--- a/drivers/clk/meson/g12a.c
+++ b/drivers/clk/meson/g12a.c
@@ -12,10 +12,13 @@
 
 #include <linux/clk-provider.h>
 #include <linux/init.h>
+#include <linux/iopoll.h>
 #include <linux/of.h>
 #include <linux/platform_device.h>
 #include <linux/clk.h>
 #include <linux/module.h>
+#include <linux/suspend.h>
+#include <linux/syscore_ops.h>
 
 #include "clk-mpll.h"
 #include "clk-pll.h"
@@ -1755,9 +1758,13 @@ static struct g12a_cpu_clk_dyn_nb_data g12b_cpub_clk_dyn0_nb_data = {
 
 struct g12a_sys_pll_nb_data {
 	struct notifier_block nb;
+	struct syscore syscore;
 	struct clk_hw *sys_pll;
+	struct clk_hw *sys_pll_dco;
 	struct clk_hw *cpu_clk;
 	struct clk_hw *cpu_clk_dyn;
+	u32 saved_cpu_cntl;
+	u32 saved_pll_cntl;
 };
 
 static int g12a_sys_pll_notifier_cb(struct notifier_block *nb,
@@ -1820,8 +1827,187 @@ static int g12a_sys_pll_notifier_cb(struct notifier_block *nb,
 	}
 }
 
+/* Fields of the CPU clock control register, the same for both clusters */
+#define G12A_CPU_CLK_DYN0_EN	BIT(26)
+#define G12A_CPU_CLK_DYN0	(BIT(26) | GENMASK(9, 4) | GENMASK(2, 0))
+#define G12A_CPU_CLK_DYN1	(GENMASK(25, 20) | GENMASK(18, 16))
+#define G12A_CPU_CLK_DYN_SEL	BIT(10)
+#define G12A_CPU_CLK_SEL	BIT(11)
+#define G12A_CPU_CLK_MUXES	(G12A_CPU_CLK_SEL | G12A_CPU_CLK_DYN_SEL)
+/* Read-only: bits 31:30 report the inputs in use, bit 28 a switch in progress */
+#define G12A_CPU_CLK_STATE_SHIFT	20
+#define G12A_CPU_CLK_SWITCHING	BIT(28)
+
+static bool g12a_cpu_clk_switched(u32 val)
+{
+	return !(val & G12A_CPU_CLK_SWITCHING) &&
+	       (val >> G12A_CPU_CLK_STATE_SHIFT & G12A_CPU_CLK_MUXES) ==
+	       (val & G12A_CPU_CLK_MUXES);
+}
+
+/* Count the timeout in delays: syscore order does not guarantee timekeeping */
+static void g12a_cpu_clk_wait(struct regmap *map, unsigned int reg)
+{
+	unsigned int val = 0;
+	int ret, err;
+
+	ret = read_poll_timeout_atomic(regmap_read, err,
+				       err || g12a_cpu_clk_switched(val),
+				       1, 1000, false, map, reg, &val);
+	if (ret || err) {
+		pr_warn("cpu clock muxes report no switch: reg %#x = %#x\n", reg, val);
+		udelay(100);
+	}
+}
+
+static int g12a_cpu_clk_suspend(void *data)
+{
+	struct g12a_sys_pll_nb_data *nb_data = data;
+	struct clk_regmap *cpu = to_clk_regmap(nb_data->cpu_clk);
+	struct clk_regmap *pll = to_clk_regmap(nb_data->sys_pll);
+	int ret;
+
+	ret = regmap_read(cpu->map, clk_get_regmap_mux_data(cpu)->offset,
+			  &nb_data->saved_cpu_cntl);
+	if (ret)
+		return ret;
+
+	return regmap_read(pll->map, clk_get_regmap_div_data(pll)->offset,
+			   &nb_data->saved_pll_cntl);
+}
+
+static void g12a_cpu_clk_dyn_restore(struct regmap *map, unsigned int reg,
+				     u32 mask, u32 val)
+{
+	/* Set the dyn enable bit first, as meson_clk_cpu_dyndiv_ops does */
+	regmap_set_bits(map, reg, mask & G12A_CPU_CLK_DYN0_EN);
+	regmap_update_bits(map, reg, mask, val);
+}
+
+static void g12a_cpu_clk_resume(void *data)
+{
+	struct g12a_sys_pll_nb_data *nb_data = data;
+	struct clk_regmap *cpu = to_clk_regmap(nb_data->cpu_clk);
+	struct clk_regmap *dco = to_clk_regmap(nb_data->sys_pll_dco);
+	struct clk_regmap_div_data *od =
+		clk_get_regmap_div_data(to_clk_regmap(nb_data->sys_pll));
+	struct meson_clk_pll_data *pll = dco->data;
+	unsigned int reg = clk_get_regmap_mux_data(cpu)->offset;
+	u32 pll_mask = SETPMASK(pll->m.width, pll->m.shift) |
+		       SETPMASK(pll->n.width, pll->n.shift) |
+		       clk_div_mask(od->width) << od->shift;
+	u32 saved = nb_data->saved_cpu_cntl;
+	u32 idle = G12A_CPU_CLK_DYN1, busy = G12A_CPU_CLK_DYN0;
+	unsigned int val;
+
+	/* Only the suspend firmware reprograms the CPU clocks */
+	if (!pm_resume_via_firmware())
+		return;
+
+	g12a_cpu_clk_wait(cpu->map, reg);
+	regmap_read(cpu->map, reg, &val);
+	if (val & G12A_CPU_CLK_DYN_SEL)
+		swap(idle, busy);
+
+	/* Reprogram a dyn channel only while cpu_clk_dyn does not select it */
+	if ((val ^ saved) & (idle | busy | G12A_CPU_CLK_DYN_SEL)) {
+		g12a_cpu_clk_dyn_restore(cpu->map, reg, idle, saved);
+		regmap_update_bits(cpu->map, reg, G12A_CPU_CLK_DYN_SEL, ~val);
+		g12a_cpu_clk_wait(cpu->map, reg);
+
+		g12a_cpu_clk_dyn_restore(cpu->map, reg, busy, saved);
+		regmap_update_bits(cpu->map, reg, G12A_CPU_CLK_DYN_SEL, saved);
+		g12a_cpu_clk_wait(cpu->map, reg);
+	}
+
+	regmap_read(dco->map, od->offset, &val);
+	if ((val ^ nb_data->saved_pll_cntl) & pll_mask ||
+	    !clk_hw_is_enabled(&dco->hw)) {
+		/* The CPU runs from the dyn path until the PLL locks */
+		regmap_clear_bits(cpu->map, reg, G12A_CPU_CLK_SEL);
+		g12a_cpu_clk_wait(cpu->map, reg);
+
+		meson_clk_pll_ops.disable(&dco->hw);
+		regmap_update_bits(dco->map, od->offset, pll_mask,
+				   nb_data->saved_pll_cntl);
+		if (meson_clk_pll_ops.enable(&dco->hw)) {
+			pr_err("%s: no lock after resume, CPU left on %s\n",
+			       clk_hw_get_name(&dco->hw),
+			       clk_hw_get_name(nb_data->cpu_clk_dyn));
+			return;
+		}
+	}
+
+	regmap_update_bits(cpu->map, reg, G12A_CPU_CLK_SEL, saved);
+	g12a_cpu_clk_wait(cpu->map, reg);
+}
+
+static const struct syscore_ops g12a_cpu_clk_syscore_ops = {
+	.suspend = g12a_cpu_clk_suspend,
+	.resume = g12a_cpu_clk_resume,
+};
+
+static void g12a_cpu_clk_unregister_syscore(void *data)
+{
+	unregister_syscore(data);
+}
+
+static int g12a_cpu_clk_register_syscore(struct device *dev,
+					 struct g12a_sys_pll_nb_data *nb_data)
+{
+	nb_data->syscore.ops = &g12a_cpu_clk_syscore_ops;
+	nb_data->syscore.data = nb_data;
+	register_syscore(&nb_data->syscore);
+
+	return devm_add_action_or_reset(dev, g12a_cpu_clk_unregister_syscore,
+					&nb_data->syscore);
+}
+
+/*
+ * The firmware stops the clock of a cluster without the boot CPU when its
+ * CPUs go offline, before the syscore hooks run, and programs its own one
+ * when they come back, after them. Handle that cluster while its CPUs run.
+ */
+static struct g12a_sys_pll_nb_data *g12a_cpu_clk_noirq_nb_data;
+
+static int g12a_clkc_suspend_noirq(struct device *dev)
+{
+	if (!g12a_cpu_clk_noirq_nb_data)
+		return 0;
+
+	return g12a_cpu_clk_suspend(g12a_cpu_clk_noirq_nb_data);
+}
+
+static int g12a_clkc_resume_noirq(struct device *dev)
+{
+	if (g12a_cpu_clk_noirq_nb_data)
+		g12a_cpu_clk_resume(g12a_cpu_clk_noirq_nb_data);
+
+	return 0;
+}
+
+static const struct dev_pm_ops g12a_clkc_pm_ops = {
+	.suspend_noirq = g12a_clkc_suspend_noirq,
+	.resume_noirq = g12a_clkc_resume_noirq,
+};
+
+static void g12a_cpu_clk_unregister_noirq(void *data)
+{
+	g12a_cpu_clk_noirq_nb_data = NULL;
+}
+
+static int g12a_cpu_clk_register_noirq(struct device *dev,
+				       struct g12a_sys_pll_nb_data *nb_data)
+{
+	g12a_cpu_clk_noirq_nb_data = nb_data;
+
+	return devm_add_action_or_reset(dev, g12a_cpu_clk_unregister_noirq,
+					NULL);
+}
+
 static struct g12a_sys_pll_nb_data g12a_sys_pll_nb_data = {
 	.sys_pll = &g12a_sys_pll.hw,
+	.sys_pll_dco = &g12a_sys_pll_dco.hw,
 	.cpu_clk = &g12a_cpu_clk.hw,
 	.cpu_clk_dyn = &g12a_cpu_clk_dyn.hw,
 	.nb.notifier_call = g12a_sys_pll_notifier_cb,
@@ -1830,6 +2016,7 @@ static struct g12a_sys_pll_nb_data g12a_sys_pll_nb_data = {
 /* G12B first CPU cluster uses sys1_pll */
 static struct g12a_sys_pll_nb_data g12b_cpu_clk_sys1_pll_nb_data = {
 	.sys_pll = &g12b_sys1_pll.hw,
+	.sys_pll_dco = &g12b_sys1_pll_dco.hw,
 	.cpu_clk = &g12b_cpu_clk.hw,
 	.cpu_clk_dyn = &g12a_cpu_clk_dyn.hw,
 	.nb.notifier_call = g12a_sys_pll_notifier_cb,
@@ -1838,6 +2025,7 @@ static struct g12a_sys_pll_nb_data g12b_cpu_clk_sys1_pll_nb_data = {
 /* G12B second CPU cluster uses sys_pll */
 static struct g12a_sys_pll_nb_data g12b_cpub_clk_sys_pll_nb_data = {
 	.sys_pll = &g12a_sys_pll.hw,
+	.sys_pll_dco = &g12a_sys_pll_dco.hw,
 	.cpu_clk = &g12b_cpub_clk.hw,
 	.cpu_clk_dyn = &g12b_cpub_clk_dyn.hw,
 	.nb.notifier_call = g12a_sys_pll_notifier_cb,
@@ -5348,7 +5536,13 @@ static int g12b_dvfs_setup(struct platform_device *pdev)
 		return ret;
 	}
 
-	return 0;
+	ret = g12a_cpu_clk_register_syscore(dev,
+					    &g12b_cpu_clk_sys1_pll_nb_data);
+	if (ret)
+		return ret;
+
+	return g12a_cpu_clk_register_noirq(dev,
+					   &g12b_cpub_clk_sys_pll_nb_data);
 }
 
 static int g12a_dvfs_setup(struct platform_device *pdev)
@@ -5380,7 +5574,7 @@ static int g12a_dvfs_setup(struct platform_device *pdev)
 		return ret;
 	}
 
-	return 0;
+	return g12a_cpu_clk_register_syscore(dev, &g12a_sys_pll_nb_data);
 }
 
 struct g12a_clkc_data {
@@ -5465,6 +5659,7 @@ static struct platform_driver g12a_clkc_driver = {
 	.driver		= {
 		.name	= "g12a-clkc",
 		.of_match_table = g12a_clkc_match_table,
+		.pm	= pm_sleep_ptr(&g12a_clkc_pm_ops),
 	},
 };
 module_platform_driver(g12a_clkc_driver);

---
base-commit: a4b9f7723cd96be08908ebf3928efe5c3a835884
change-id: 20261215-b4-g12a-cpu-clk-resume-cd4c5561a227

Best regards,
-- 
Igor Velkov <iav@iav.lv>

