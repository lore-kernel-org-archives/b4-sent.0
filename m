From: Yuugo Yoneda <yogo.0917.sabu@gmail.com>
Date: Sun, 20 Dec 2026 16:02:34 +0900
Subject: [PATCH RFC v4 04/13] irqchip/at550: Add SiRF AT550 interrupt
 controller driver
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261220-at550-rfc-v1-v4-4-15a6f2a10d4e@gmail.com>
References: <20261220-at550-rfc-v1-v4-0-15a6f2a10d4e@gmail.com>
In-Reply-To: <20261220-at550-rfc-v1-v4-0-15a6f2a10d4e@gmail.com>
To: linux-arm-kernel@lists.infradead.org, devicetree@vger.kernel.org
Cc: Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Thomas Gleixner <tglx@kernel.org>, 
 Radu Rendec <radu@rendec.net>, Daniel Lezcano <daniel.lezcano@kernel.org>, 
 Dmitry Torokhov <dmitry.torokhov@gmail.com>, Ulf Hansson <ulfh@kernel.org>, 
 Adrian Hunter <adrian.hunter@intel.com>, Jonathan Corbet <corbet@lwn.net>, 
 Shuah Khan <skhan@linuxfoundation.org>, 
 Randy Dunlap <rdunlap@infradead.org>, Russell King <linux@armlinux.org.uk>, 
 Arnd Bergmann <arnd@arndb.de>, 
 Alexandre Belloni <alexandre.belloni@bootlin.com>, 
 Linus Walleij <linusw@kernel.org>, Drew Fustini <fustini@kernel.org>, 
 =?utf-8?q?Uwe_Kleine-K=C3=B6nig?= <u.kleine-koenig@baylibre.com>, 
 linux-kernel@vger.kernel.org, linux-input@vger.kernel.org, 
 linux-mmc@vger.kernel.org, linux-doc@vger.kernel.org, soc@lists.linux.dev, 
 Yuugo Yoneda <yogo.0917.sabu@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797750156; l=6617;
 i=yogo.0917.sabu@gmail.com; s=ypl514-20261117; h=from:subject:message-id;
 bh=e/Z4djBFiMPyUMgWLQhzxHqoAmEkx1aZ/AUQJiOPKac=;
 b=T2K9g61YHrOM8lPEhvJNWPvx8RTUJO8FfqWSy6cgpIIpqXiKQVfEOQ/auw9sX7ZVNiffPikpL
 iBnvXk6YCFnDagQNM7rSY/wmS8IiZ/owE+WjyZd8pIHra8JqGuAAdBr
X-Developer-Key: i=yogo.0917.sabu@gmail.com; a=ed25519;
 pk=TIQ8Tk4xQrxyn8rmk3GI2f5qg/kO6g2KZm7YOOyBHeg=
X-Endpoint-Received: by B4 Relay for yogo.0917.sabu@gmail.com/ypl514-20261117 with auth_id=1550
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The SiRF AT550 is an ARM1136 based SoC. Its interrupt controller is the
root interrupt controller and drives the IRQ and FIQ inputs of the CPU.

It handles 64 level-sensitive sources in two banks of 32. Each source has
an enable bit in a mask register and a bit in a level register which
selects the IRQ or the FIQ output. The number of a pending source is read
from an ID register, which reads as 0xff when no enabled source is
pending. The controller also has a separate set of mask registers for the
DSP side, which this driver does not touch.

Linux does not use FIQ. Route all sources to IRQ, mask them at
initialization and dispatch through a linear domain from the root
handler. As nothing else identifies the block, check the chip ID before
writing to it.

Signed-off-by: Yuugo Yoneda <yogo.0917.sabu@gmail.com>
---
 MAINTAINERS                 |   1 +
 drivers/irqchip/Kconfig     |   5 ++
 drivers/irqchip/Makefile    |   1 +
 drivers/irqchip/irq-at550.c | 153 ++++++++++++++++++++++++++++++++++++++++++++
 4 files changed, 160 insertions(+)

