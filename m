From: Long Zhao <longzhao@ambarella.com>
Date: Thu, 31 Dec 2026 16:48:29 +0800
Subject: [PATCH 2/3] pinctrl: ambarella: add SDIO IOMUX support for CV75
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261231-b4-cv75-mmc-pinctrl-v1-2-0584847679f4@ambarella.com>
References: <20261231-b4-cv75-mmc-pinctrl-v1-0-0584847679f4@ambarella.com>
In-Reply-To: <20261231-b4-cv75-mmc-pinctrl-v1-0-0584847679f4@ambarella.com>
To: Linus Walleij <linusw@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: linux-gpio@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, soc@lists.linux.dev, 
 Long Zhao <longzhao@ambarella.com>, Long Zhao <zl020895@163.com>, 
 linux-kernel@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798706916; l=7048;
 i=longzhao@ambarella.com; s=20260730; h=from:subject:message-id;
 bh=f85ig168R0C2fGsB8uZLna2ZQ0t49VPVhBUbIAPhTIQ=;
 b=8AaCJt0Ti7+p29UZMi/oBfF8NmLvpqffwUBP6reSuDDq0yisjuE7PZp8g7IR6dgwwC65oTIfN
 vhZOgFKkOtLCkyoHDsNgeSLO/3CsYrT5LDeKm+iXH4Cg8PUbRhE5JzS
X-Developer-Key: i=longzhao@ambarella.com; a=ed25519;
 pk=/xGhPTOX0/eYsyTWzyjjgAIW1Z/YD+IlnOnvcdRozow=
X-Endpoint-Received: by B4 Relay for longzhao@ambarella.com/20260730 with auth_id=903
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

CV75 routes the SD/MMC pins through a dedicated SDIO IOMUX block
instead of the main IOMUX block. The layout is the same three
bit-planes per bank plus a commit register, but the block is
write-only, so its content cannot be read back.

Keep a shadow of the block and update it on every mux change. Pins
that fall into an SDIO IOMUX range are written there, everything else
still goes to the main block, and the commit register of whichever
block was touched is pulsed.

Signed-off-by: Long Zhao <longzhao@ambarella.com>
---
 drivers/pinctrl/pinctrl-ambarella-cv75.c |  6 +++
 drivers/pinctrl/pinctrl-ambarella.c      | 88 +++++++++++++++++++++++++++-----
 drivers/pinctrl/pinctrl-ambarella.h      |  7 +++
 3 files changed, 87 insertions(+), 14 deletions(-)

diff --git a/drivers/pinctrl/pinctrl-ambarella-cv75.c b/drivers/pinctrl/pinctrl-ambarella-cv75.c
index eb25fd94ece8..44c9af2b06ad 100644
--- a/drivers/pinctrl/pinctrl-ambarella-cv75.c
+++ b/drivers/pinctrl/pinctrl-ambarella-cv75.c
@@ -561,6 +561,10 @@ static const struct pinfunction cv75_pin_functions[] = {
 	CV75_FUNCTION(hsync1),
 };
 
