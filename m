From: Cunhao Lu <1579567540@qq.com>
Date: Sun, 20 Dec 2026 03:45:11 +0000
Subject: [PATCH v2 2/2] gpio: rockchip: Add RK3572 support
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261220-add-board-ok3572-c-gpio-2-v2-2-7a10394f32d8@qq.com>
References: <20261220-add-board-ok3572-c-gpio-2-v2-0-7a10394f32d8@qq.com>
In-Reply-To: <20261220-add-board-ok3572-c-gpio-2-v2-0-7a10394f32d8@qq.com>
To: Bartosz Golaszewski <brgl@kernel.org>, 
 Linus Walleij <linusw@kernel.org>, Heiko Stuebner <heiko@sntech.de>
Cc: Ye Zhang <ye.zhang@rock-chips.com>, linux-gpio@vger.kernel.org, 
 linux-rockchip@lists.infradead.org, linux-arm-kernel@lists.infradead.org, 
 Cunhao Lu <1579567540@qq.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797738406; l=3463;
 i=1579567540@qq.com; s=20261015; h=from:subject:message-id;
 bh=0a4ZfOFuc27dksw8aP/v9w2ORKiJg1o2HPACjOi+J04=;
 b=+IQkKkhNC6tlHvAWnvi2cHnd916kQzFevqKbp9YHq4tGHN/ru+oysgjdjKqp9AucfcrPTfiQ5
 FRxVeDZs4TDCdICBum0l6y23rwHmIDl2h/3xIVEcyPYmtQfLsar0RaU
X-Developer-Key: i=1579567540@qq.com; a=ed25519;
 pk=sUTWrzlIwT4C7ctjNfVZAzzg0G7QUn2XxRGpYsw4RtM=
X-Endpoint-Received: by B4 Relay for 1579567540@qq.com/20261015 with auth_id=1177
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

RK3572 uses GPIO V2.7, which shares the GPIO v2 register layout but
clocks the debounce divider at twice the reference rate.

Use the hardware version ID to select the debounce divider and
calculate the maximum debounce interval.

Signed-off-by: Cunhao Lu <1579567540@qq.com>
---
 drivers/gpio/gpio-rockchip.c | 24 +++++++++++++++++-------
 1 file changed, 17 insertions(+), 7 deletions(-)

diff --git a/drivers/gpio/gpio-rockchip.c b/drivers/gpio/gpio-rockchip.c
index 25e46f5af8bb..16aeb3828a45 100644
--- a/drivers/gpio/gpio-rockchip.c
+++ b/drivers/gpio/gpio-rockchip.c
@@ -35,6 +35,7 @@
 #define GPIO_TYPE_V2		(0x01000C2B)
 #define GPIO_TYPE_V2_1		(0x0101157C)
 #define GPIO_TYPE_V2_2		(0x010219C8)
+#define GPIO_TYPE_V2_7		(0x01074D2E)
 
 static const struct rockchip_gpio_regs gpio_regs_v1 = {
 	.port_dr = 0x00,
@@ -203,7 +204,7 @@ static int rockchip_gpio_set_debounce(struct gpio_chip *gc,
 	const struct rockchip_gpio_regs	*reg = bank->gpio_regs;
 	unsigned long flags, div_reg, freq;
 	bool div_debounce_support;
-	unsigned int cur_div_reg;
+	unsigned int cur_div_reg, divisor;
 	u64 div, max_debounce;
 
 	if (bank->gpio_type == GPIO_TYPE_V2 && !IS_ERR(bank->db_clk)) {
@@ -212,13 +213,19 @@ static int rockchip_gpio_set_debounce(struct gpio_chip *gc,
 		if (!freq)
 			return -EINVAL;
 
-		div = (u64)(GENMASK(23, 0) + 1) * 2 * USEC_PER_SEC;
+		/* GPIO V2.7 uses twice the clock rate instead of half. */
+		if (bank->version_id == GPIO_TYPE_V2_7)
+			divisor = USEC_PER_SEC / 2;
+		else
+			divisor = 2 * USEC_PER_SEC;
+
+		div = (u64)(GENMASK(23, 0) + 1) * divisor;
 		max_debounce = div64_u64(div, freq);
 		if (debounce > max_debounce)
 			return -EINVAL;
 
 		div = (u64)debounce * freq;
-		div_reg = DIV_ROUND_CLOSEST_ULL(div, 2 * USEC_PER_SEC);
+		div_reg = DIV_ROUND_CLOSEST_ULL(div, divisor);
 		div_reg = div_reg ? div_reg - 1 : 0;
 	} else {
 		div_debounce_support = false;
@@ -653,7 +660,7 @@ static void rockchip_clk_put(void *data)
 static int rockchip_get_bank_data(struct rockchip_pin_bank *bank)
 {
 	struct platform_device *pdev = to_platform_device(bank->dev);
-	int id = 0, ret;
+	int ret;
 
 	bank->reg_base = devm_platform_ioremap_resource(pdev, 0);
 	if (IS_ERR(bank->reg_base))
@@ -668,12 +675,13 @@ static int rockchip_get_bank_data(struct rockchip_pin_bank *bank)
 	if (IS_ERR(bank->clk))
 		return PTR_ERR(bank->clk);
 
-	id = readl(bank->reg_base + gpio_regs_v2.version_id);
+	bank->version_id = readl(bank->reg_base + gpio_regs_v2.version_id);
 
-	switch (id) {
+	switch (bank->version_id) {
 	case GPIO_TYPE_V2:
 	case GPIO_TYPE_V2_1:
 	case GPIO_TYPE_V2_2:
+	case GPIO_TYPE_V2_7:
 		bank->gpio_regs = &gpio_regs_v2;
 		bank->gpio_type = GPIO_TYPE_V2;
 		bank->db_clk = of_clk_get(bank->of_node, 1);
@@ -692,7 +700,8 @@ static int rockchip_get_bank_data(struct rockchip_pin_bank *bank)
 		bank->gpio_type = GPIO_TYPE_V1;
 		break;
 	default:
-		dev_err(bank->dev, "unsupported version ID: 0x%08x\n", id);
+		dev_err(bank->dev, "unsupported version ID: 0x%08x\n",
+			bank->version_id);
 		return -ENODEV;
 	}
 
@@ -812,6 +821,7 @@ static void rockchip_gpio_remove(struct platform_device *pdev)
 
 static const struct of_device_id rockchip_gpio_match[] = {
 	{ .compatible = "rockchip,gpio-bank" },
+	{ .compatible = "rockchip,rk3572-gpio-bank" },
 	{ .compatible = "rockchip,rk3188-gpio-bank0" },
 	{ }
 };

-- 
2.53.0

