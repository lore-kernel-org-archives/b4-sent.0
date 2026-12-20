From: Yuugo Yoneda <yogo.0917.sabu@gmail.com>
Date: Sun, 20 Dec 2026 16:02:36 +0900
Subject: [PATCH RFC v4 06/13] clocksource/drivers/timer-at550: Add SiRF
 AT550 system timer driver
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261220-at550-rfc-v1-v4-6-15a6f2a10d4e@gmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797750156; l=7033;
 i=yogo.0917.sabu@gmail.com; s=ypl514-20261117; h=from:subject:message-id;
 bh=8z7p+3jcSoTocX7chgRnnYQ9B7FEKk2fxbA/TWu0OUs=;
 b=UcK6oBS3U5FgZzpvNArt9c1PcKFn52qCvvs1t2e8/D/+1aqOhxH/WPKYzuE4b7nwym3s14hHE
 8IjFziAeqneA3G3thl4ck5SiAS8JvoyzH5Cxdf6KtMLiZkAYSRZm5/t
X-Developer-Key: i=yogo.0917.sabu@gmail.com; a=ed25519;
 pk=TIQ8Tk4xQrxyn8rmk3GI2f5qg/kO6g2KZm7YOOyBHeg=
X-Endpoint-Received: by B4 Relay for yogo.0917.sabu@gmail.com/ypl514-20261117 with auth_id=1550
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The SiRF AT550 system timer is a 64-bit free-running counter behind a
clock divider, with six 32-bit match channels. Match channel 5 can also
operate as a watchdog.

Use the low 32 bits of the counter as clocksource and sched_clock, and
match channel 0 as a one-shot clock event device.

The divider is set up by the firmware and is not reprogrammed, so the
counter clock described in the device tree is the divider output. If the
firmware left the watchdog running, refuse to take over the block, as
nothing in Linux would service it.

Signed-off-by: Yuugo Yoneda <yogo.0917.sabu@gmail.com>
---
 MAINTAINERS                       |   1 +
 drivers/clocksource/Kconfig       |   6 ++
 drivers/clocksource/Makefile      |   1 +
 drivers/clocksource/timer-at550.c | 174 ++++++++++++++++++++++++++++++++++++++
 4 files changed, 182 insertions(+)

diff --git a/MAINTAINERS b/MAINTAINERS
index 3c5a814f2..d6ea4d946 100644
--- a/MAINTAINERS
+++ b/MAINTAINERS
@@ -25853,6 +25853,7 @@ S:	Odd Fixes
 F:	Documentation/devicetree/bindings/arm/sirf,at550.yaml
 F:	Documentation/devicetree/bindings/interrupt-controller/sirf,at550-intc.yaml
 F:	Documentation/devicetree/bindings/timer/sirf,at550-timer.yaml
+F:	drivers/clocksource/timer-at550.c
 F:	drivers/irqchip/irq-at550.c
 
 SIS 190 ETHERNET DRIVER
diff --git a/drivers/clocksource/Kconfig b/drivers/clocksource/Kconfig
index da8348329..627f47ce8 100644
--- a/drivers/clocksource/Kconfig
+++ b/drivers/clocksource/Kconfig
@@ -32,6 +32,12 @@ config CLKBLD_I8253
 config CLKSRC_MMIO
 	bool
 
+config CLKSRC_AT550
+	bool
+	depends on ARM
+	select TIMER_OF
+	select CLKSRC_MMIO
+
 config BCM2835_TIMER
 	bool "BCM2835 timer driver" if COMPILE_TEST
 	select CLKSRC_MMIO
diff --git a/drivers/clocksource/Makefile b/drivers/clocksource/Makefile
index 464ec6690..c5760c91b 100644
--- a/drivers/clocksource/Makefile
+++ b/drivers/clocksource/Makefile
@@ -1,6 +1,7 @@
 # SPDX-License-Identifier: GPL-2.0
 obj-$(CONFIG_TIMER_OF)		+= timer-of.o
 obj-$(CONFIG_TIMER_PROBE)	+= timer-probe.o
+obj-$(CONFIG_CLKSRC_AT550)	+= timer-at550.o
 obj-$(CONFIG_ATMEL_PIT)		+= timer-atmel-pit.o
 obj-$(CONFIG_ATMEL_ST)		+= timer-atmel-st.o
 obj-$(CONFIG_ATMEL_TCB_CLKSRC)	+= timer-atmel-tcb.o
