From: Jiang Tianyou <jiangtianyou189@gmail.com>
Date: Sat, 26 Dec 2026 11:49:53 +0000
Subject: [PATCH v2 2/2] mfd: exynos-lpass: Add Exynos7420 support
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261226-mfd-exynos-lpass-exynos7420-v2-2-88eb74fe39b1@gmail.com>
References: <20261226-mfd-exynos-lpass-exynos7420-v2-0-88eb74fe39b1@gmail.com>
In-Reply-To: <20261226-mfd-exynos-lpass-exynos7420-v2-0-88eb74fe39b1@gmail.com>
To: peter.griffin@linaro.org, s.nawrocki@samsung.com, conor+dt@kernel.org, 
 robh@kernel.org, lee@kernel.org, krzk+dt@kernel.org
Cc: devicetree@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 alim.akhtar@samsung.com, linux-samsung-soc@vger.kernel.org, 
 linux-kernel@vger.kernel.org, mfd@lists.linux.dev
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798285791; l=7524;
 i=jiangtianyou189@gmail.com; s=default; h=from:subject:message-id;
 bh=URpdSgmLzYHJjheJl51FYYYvCphMfDKXG5IJc9j6WSI=;
 b=hjDW3Q1MNNO4RnhV/xdQ++qMswlpoK+xbkvZI9MLSJWJPBjAAZwsbFvLt/c2KIaTQ91A2wsuZ
 SWMitXHFjTCANumeXS4Kc7RjXwZUKHTY+QMYClHU2iO+I/4qooSysHN
X-Developer-Key: i=jiangtianyou189@gmail.com; a=ed25519;
 pk=4uLehdKTyYvyZDq7e33C2k5cY7Jo95krjI//yU5NOKo=
X-Endpoint-Received: by B4 Relay for jiangtianyou189@gmail.com/default with auth_id=1914
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Use the Exynos7420 LPASS sequence from Samsung's universal7420 audio
driver (sound/soc/samsung/lpass.c:634-641, 685). Hardware VERSION
register 0x00370100 was observed on Exynos7420 silicon; vendor lpass.c
maps the compatible to the LPASS_VER_370210 software enum at lines
1209-1210 without reading a version register. Keep sramc enabled while
LPASS is active and enable dmac only around the LPASS_DMA_SW_RESET
pulse, immediately releasing it afterward so ADMA can clock-gate
independently. Release memory before I2S and DMA and leave UART alone.
Route SlimBus and PCM to the CPU and only SFR to the audio core,
matching vendor intr_ca5_mask 0x01 and intr_cpu_mask 0x5f
(sound/soc/samsung/lpass.c:120-123, 1111-1117). Keep the existing
Exynos5433 masks and reset order.

Set match data explicitly on both OF match entries, avoid touching
LPASS registers when a clock fails to enable, unwind failed probe
before enumerating children, and propagate errors on runtime resume.

Signed-off-by: Jiang Tianyou <jiangtianyou189@gmail.com>
---
 drivers/mfd/exynos-lpass.c | 163 ++++++++++++++++++++++++++++++++++-----------
 1 file changed, 125 insertions(+), 38 deletions(-)

diff --git a/drivers/mfd/exynos-lpass.c b/drivers/mfd/exynos-lpass.c
index 646bdb8..81c325c 100644
--- a/drivers/mfd/exynos-lpass.c
+++ b/drivers/mfd/exynos-lpass.c
@@ -13,4 +13,7 @@
 
+#include <linux/array_size.h>
 #include <linux/clk.h>
 #include <linux/delay.h>
+#include <linux/dev_printk.h>
+#include <linux/err.h>
 #include <linux/io.h>
@@ -21,2 +24,3 @@
 #include <linux/pm_runtime.h>
+#include <linux/property.h>
 #include <linux/regmap.h>
@@ -50,39 +54,47 @@
 
