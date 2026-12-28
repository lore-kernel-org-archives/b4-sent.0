From: Xingjian Du <xingjian.du97@gmail.com>
Date: Sun, 27 Dec 2026 23:38:41 -0500
Subject: [PATCH 3/6] gpio: pxa: do not claim the registers shared with the
 pin controller
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261227-b4-series-1-pxa27x-fixes-v1-3-a63c1416be8d@gmail.com>
References: <20261227-b4-series-1-pxa27x-fixes-v1-0-a63c1416be8d@gmail.com>
In-Reply-To: <20261227-b4-series-1-pxa27x-fixes-v1-0-a63c1416be8d@gmail.com>
To: Daniel Mack <daniel@zonque.org>, 
 Haojian Zhuang <haojian.zhuang@gmail.com>, 
 Robert Jarzmik <robert.jarzmik@free.fr>, 
 Russell King <linux@armlinux.org.uk>, Stephen Boyd <sboyd@kernel.org>, 
 Brian Masney <bmasney+clk@redhat.com>, 
 Jerome Brunet <jbrunet+clk@baylibre.com>, Linus Walleij <linusw@kernel.org>, 
 Bartosz Golaszewski <brgl@kernel.org>, 
 Dominik Brodowski <linux@dominikbrodowski.net>
Cc: Arnd Bergmann <arnd@kernel.org>, soc@kernel.org, 
 linux-arm-kernel@lists.infradead.org, linux-clk@vger.kernel.org, 
 linux-gpio@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Xingjian Du <xingjian.du97@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798432719; l=1923;
 i=xingjian.du97@gmail.com; s=20261228; h=from:subject:message-id;
 bh=o4xzH9TcobINbOhzVA0I+9rkLPA3LyUWPI64WDAyVZo=;
 b=cO8eRDTjfpTu+sUASlmrKepQfarDMpus+4jER9+cnl5FntExDGd3ZoSIHuToKcpVh0IklWVP7
 yiym21ozMvkAuCDMge7wx+WBT9tLpbUGmI9nTSbI70jHYO6VqG96hwM
X-Developer-Key: i=xingjian.du97@gmail.com; a=ed25519;
 pk=GpFy4vAWEcPF9KpjB4bG0NmCI97UaWCgbQow8i5E0gc=
X-Endpoint-Received: by B4 Relay for xingjian.du97@gmail.com/20261228 with auth_id=2024
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When booting a PXA27x platform from Device Tree, pinctrl-pxa27x probes
first and claims the GPIO direction (GPDR) and alternate-function (GAFR)
register ranges at 0x40e0000c, 0x40e00054, and 0x40e0010c. Those
addresses fall inside the 0x40e00000..0x40e0ffff MMIO region declared
for the GPIO controller in pxa2xx.dtsi.

Because pxa_gpio_probe() maps its registers with
devm_platform_ioremap_resource(), the underlying exclusive
request_mem_region() call fails with -EBUSY, preventing the GPIO driver
from probing.

Switch to platform_get_resource() and devm_ioremap() so the GPIO driver
maps the shared register block without requesting exclusive ownership.

Signed-off-by: Xingjian Du <xingjian.du97@gmail.com>
---
 drivers/gpio/gpio-pxa.c | 14 +++++++++++---
 1 file changed, 11 insertions(+), 3 deletions(-)

diff --git a/drivers/gpio/gpio-pxa.c b/drivers/gpio/gpio-pxa.c
index 04c70798f..a1bd2ec19 100644
--- a/drivers/gpio/gpio-pxa.c
+++ b/drivers/gpio/gpio-pxa.c
@@ -616,6 +616,7 @@ static int pxa_gpio_probe_dt(struct platform_device *pdev,
 
 static int pxa_gpio_probe(struct platform_device *pdev)
 {
+	struct resource *res;
 	struct pxa_gpio_chip *pchip;
 	struct pxa_gpio_bank *c;
 	struct clk *clk;
@@ -656,9 +657,16 @@ static int pxa_gpio_probe(struct platform_device *pdev)
 	pchip->irq0 = irq0;
 	pchip->irq1 = irq1;
 
-	gpio_reg_base = devm_platform_ioremap_resource(pdev, 0);
-	if (IS_ERR(gpio_reg_base))
-		return PTR_ERR(gpio_reg_base);
+	/*
+	 * The direction registers are shared with the pin controller, so the
+	 * region cannot be claimed exclusively.
+	 */
+	res = platform_get_resource(pdev, IORESOURCE_MEM, 0);
+	if (!res)
+		return -EINVAL;
+	gpio_reg_base = devm_ioremap(&pdev->dev, res->start, resource_size(res));
+	if (!gpio_reg_base)
+		return -ENOMEM;
 
 	clk = devm_clk_get_enabled(&pdev->dev, NULL);
 	if (IS_ERR(clk)) {

-- 
2.98.0

