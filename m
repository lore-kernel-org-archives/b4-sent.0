From: Fil Dunsky <filipp.dunsky@gmail.com>
Date: Sun, 13 Dec 2026 22:42:10 +0300
Subject: [PATCH RFC 2/2] gpio: cs75xx: Request the bank interrupt through
 gpiolib
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-cs75xx-gpio-parent-irq-v1-2-3df4e9476594@gmail.com>
References: <20261213-cs75xx-gpio-parent-irq-v1-0-3df4e9476594@gmail.com>
In-Reply-To: <20261213-cs75xx-gpio-parent-irq-v1-0-3df4e9476594@gmail.com>
To: Linus Walleij <linusw@kernel.org>, 
 Bartosz Golaszewski <brgl@kernel.org>, linux-gpio@vger.kernel.org
Cc: Thomas Gleixner <tglx@kernel.org>, Jonathan Corbet <corbet@lwn.net>, 
 Shuah Khan <skhan@linuxfoundation.org>, 
 Randy Dunlap <rdunlap@infradead.org>, linux-doc@vger.kernel.org, 
 linux-kernel@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797190928; l=2401;
 i=filipp.dunsky@gmail.com; s=20260930; h=from:subject:message-id;
 bh=R2ETKsWxbKFHG1y8VWscea2TGItZb7C+Wm/8KTyFGro=;
 b=xDB+lAPaIv1vY8ZyxNH9m7SbT+n9v33Ya4a2bvkmTXDs6ig++xohBpVOWlLwNGNUiwgonTY3/
 NLitw7MOcAZA8yuO84aEffaKaCJQGTiIh5fI48GE3UFeLiPVFe4fuoG
X-Developer-Key: i=filipp.dunsky@gmail.com; a=ed25519;
 pk=JAYP8e2rJ54DHOmhNtXud8rl1igAaAXoOHxtJmVXI1g=
X-Endpoint-Received: by B4 Relay for filipp.dunsky@gmail.com/20260930 with auth_id=1085
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Each CS75xx bank has its own level interrupt and masks all sources
before registering the GPIO chip. Use the dedicated parent action
so the IRQ core can wait for a running handler on driver removal.

Take the IRQ domain directly from the action data, dispatch enabled
sources and leave parent masking and acknowledgment to the IRQ
core. Keep the existing edge and level handling on the child IRQs.

Signed-off-by: Fil Dunsky <filipp.dunsky@gmail.com>
---
 drivers/gpio/gpio-cs75xx.c | 15 +++++++--------
 1 file changed, 7 insertions(+), 8 deletions(-)

diff --git a/drivers/gpio/gpio-cs75xx.c b/drivers/gpio/gpio-cs75xx.c
index 7332844448e5..3515bb9cdd77 100644
--- a/drivers/gpio/gpio-cs75xx.c
+++ b/drivers/gpio/gpio-cs75xx.c
@@ -190,23 +190,21 @@ static const struct irq_chip cs75xx_gpio_irq_chip = {
 	.flags			= IRQCHIP_IMMUTABLE | IRQCHIP_MASK_ON_SUSPEND,
 };
 
-static void cs75xx_gpio_irq_handler(struct irq_desc *desc)
+static irqreturn_t cs75xx_gpio_irq_handler(int irq, void *data)
 {
-	struct gpio_chip *gc = irq_desc_get_handler_data(desc);
+	struct irq_domain *domain = data;
+	struct gpio_chip *gc = domain->host_data;
 	struct cs75xx_gpio *g = gpiochip_get_data(gc);
-	struct irq_chip *chip = irq_desc_get_chip(desc);
 	unsigned long pending;
 	unsigned int offset;
 
-	chained_irq_enter(chip, desc);
-
 	pending = readl(g->base + CS75XX_GPIO_INT) &
 		  readl(g->base + CS75XX_GPIO_IE);
 
 	for_each_set_bit(offset, &pending, gc->ngpio)
-		generic_handle_domain_irq(gc->irq.domain, offset);
+		generic_handle_domain_irq(domain, offset);
 
-	chained_irq_exit(chip, desc);
+	return IRQ_RETVAL(pending);
 }
 
 static int cs75xx_gpio_probe(struct platform_device *pdev)
@@ -251,7 +249,7 @@ static int cs75xx_gpio_probe(struct platform_device *pdev)
 
 	girq = &g->chip.gc.irq;
 	gpio_irq_chip_set_chip(girq, &cs75xx_gpio_irq_chip);
-	girq->parent_handler = cs75xx_gpio_irq_handler;
+	girq->parent_irq_handler = cs75xx_gpio_irq_handler;
 	girq->num_parents = 1;
 	girq->parents = devm_kcalloc(dev, 1, sizeof(*girq->parents),
 				     GFP_KERNEL);
@@ -279,5 +277,6 @@ static struct platform_driver cs75xx_gpio_driver = {
 };
 module_platform_driver(cs75xx_gpio_driver);
 
+MODULE_AUTHOR("Fil Dunsky <filipp.dunsky@gmail.com>");
 MODULE_DESCRIPTION("Cortina Systems CS75xx GPIO driver");
 MODULE_LICENSE("GPL");

-- 
2.53.0