-struct exynos_lpass {
-	/* pointer to the LPASS TOP regmap */
-	struct regmap *top;
-	struct clk *sfr0_clk;
+struct exynos_lpass_data {
+	const char *clk_name;
+	const char *dma_reset_clk_name;
+	u32 intr_ca5_mask;
+	u32 intr_cpu_mask;
+	u32 resets[4];
 };
 
-static void exynos_lpass_core_sw_reset(struct exynos_lpass *lpass, int mask)
-{
-	unsigned int val = 0;
-
-	regmap_read(lpass->top, SFR_LPASS_CORE_SW_RESET, &val);
-
-	val &= ~mask;
-	regmap_write(lpass->top, SFR_LPASS_CORE_SW_RESET, val);
+static const struct exynos_lpass_data exynos5433_lpass_data = {
+	.clk_name = "sfr0_ctrl",
+	.intr_ca5_mask = LPASS_INTR_SFR | LPASS_INTR_DMA | LPASS_INTR_I2S,
+	.intr_cpu_mask = LPASS_INTR_SFR | LPASS_INTR_DMA | LPASS_INTR_I2S |
+			 LPASS_INTR_UART,
+	.resets = { LPASS_I2S_SW_RESET, LPASS_DMA_SW_RESET, LPASS_MEM_SW_RESET,
+		    LPASS_UART_SW_RESET },
+};
 
-	usleep_range(100, 150);
+static const struct exynos_lpass_data exynos7420_lpass_data = {
+	.clk_name = "sramc",
+	.dma_reset_clk_name = "dmac",
+	.intr_ca5_mask = LPASS_INTR_SFR,
+	.intr_cpu_mask = LPASS_INTR_SFR | LPASS_INTR_DMA | LPASS_INTR_I2S |
+			 LPASS_INTR_PCM | LPASS_INTR_SLIMBUS | LPASS_INTR_UART,
+	/* Release SRAM before the DMA controller can access it. */
+	.resets = { LPASS_MEM_SW_RESET, LPASS_I2S_SW_RESET, LPASS_DMA_SW_RESET },
+};
 
-	val |= mask;
-	regmap_write(lpass->top, SFR_LPASS_CORE_SW_RESET, val);
-}
+struct exynos_lpass {
+	struct regmap *top;
+	struct clk *clk;
+	struct clk *dma_reset_clk;
+	const struct exynos_lpass_data *data;
+};
 
-static void exynos_lpass_enable(struct exynos_lpass *lpass)
+static int exynos_lpass_core_sw_reset(struct exynos_lpass *lpass, u32 mask)
 {
-	clk_prepare_enable(lpass->sfr0_clk);
+	int ret;
 
-	/* Unmask SFR, DMA and I2S interrupt */
-	regmap_write(lpass->top, SFR_LPASS_INTR_CA5_MASK,
-		     LPASS_INTR_SFR | LPASS_INTR_DMA | LPASS_INTR_I2S);
+	ret = regmap_clear_bits(lpass->top, SFR_LPASS_CORE_SW_RESET, mask);
+	if (ret)
+		return ret;
 
-	regmap_write(lpass->top, SFR_LPASS_INTR_CPU_MASK,
-		     LPASS_INTR_SFR | LPASS_INTR_DMA | LPASS_INTR_I2S |
-		     LPASS_INTR_UART);
+	usleep_range(100, 150);
 
-	exynos_lpass_core_sw_reset(lpass, LPASS_I2S_SW_RESET);
-	exynos_lpass_core_sw_reset(lpass, LPASS_DMA_SW_RESET);
-	exynos_lpass_core_sw_reset(lpass, LPASS_MEM_SW_RESET);
-	exynos_lpass_core_sw_reset(lpass, LPASS_UART_SW_RESET);
+	return regmap_set_bits(lpass->top, SFR_LPASS_CORE_SW_RESET, mask);
 }
@@ -95,3 +107,51 @@ static void exynos_lpass_disable(struct exynos_lpass *lpass)
 
-	clk_disable_unprepare(lpass->sfr0_clk);
+	clk_disable_unprepare(lpass->clk);
+}
+
+static int exynos_lpass_enable(struct exynos_lpass *lpass)
+{
+	const struct exynos_lpass_data *data = lpass->data;
+	unsigned int i;
+	int ret;
+
+	ret = clk_prepare_enable(lpass->clk);
+	if (ret)
+		return ret;
+
+	ret = regmap_write(lpass->top, SFR_LPASS_INTR_CA5_MASK,
+			   data->intr_ca5_mask);
+	if (ret)
+		goto err_disable;
+
+	ret = regmap_write(lpass->top, SFR_LPASS_INTR_CPU_MASK,
+			   data->intr_cpu_mask);
+	if (ret)
+		goto err_disable;
+
+	for (i = 0; i < ARRAY_SIZE(data->resets) && data->resets[i]; i++) {
+		bool wrap_dmac = lpass->dma_reset_clk &&
+				 (data->resets[i] & LPASS_DMA_SW_RESET);
+
+		/*
+		 * Tighten Samsung's universal7420 lpass.c (which wraps
+		 * MEM/I2S/DMA resets): enable dmac only around the DMA
+		 * software reset pulse, then release it immediately.
+		 */
+		if (wrap_dmac) {
+			ret = clk_prepare_enable(lpass->dma_reset_clk);
+			if (ret)
+				goto err_disable;
+		}
+		ret = exynos_lpass_core_sw_reset(lpass, data->resets[i]);
+		if (wrap_dmac)
+			clk_disable_unprepare(lpass->dma_reset_clk);
+		if (ret)
+			goto err_disable;
+	}
+
+	return 0;
+
+err_disable:
+	exynos_lpass_disable(lpass);
+	return ret;
 }