+static const struct amb_pin_range cv75_sdio_iomux_ranges[] = {
+	{ .start = 0, .end = 17 },
+};
+
 const struct amb_pinctrl_data ambarella_cv75_pinctrl_data = {
 	.groups = cv75_pin_groups,
 	.functions = cv75_pin_functions,
@@ -568,6 +572,8 @@ const struct amb_pinctrl_data ambarella_cv75_pinctrl_data = {
 	.nfunctions = ARRAY_SIZE(cv75_pin_functions),
 	.nr_banks = 3,
 	.npins = 96,
+	.sdio_iomux_ranges = cv75_sdio_iomux_ranges,
+	.sdio_iomux_nranges = ARRAY_SIZE(cv75_sdio_iomux_ranges),
 	.ds0 = {
 		0x314, 0x320, 0x32c,
 	},
diff --git a/drivers/pinctrl/pinctrl-ambarella.c b/drivers/pinctrl/pinctrl-ambarella.c
index 75d3cc2c6fdf..3c3dc483633a 100644
--- a/drivers/pinctrl/pinctrl-ambarella.c
+++ b/drivers/pinctrl/pinctrl-ambarella.c
@@ -41,6 +41,8 @@
 struct amb_pinctrl {
 	struct pinctrl_desc desc;
 	void __iomem *iomux_base;
+	void __iomem *sdio_iomux_base;
+	u32 sdio_iomux_shadow[AMBA_MAX_BANKS][3];
 	struct regmap *ds_regmap;
 	struct regmap *pull_regmap;
 	const struct amb_pinctrl_data *data;
@@ -60,25 +62,68 @@ static const struct pinctrl_ops amb_pctrl_ops = {
 	.dt_free_map		= pinconf_generic_dt_free_map,
 };
 
-static void amb_iomux_commit(struct amb_pinctrl *ipc)
+static void amb_iomux_commit(void __iomem *base)
 {
-	writel(0x1, ipc->iomux_base + IOMUX_CTRL_SET);
-	writel(0x0, ipc->iomux_base + IOMUX_CTRL_SET);
+	writel(0x1, base + IOMUX_CTRL_SET);
+	writel(0x0, base + IOMUX_CTRL_SET);
 }
 
-static void amb_pinmux_set_altfunc(struct amb_pinctrl *ipc, u32 bank,
-				   u32 offset, u32 altfunc)
+static bool amb_sdio_iomux_pin(const struct amb_pinctrl *ipc, unsigned int pin)
 {
+	const struct amb_pinctrl_data *data = ipc->data;
+
+	if (!ipc->sdio_iomux_base)
+		return false;
+
+	for (unsigned int i = 0; i < data->sdio_iomux_nranges; i++) {
+		const struct amb_pin_range *range = &data->sdio_iomux_ranges[i];
+
+		if (pin >= range->start && pin <= range->end)
+			return true;
+	}
+
+	return false;
+}
+
+/*
+ * Returns true when the pin lives in the SDIO IOMUX block, so the caller
+ * knows which block to commit.
+ */
+static bool amb_pinmux_set_altfunc(struct amb_pinctrl *ipc, unsigned int pin,
+				   u32 altfunc)
+{
+	unsigned int bank = PINID_TO_BANK(pin);
+	unsigned int offset = PINID_TO_OFFSET(pin);
+	void __iomem *base;
+	bool sdio;
+
 	if (bank >= ipc->data->nr_banks)
-		return;
+		return false;
+
+	sdio = amb_sdio_iomux_pin(ipc, pin);
+	base = sdio ? ipc->sdio_iomux_base : ipc->iomux_base;
 
 	for (unsigned int i = 0; i < 3; i++) {
 		unsigned long data;
 
-		data = readl_relaxed(ipc->iomux_base + IOMUX_REG(bank, i));
+		/*
+		 * The SDIO IOMUX block is write-only, so its content is
+		 * tracked in a shadow. The main block can be read back.
+		 */
+		if (sdio)
+			data = ipc->sdio_iomux_shadow[bank][i];
+		else
+			data = readl_relaxed(base + IOMUX_REG(bank, i));
+
 		__assign_bit(offset, &data, altfunc & BIT(i));
-		writel_relaxed(data, ipc->iomux_base + IOMUX_REG(bank, i));
+
+		if (sdio)
+			ipc->sdio_iomux_shadow[bank][i] = (u32)data;
+
+		writel_relaxed(data, base + IOMUX_REG(bank, i));
 	}
+
+	return sdio;
 }
 
 static int amb_pinmux_set_mux(struct pinctrl_dev *pctldev,
@@ -86,8 +131,10 @@ static int amb_pinmux_set_mux(struct pinctrl_dev *pctldev,
 {
 	struct amb_pinctrl *ipc = pinctrl_dev_get_drvdata(pctldev);
 	struct group_desc *grp;
-	const u8 *alts;
+	bool need_main = false;
+	bool need_sdio = false;
 	unsigned long flags;
+	const u8 *alts;
 
 	(void)selector;
 
@@ -101,10 +148,15 @@ static int amb_pinmux_set_mux(struct pinctrl_dev *pctldev,
 	for (unsigned int i = 0; i < grp->grp.npins; i++) {
 		unsigned int pin = grp->grp.pins[i];
 
-		amb_pinmux_set_altfunc(ipc, PINID_TO_BANK(pin),
-				       PINID_TO_OFFSET(pin), alts[i]);
+		if (amb_pinmux_set_altfunc(ipc, pin, alts[i]))
+			need_sdio = true;
+		else
+			need_main = true;
 	}
-	amb_iomux_commit(ipc);
+	if (need_main)
+		amb_iomux_commit(ipc->iomux_base);
+	if (need_sdio)
+		amb_iomux_commit(ipc->sdio_iomux_base);
 	spin_unlock_irqrestore(&ipc->lock, flags);
 
 	return 0;
@@ -124,8 +176,10 @@ static int amb_pinmux_gpio_request_enable(struct pinctrl_dev *pctldev,
 		return -EINVAL;
 
 	spin_lock_irqsave(&ipc->lock, flags);
-	amb_pinmux_set_altfunc(ipc, PINID_TO_BANK(pin), PINID_TO_OFFSET(pin), 0);
-	amb_iomux_commit(ipc);
+	if (amb_pinmux_set_altfunc(ipc, pin, 0))
+		amb_iomux_commit(ipc->sdio_iomux_base);
+	else
+		amb_iomux_commit(ipc->iomux_base);
 	spin_unlock_irqrestore(&ipc->lock, flags);
 
 	return 0;
@@ -481,6 +535,12 @@ static int amb_pinctrl_probe(struct platform_device *pdev)
 	if (IS_ERR(ipc->iomux_base))
 		return PTR_ERR(ipc->iomux_base);
 
+	if (platform_get_resource(pdev, IORESOURCE_MEM, 1)) {
+		ipc->sdio_iomux_base = devm_platform_ioremap_resource(pdev, 1);
+		if (IS_ERR(ipc->sdio_iomux_base))
+			return PTR_ERR(ipc->sdio_iomux_base);
+	}
+
 	ipc->ds_regmap = syscon_regmap_lookup_by_phandle(dev_of_node(dev),
 					"ambarella,drive-strength-syscon");
 	if (IS_ERR(ipc->ds_regmap))
diff --git a/drivers/pinctrl/pinctrl-ambarella.h b/drivers/pinctrl/pinctrl-ambarella.h
index 37e9c420662c..893255cbd9f4 100644
--- a/drivers/pinctrl/pinctrl-ambarella.h
+++ b/drivers/pinctrl/pinctrl-ambarella.h
@@ -20,13 +20,20 @@ struct amb_pinmux_group {
 	const u8 *alts;
 };
 
+struct amb_pin_range {
+	unsigned int start;
+	unsigned int end;
+};
+
 struct amb_pinctrl_data {
 	const struct amb_pinmux_group *groups;
 	const struct pinfunction *functions;
+	const struct amb_pin_range *sdio_iomux_ranges;
 	unsigned int ngroups;
 	unsigned int nfunctions;
 	unsigned int nr_banks;
 	unsigned int npins;
+	unsigned int sdio_iomux_nranges;
 	unsigned int ds0[AMBA_MAX_BANKS];
 	unsigned int ds1[AMBA_MAX_BANKS];
 	unsigned int ds2[AMBA_MAX_BANKS];

-- 
2.34.1