diff --git a/MAINTAINERS b/MAINTAINERS
index e052d9dde..354466e29 100644
--- a/MAINTAINERS
+++ b/MAINTAINERS
@@ -25852,6 +25852,7 @@ M:	Yuugo Yoneda <yogo.0917.sabu@gmail.com>
 S:	Odd Fixes
 F:	Documentation/devicetree/bindings/arm/sirf,at550.yaml
 F:	Documentation/devicetree/bindings/interrupt-controller/sirf,at550-intc.yaml
+F:	drivers/irqchip/irq-at550.c
 
 SIS 190 ETHERNET DRIVER
 M:	Francois Romieu <romieu@fr.zoreil.com>
diff --git a/drivers/irqchip/Kconfig b/drivers/irqchip/Kconfig
index 136bab41f..a125e6895 100644
--- a/drivers/irqchip/Kconfig
+++ b/drivers/irqchip/Kconfig
@@ -127,6 +127,11 @@ config ASPEED_AST2700_INTC_TEST
 
 	  If unsure, say N.
 
+config AT550_IRQ
+	bool
+	depends on ARM
+	select IRQ_DOMAIN
+
 config ATMEL_AIC_IRQ
 	bool
 	select GENERIC_IRQ_CHIP
diff --git a/drivers/irqchip/Makefile b/drivers/irqchip/Makefile
index 16a5fd126..a18a3a9e0 100644
--- a/drivers/irqchip/Makefile
+++ b/drivers/irqchip/Makefile
@@ -3,6 +3,7 @@ obj-$(CONFIG_IRQCHIP)			+= irqchip.o
 
 obj-$(CONFIG_AL_FIC)			+= irq-al-fic.o
 obj-$(CONFIG_ALPINE_MSI)		+= irq-alpine-msi.o
+obj-$(CONFIG_AT550_IRQ)			+= irq-at550.o
 obj-$(CONFIG_ATH79)			+= irq-ath79-cpu.o
 obj-$(CONFIG_ATH79)			+= irq-ath79-misc.o
 obj-$(CONFIG_ARCH_BCM2835)		+= irq-bcm2835.o