@@ -126,2 +186,6 @@ static int exynos_lpass_probe(struct platform_device *pdev)
 
+	lpass->data = device_get_match_data(dev);
+	if (!lpass->data)
+		return -EINVAL;
+
 	base_top = devm_platform_ioremap_resource(pdev, 0);
@@ -130,5 +194,16 @@ static int exynos_lpass_probe(struct platform_device *pdev)
 
-	lpass->sfr0_clk = devm_clk_get(dev, "sfr0_ctrl");
-	if (IS_ERR(lpass->sfr0_clk))
-		return PTR_ERR(lpass->sfr0_clk);
+	lpass->clk = devm_clk_get(dev, lpass->data->clk_name);
+	if (IS_ERR(lpass->clk))
+		return dev_err_probe(dev, PTR_ERR(lpass->clk),
+				     "Failed to get LPASS clock %s\n",
+				     lpass->data->clk_name);
+
+	if (lpass->data->dma_reset_clk_name) {
+		lpass->dma_reset_clk = devm_clk_get(dev,
+						    lpass->data->dma_reset_clk_name);
+		if (IS_ERR(lpass->dma_reset_clk))
+			return dev_err_probe(dev, PTR_ERR(lpass->dma_reset_clk),
+					     "Failed to get LPASS clock %s\n",
+					     lpass->data->dma_reset_clk_name);
+	}
 
@@ -142,5 +217,12 @@ static int exynos_lpass_probe(struct platform_device *pdev)
 	platform_set_drvdata(pdev, lpass);
-	pm_runtime_set_active(dev);
+	ret = exynos_lpass_enable(lpass);
+	if (ret)
+		return ret;
+
+	ret = pm_runtime_set_active(dev);
+	if (ret) {
+		exynos_lpass_disable(lpass);
+		return ret;
+	}
 	pm_runtime_enable(dev);
-	exynos_lpass_enable(lpass);
 
@@ -166,5 +248,3 @@ static int __maybe_unused exynos_lpass_resume(struct device *dev)
 
-	exynos_lpass_enable(lpass);
-
-	return 0;
+	return exynos_lpass_enable(lpass);
 }
@@ -178,3 +258,10 @@ static const struct dev_pm_ops lpass_pm_ops = {
 static const struct of_device_id exynos_lpass_of_match[] = {
-	{ .compatible = "samsung,exynos5433-lpass" },
+	{
+		.compatible = "samsung,exynos7420-lpass",
+		.data = &exynos7420_lpass_data,
+	},
+	{
+		.compatible = "samsung,exynos5433-lpass",
+		.data = &exynos5433_lpass_data,
+	},
 	{ },

-- 
2.98.0

