From: Fil Dunsky <filipp.dunsky@gmail.com>
Date: Sun, 13 Dec 2026 22:42:09 +0300
Subject: [PATCH RFC 1/2] gpio: Allow gpiolib to request a dedicated cascade
 IRQ
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-cs75xx-gpio-parent-irq-v1-1-3df4e9476594@gmail.com>
References: <20261213-cs75xx-gpio-parent-irq-v1-0-3df4e9476594@gmail.com>
In-Reply-To: <20261213-cs75xx-gpio-parent-irq-v1-0-3df4e9476594@gmail.com>
To: Linus Walleij <linusw@kernel.org>, 
 Bartosz Golaszewski <brgl@kernel.org>, linux-gpio@vger.kernel.org
Cc: Thomas Gleixner <tglx@kernel.org>, Jonathan Corbet <corbet@lwn.net>, 
 Shuah Khan <skhan@linuxfoundation.org>, 
 Randy Dunlap <rdunlap@infradead.org>, linux-doc@vger.kernel.org, 
 linux-kernel@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797190928; l=6100;
 i=filipp.dunsky@gmail.com; s=20260930; h=from:subject:message-id;
 bh=eib+lyuUOqV+A4foMhHu9x6SzHa53gKBl1NOA1FNXVs=;
 b=4ZW84tC4d3AO4rG1zWEVMXSagQ2MkxOVt1NGjzG+QYpbS99+oKUYLkv1pdxBpWTJF/xvKFHLr
 SFAXaZxcPOgDEcJml+rMZ4WHynOJ0LK29FJZVBBecqPRuiG6CcZLm6q
X-Developer-Key: i=filipp.dunsky@gmail.com; a=ed25519;
 pk=JAYP8e2rJ54DHOmhNtXud8rl1igAaAXoOHxtJmVXI1g=
X-Endpoint-Received: by B4 Relay for filipp.dunsky@gmail.com/20260930 with auth_id=1085
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

For a removable GPIO bank, clearing a chained handler does not
wait for a running handler to finish using the bank's IRQ mappings.
Also, installing the handler after creating the domain leaves a
window where a consumer can already map a GPIO interrupt.

Let a non-sleeping GPIO chip with a single parent opt into a hard
IRQ action. Request the parent in the domain init callback and pass
the domain itself to the handler. This makes dispatch independent
of when gpiochip_add_irqchip() stores the domain in the GPIO chip.
A failed request prevents publication and retains the original error.

Free the parent before disposing of any mappings. Restrict this path
to immutable chips with simple domains and dynamic IRQ numbers.
Existing chained, nested and hierarchical users keep their current
setup.

Signed-off-by: Fil Dunsky <filipp.dunsky@gmail.com>
---
 Documentation/driver-api/gpio/driver.rst | 12 ++++++++++
 drivers/gpio/gpiolib.c                   | 41 ++++++++++++++++++++++++++++++--
 include/linux/gpio/driver.h              | 14 +++++++++++
 3 files changed, 65 insertions(+), 2 deletions(-)

diff --git a/Documentation/driver-api/gpio/driver.rst b/Documentation/driver-api/gpio/driver.rst
index 3e53374c7e9f..ac2fb4ebba43 100644
--- a/Documentation/driver-api/gpio/driver.rst
+++ b/Documentation/driver-api/gpio/driver.rst
@@ -397,6 +397,18 @@ Cascaded GPIO irqchips usually fall in one of three categories:
   with IRQ enabled and the same work-around as for "CHAINED GPIO irqchips" can
   be applied.
 
+  A non-sleeping controller with a single dedicated parent IRQ can set
+  ``gpio_irq_chip.parent_irq_handler`` to let gpiolib request the IRQ with
+  ``IRQF_NO_THREAD``. This requires an immutable irqchip, a simple IRQ domain
+  and dynamic IRQ numbers. Mask the interrupt sources before registering
+  the GPIO chip and populate ``parents`` and ``num_parents`` as usual.
+
+  The handler receives the IRQ domain as its data argument and can get
+  the GPIO chip from ``domain->host_data``. Use that domain for dispatch.
+  The handler can run before the domain is published and before
+  ``gc->irq.domain`` is set. When removing the chip, gpiolib frees the
+  parent IRQ and waits for the handler before removing child mappings.
+
 - NESTED THREADED GPIO IRQCHIPS: these are off-chip GPIO expanders and any
   other GPIO irqchip residing on the other side of a sleeping bus such as I2C
   or SPI.
