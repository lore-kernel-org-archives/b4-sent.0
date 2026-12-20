From: Jiang Tianyou <jiangtianyou189@gmail.com>
Date: Sun, 20 Dec 2026 09:05:26 +0000
Subject: [PATCH 2/2] mfd: exynos-lpass: Add Exynos7420 support
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261220-mfd-exynos-lpass-exynos7420-v1-2-76a3c0d303cf@gmail.com>
References: <20261220-mfd-exynos-lpass-exynos7420-v1-0-76a3c0d303cf@gmail.com>
In-Reply-To: <20261220-mfd-exynos-lpass-exynos7420-v1-0-76a3c0d303cf@gmail.com>
To: robh@kernel.org, peter.griffin@linaro.org, lee@kernel.org, 
 krzk+dt@kernel.org, s.nawrocki@samsung.com, conor+dt@kernel.org
Cc: mfd@lists.linux.dev, linux-samsung-soc@vger.kernel.org, 
 alim.akhtar@samsung.com, linux-arm-kernel@lists.infradead.org, 
 linux-kernel@vger.kernel.org, devicetree@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797757525; l=6123;
 i=jiangtianyou189@gmail.com; s=default; h=from:subject:message-id;
 bh=C/zVFzcThLIKgfMEE29eZ1VvXOyh4ZW8cS7laoLcjy0=;
 b=iQAGLM683euRSyr7ujxonDsXiTcM+xgU37exJvVD7vxbGrbfOQqCPqYyfQGs9CFfZ6I/rLwK+
 qVWag7IcNLvAV1wZ7bSYICX3vmvvKImEfQmeQ63Ae7SvLlR6/UEFxGS
X-Developer-Key: i=jiangtianyou189@gmail.com; a=ed25519;
 pk=4uLehdKTyYvyZDq7e33C2k5cY7Jo95krjI//yU5NOKo=
X-Endpoint-Received: by B4 Relay for jiangtianyou189@gmail.com/default with auth_id=1914
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Use the Exynos7420 LPASS v3.70.210 sequence from the Samsung
universal7420 audio driver. Enable DMAC and SRAMC, release memory before
I2S and DMA and leave UART alone. Route SlimBus and PCM to the CPU and
only SFR to the audio core. Keep the existing Exynos5433 masks and reset
order.

Acquire each set of clocks as a group. Do not touch LPASS registers if a
clock fails to start. Unwind failed initialization before enumerating
children and propagate errors on runtime resume. The Exynos7 AUD
provider supplies ACLK_ADMA and ACLK_SRAMC.

Signed-off-by: Jiang Tianyou <jiangtianyou189@gmail.com>
---
 drivers/mfd/exynos-lpass.c | 132 ++++++++++++++++++++++++++++++++-------------
 1 file changed, 95 insertions(+), 37 deletions(-)

diff --git a/drivers/mfd/exynos-lpass.c b/drivers/mfd/exynos-lpass.c
index 646bdb8..d8f80d1 100644
--- a/drivers/mfd/exynos-lpass.c
+++ b/drivers/mfd/exynos-lpass.c
@@ -50,39 +50,47 @@
 
-struct exynos_lpass {
-	/* pointer to the LPASS TOP regmap */
-	struct regmap *top;
-	struct clk *sfr0_clk;
+struct exynos_lpass_data {
+	const char *clk_names[2];
+	unsigned int num_clks;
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
+	.clk_names = { "sfr0_ctrl" },
+	.num_clks = 1,
+	.intr_ca5_mask = LPASS_INTR_SFR | LPASS_INTR_DMA | LPASS_INTR_I2S,
+	.intr_cpu_mask = LPASS_INTR_SFR | LPASS_INTR_DMA | LPASS_INTR_I2S |
+			 LPASS_INTR_UART,
+	.resets = { LPASS_I2S_SW_RESET, LPASS_DMA_SW_RESET, LPASS_MEM_SW_RESET,
+		    LPASS_UART_SW_RESET },
+};
 
-	usleep_range(100, 150);
+static const struct exynos_lpass_data exynos7420_lpass_data = {
+	.clk_names = { "dmac", "sramc" },
+	.num_clks = 2,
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
+	struct clk_bulk_data clks[2];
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
@@ -95,3 +103,36 @@ static void exynos_lpass_disable(struct exynos_lpass *lpass)
 
-	clk_disable_unprepare(lpass->sfr0_clk);
+	clk_bulk_disable_unprepare(lpass->data->num_clks, lpass->clks);
+}
+
+static int exynos_lpass_enable(struct exynos_lpass *lpass)
+{
+	const struct exynos_lpass_data *data = lpass->data;
+	unsigned int i;
+	int ret;
+
+	ret = clk_bulk_prepare_enable(data->num_clks, lpass->clks);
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
+		ret = exynos_lpass_core_sw_reset(lpass, data->resets[i]);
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
@@ -120,2 +161,3 @@ static int exynos_lpass_probe(struct platform_device *pdev)
 	void __iomem *base_top;
+	unsigned int i;
 	int ret;
@@ -126,2 +168,6 @@ static int exynos_lpass_probe(struct platform_device *pdev)
 
+	lpass->data = of_device_get_match_data(dev);
+	if (!lpass->data)
+		lpass->data = &exynos5433_lpass_data;
+
 	base_top = devm_platform_ioremap_resource(pdev, 0);
@@ -130,5 +176,8 @@ static int exynos_lpass_probe(struct platform_device *pdev)
 
-	lpass->sfr0_clk = devm_clk_get(dev, "sfr0_ctrl");
-	if (IS_ERR(lpass->sfr0_clk))
-		return PTR_ERR(lpass->sfr0_clk);
+	for (i = 0; i < lpass->data->num_clks; i++)
+		lpass->clks[i].id = lpass->data->clk_names[i];
+
+	ret = devm_clk_bulk_get(dev, lpass->data->num_clks, lpass->clks);
+	if (ret)
+		return dev_err_probe(dev, ret, "Failed to get LPASS clocks\n");
 
@@ -142,5 +191,12 @@ static int exynos_lpass_probe(struct platform_device *pdev)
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
 
@@ -166,5 +222,3 @@ static int __maybe_unused exynos_lpass_resume(struct device *dev)
 
-	exynos_lpass_enable(lpass);
-
-	return 0;
+	return exynos_lpass_enable(lpass);
 }
@@ -178,2 +232,6 @@ static const struct dev_pm_ops lpass_pm_ops = {
 static const struct of_device_id exynos_lpass_of_match[] = {
+	{
+		.compatible = "samsung,exynos7420-lpass",
+		.data = &exynos7420_lpass_data,
+	},
 	{ .compatible = "samsung,exynos5433-lpass" },

-- 
2.56.1