diff --git a/drivers/clocksource/timer-at550.c b/drivers/clocksource/timer-at550.c
new file mode 100644
index 000000000..5dcf0dec2
--- /dev/null
+++ b/drivers/clocksource/timer-at550.c
@@ -0,0 +1,174 @@
+// SPDX-License-Identifier: GPL-2.0-only
+/*
+ * SiRF AT550 system timer
+ *
+ * A free-running counter behind a divider, with six 32-bit match
+ * channels. The low 32 bits of the counter are used as clocksource and
+ * sched_clock, match channel 0 as a one-shot clock event device.
+ */
+
+#define pr_fmt(fmt) "at550-timer: " fmt
+
+#include <linux/bits.h>
+#include <linux/clk.h>
+#include <linux/clockchips.h>
+#include <linux/clocksource.h>
+#include <linux/interrupt.h>
+#include <linux/io.h>
+#include <linux/of_address.h>
+#include <linux/of_irq.h>
+#include <linux/sched_clock.h>
+
+#define AT550_COUNTER		0x00
+#define AT550_MATCH0		0x08
+#define AT550_STATUS		0x20
+#define AT550_ENABLE		0x24
+#define AT550_WATCHDOG		0x28
+#define AT550_DIVIDER		0x2c
+
+#define AT550_STATUS_MATCH0	BIT(0)
+#define AT550_STATUS_ALL	GENMASK(5, 0)
+#define AT550_ENABLE_MATCH0	BIT(0)
+#define AT550_DIVIDER_MASK	GENMASK(15, 0)
+
+static void __iomem *at550_timer;
+
+static u64 notrace at550_sched_read(void)
+{
+	return readl_relaxed(at550_timer + AT550_COUNTER);
+}
+
+static int at550_shutdown(struct clock_event_device *evt)
+{
+	writel(0, at550_timer + AT550_ENABLE);
+
+	return 0;
+}
+
+static int at550_next_event(unsigned long delta, struct clock_event_device *evt)
+{
+	u32 target;
+
+	writel(0, at550_timer + AT550_ENABLE);
+
+	/* Update MATCH0 first, so that a match on the old value is not left pending */
+	target = readl(at550_timer + AT550_COUNTER) + delta;
+	writel(target, at550_timer + AT550_MATCH0);
+	writel(AT550_STATUS_MATCH0, at550_timer + AT550_STATUS);
+
+	writel(AT550_ENABLE_MATCH0, at550_timer + AT550_ENABLE);
+
+	return 0;
+}
+
+static struct clock_event_device at550_event = {
+	.name				= "at550-match0",
+	.features			= CLOCK_EVT_FEAT_ONESHOT,
+	.rating				= 200,
+	.set_next_event			= at550_next_event,
+	.set_state_shutdown		= at550_shutdown,
+	.set_state_oneshot		= at550_shutdown,
+	.set_state_oneshot_stopped	= at550_shutdown,
+	.tick_resume			= at550_shutdown,
+};
+
+static irqreturn_t at550_timer_interrupt(int irq, void *dev_id)
+{
+	struct clock_event_device *evt = dev_id;
+
+	if (!(readl(at550_timer + AT550_STATUS) & AT550_STATUS_MATCH0))
+		return IRQ_NONE;
+
+	writel(0, at550_timer + AT550_ENABLE);
+	writel(AT550_STATUS_MATCH0, at550_timer + AT550_STATUS);
+
+	evt->event_handler(evt);
+
+	return IRQ_HANDLED;
+}
+
+static int __init at550_timer_init(struct device_node *node)
+{
+	unsigned long rate;
+	unsigned int irq;
+	struct clk *clk;
+	int ret;
+
+	if (at550_timer)
+		return -EINVAL;
+
+	at550_timer = of_iomap(node, 0);
+	if (!at550_timer)
+		return -ENOMEM;
+
+	clk = of_clk_get(node, 0);
+	if (IS_ERR(clk)) {
+		ret = PTR_ERR(clk);
+		goto err_unmap;
+	}
+
+	ret = clk_prepare_enable(clk);
+	if (ret)
+		goto err_put_clk;
+
+	/* The counter clock is the divider output, as set up by the firmware */
+	rate = clk_get_rate(clk);
+	if (!rate) {
+		ret = -EINVAL;
+		goto err_disable_clk;
+	}
+
+	/*
+	 * Leave the block alone if the firmware left the watchdog running,
+	 * nothing in Linux would service it. The divider is not reprogrammed.
+	 */
+	if (readl(at550_timer + AT550_WATCHDOG) ||
+	    (readl(at550_timer + AT550_DIVIDER) & ~AT550_DIVIDER_MASK)) {
+		pr_err("Watchdog running or unexpected divider setting\n");
+		ret = -EBUSY;
+		goto err_disable_clk;
+	}
+
+	irq = irq_of_parse_and_map(node, 0);
+	if (!irq) {
+		ret = -EINVAL;
+		goto err_disable_clk;
+	}
+
+	writel(0, at550_timer + AT550_ENABLE);
+	writel(AT550_STATUS_ALL, at550_timer + AT550_STATUS);
+
+	at550_event.cpumask = cpumask_of(0);
+	at550_event.irq = irq;
+
+	ret = request_irq(irq, at550_timer_interrupt, IRQF_TIMER,
+			  "at550-match0", &at550_event);
+	if (ret)
+		goto err_dispose_irq;
+
+	ret = clocksource_mmio_init(at550_timer + AT550_COUNTER, "at550-counter",
+				    rate, 200, 32, clocksource_mmio_readl_up);
+	if (ret)
+		goto err_free_irq;
+
+	sched_clock_register(at550_sched_read, 32, rate);
+	clockevents_config_and_register(&at550_event, rate,
+					max(32UL, rate / 10000), 0x7fffffff);
+
+	return 0;
+
+err_free_irq:
+	free_irq(irq, &at550_event);
+err_dispose_irq:
+	irq_dispose_mapping(irq);
+err_disable_clk:
+	clk_disable_unprepare(clk);
+err_put_clk:
+	clk_put(clk);
+err_unmap:
+	iounmap(at550_timer);
+	at550_timer = NULL;
+
+	return ret;
+}
+TIMER_OF_DECLARE(at550, "sirf,at550-timer", at550_timer_init);

-- 
2.56.1