diff --git a/drivers/gpio/gpiolib.c b/drivers/gpio/gpiolib.c
index e41289ff191a..c0fdddb35a5a 100644
--- a/drivers/gpio/gpiolib.c
+++ b/drivers/gpio/gpiolib.c
@@ -2058,6 +2058,38 @@ static const struct irq_domain_ops gpiochip_domain_ops = {
 	.xlate	= irq_domain_xlate_twothreecell,
 };
 
+static int gpiochip_request_parent_irq(struct irq_domain *domain)
+{
+	struct gpio_chip *gc = domain->host_data;
+	struct gpio_irq_chip *girq = &gc->irq;
+
+	return request_irq(girq->parents[0], girq->parent_irq_handler,
+			   IRQF_NO_THREAD, dev_name(&gc->gpiodev->dev), domain);
+}
+
+static struct irq_domain *gpiochip_create_cascade_domain(struct gpio_chip *gc)
+{
+	struct gpio_irq_chip *girq = &gc->irq;
+	struct irq_domain_info info = {
+		.fwnode		= dev_fwnode(&gc->gpiodev->dev),
+		.size		= gc->ngpio,
+		.hwirq_max	= gc->ngpio,
+		.ops		= &gpiochip_domain_ops,
+		.host_data	= gc,
+		.init		= gpiochip_request_parent_irq,
+	};
+
+	if (gc->can_sleep || girq->threaded || girq->parent_handler ||
+	    girq->per_parent_data || girq->parent_handler_data ||
+	    girq->num_parents != 1 || !girq->parents || !girq->parents[0] ||
+	    girq->first || gpiochip_hierarchy_is_hierarchical(gc) ||
+	    !(girq->chip->flags & IRQCHIP_IMMUTABLE))
+		return ERR_PTR(-EINVAL);
+
+	/* Install the parent action before publishing the child domain. */
+	return irq_domain_instantiate(&info);
+}
+
 static struct irq_domain *gpiochip_simple_create_domain(struct gpio_chip *gc)
 {
 	struct fwnode_handle *fwnode = dev_fwnode(&gc->gpiodev->dev);
@@ -2272,8 +2304,9 @@ static int gpiochip_add_irqchip(struct gpio_chip *gc,
 	gc->irq.lock_key = lock_key;
 	gc->irq.request_key = request_key;
 
-	/* If a parent irqdomain is provided, let's build a hierarchy */
-	if (gpiochip_hierarchy_is_hierarchical(gc)) {
+	if (gc->irq.parent_irq_handler) {
+		domain = gpiochip_create_cascade_domain(gc);
+	} else if (gpiochip_hierarchy_is_hierarchical(gc)) {
 		domain = gpiochip_hierarchy_create_domain(gc);
 	} else {
 		domain = gpiochip_simple_create_domain(gc);
@@ -2338,6 +2371,10 @@ static void gpiochip_irqchip_remove(struct gpio_chip *gc)
 	if (!gc->irq.domain_is_allocated_externally && gc->irq.domain) {
 		unsigned int irq;
 
+		/* Drain parent dispatch before disposing of any child IRQ. */
+		if (gc->irq.parent_irq_handler)
+			free_irq(gc->irq.parents[0], gc->irq.domain);
+
 		for (offset = 0; offset < gc->ngpio; offset++) {
 			if (!gpiochip_irqchip_irq_valid(gc, offset))
 				continue;
diff --git a/include/linux/gpio/driver.h b/include/linux/gpio/driver.h
index 37e552bab309..3da57bfab650 100644
--- a/include/linux/gpio/driver.h
+++ b/include/linux/gpio/driver.h
@@ -5,6 +5,7 @@
 #include <linux/bits.h>
 #include <linux/cleanup.h>
 #include <linux/err.h>
+#include <linux/interrupt.h>
 #include <linux/irqchip/chained_irq.h>
 #include <linux/irqdomain.h>
 #include <linux/irqhandler.h>
@@ -179,6 +180,19 @@ struct gpio_irq_chip {
 	 */
 	irq_flow_handler_t parent_handler;
 
+	/**
+	 * @parent_irq_handler:
+	 *
+	 * Optional hard IRQ handler for a single dedicated parent interrupt.
+	 * The argument passed as dev_id is the GPIO IRQ domain. Its host_data
+	 * points to the GPIO chip. The handler may run before @domain is set.
+	 *
+	 * Use with an immutable IRQ chip, a simple domain and dynamic IRQ
+	 * numbers. Mask all sources before registering the chip. Do not set
+	 * @parent_handler or its data fields when using this callback.
+	 */
+	irq_handler_t parent_irq_handler;
+
 	union {
 		/**
 		 * @parent_handler_data:

-- 
2.53.0