diff --git a/drivers/irqchip/irq-at550.c b/drivers/irqchip/irq-at550.c
new file mode 100644
index 000000000..533d07afb
--- /dev/null
+++ b/drivers/irqchip/irq-at550.c
@@ -0,0 +1,153 @@
+// SPDX-License-Identifier: GPL-2.0-only
+/*
+ * SiRF AT550 interrupt controller
+ *
+ * 64 level-sensitive sources in two banks of 32. A set bit in a MASK
+ * register enables a source, a clear bit in a LEVEL register routes it to
+ * the IRQ instead of the FIQ output. IRQ_ID holds the number of a pending
+ * source, or AT550_IRQ_ID_NONE if no enabled source is pending.
+ */
+
+#define pr_fmt(fmt) "at550-intc: " fmt
+
+#include <linux/bits.h>
+#include <linux/io.h>
+#include <linux/irq.h>
+#include <linux/irqchip.h>
+#include <linux/irqdomain.h>
+#include <linux/of_address.h>
+#include <linux/printk.h>
+
+#include <asm/exception.h>
+
+#define AT550_IRQ_COUNT		64
+#define AT550_IRQS_PER_BANK	32
+
+#define AT550_MASK(bank)	(0x18 + (bank) * 4)
+#define AT550_LEVEL(bank)	(0x20 + (bank) * 4)
+#define AT550_CHIP_ID		0x34
+#define AT550_IRQ_ID		0x38
+
+#define AT550_CHIP_ID_MASK	GENMASK(15, 0)
+#define AT550_CHIP_ID_AT550	0x1230
+
+#define AT550_IRQ_ID_MASK	GENMASK(7, 0)
+#define AT550_IRQ_ID_NONE	0xff
+
+static void __iomem *at550_intc;
+static struct irq_domain *at550_domain;
+
+static void __iomem *at550_mask_reg(irq_hw_number_t hwirq)
+{
+	return at550_intc + AT550_MASK(hwirq / AT550_IRQS_PER_BANK);
+}
+
+static void at550_irq_mask(struct irq_data *d)
+{
+	void __iomem *reg = at550_mask_reg(d->hwirq);
+
+	writel(readl(reg) & ~BIT(d->hwirq % AT550_IRQS_PER_BANK), reg);
+}
+
+static void at550_irq_unmask(struct irq_data *d)
+{
+	void __iomem *reg = at550_mask_reg(d->hwirq);
+
+	writel(readl(reg) | BIT(d->hwirq % AT550_IRQS_PER_BANK), reg);
+}
+
+static const struct irq_chip at550_chip = {
+	.name		= "at550-intc",
+	.irq_mask	= at550_irq_mask,
+	.irq_unmask	= at550_irq_unmask,
+};
+
+static int at550_irq_map(struct irq_domain *d, unsigned int virq,
+			 irq_hw_number_t hwirq)
+{
+	if (hwirq >= AT550_IRQ_COUNT)
+		return -EINVAL;
+
+	irq_set_status_flags(virq, IRQ_LEVEL);
+	irq_set_chip_and_handler(virq, &at550_chip, handle_level_irq);
+	irq_set_noprobe(virq);
+
+	return 0;
+}
+
+static const struct irq_domain_ops at550_domain_ops = {
+	.map	= at550_irq_map,
+	.xlate	= irq_domain_xlate_onecell,
+};
+
+static void __exception_irq_entry at550_handle_irq(struct pt_regs *regs)
+{
+	/* Bounded, so that a source which does not deassert cannot hang the CPU */
+	for (unsigned int i = 0; i < AT550_IRQ_COUNT; i++) {
+		unsigned int hwirq = readl(at550_intc + AT550_IRQ_ID) & AT550_IRQ_ID_MASK;
+
+		if (hwirq == AT550_IRQ_ID_NONE)
+			return;
+
+		if (hwirq >= AT550_IRQ_COUNT) {
+			pr_err_ratelimited("Invalid source %u\n", hwirq);
+			return;
+		}
+
+		if (generic_handle_domain_irq(at550_domain, hwirq))
+			return;
+	}
+}
+
+static int __init at550_irq_init(struct device_node *node,
+				 struct device_node *parent)
+{
+	u32 chip_id;
+	int ret;
+
+	if (parent || at550_intc)
+		return -EINVAL;
+
+	at550_intc = of_iomap(node, 0);
+	if (!at550_intc)
+		return -ENOMEM;
+
+	chip_id = readl(at550_intc + AT550_CHIP_ID) & AT550_CHIP_ID_MASK;
+	if (chip_id != AT550_CHIP_ID_AT550) {
+		pr_err("Unexpected chip ID %#x\n", chip_id);
+		ret = -ENODEV;
+		goto err_unmap;
+	}
+
+	/* Disable all sources, then route them to IRQ. FIQ is not used. */
+	writel(0, at550_intc + AT550_MASK(0));
+	writel(0, at550_intc + AT550_MASK(1));
+	writel(0, at550_intc + AT550_LEVEL(0));
+	writel(0, at550_intc + AT550_LEVEL(1));
+
+	at550_domain = irq_domain_create_linear(of_fwnode_handle(node),
+						AT550_IRQ_COUNT,
+						&at550_domain_ops, NULL);
+	if (!at550_domain) {
+		ret = -ENOMEM;
+		goto err_unmap;
+	}
+
+	ret = set_handle_irq(at550_handle_irq);
+	if (ret)
+		goto err_remove_domain;
+
+	irq_set_default_domain(at550_domain);
+
+	return 0;
+
+err_remove_domain:
+	irq_domain_remove(at550_domain);
+	at550_domain = NULL;
+err_unmap:
+	iounmap(at550_intc);
+	at550_intc = NULL;
+
+	return ret;
+}
+IRQCHIP_DECLARE(at550, "sirf,at550-intc", at550_irq_init);

-- 
2.56.1

