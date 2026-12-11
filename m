From: Alexis Bouzigues <BouziguesAlexis@JohnDeere.com>
Date: Thu, 10 Dec 2026 18:00:10 -0600
Subject: [PATCH] gpio: tegra186: Disable unhandled interrupts instead of
 warning forever
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261210-tegra186-gpio-unhandled-irq-v1-1-7447c3c964d5@JohnDeere.com>
X-B4-Tracking: v=1; b=H4sIAAk9G2sC/x3MQQqDMBBG4avIrDvgBA22VyldqPkbByTaSSuCe
 HdDlx883kEZpsj0qA4ybJp1SQVyq2ic+hTBGorJ1c6Lk5q/iNZL5zmuuvAvlSjMCKz2YRn8gHZ
 s0N0bKofV8Nb9f3++zvMC8iJWX20AAAA=
To: Linus Walleij <linusw@kernel.org>, 
 Bartosz Golaszewski <brgl@kernel.org>, 
 Thierry Reding <thierry.reding@kernel.org>, 
 Jonathan Hunter <jonathanh@nvidia.com>
Cc: Prathamesh Shete <pshete@nvidia.com>, linux-gpio@vger.kernel.org, 
 linux-tegra@vger.kernel.org, linux-kernel@vger.kernel.org, 
 stable@vger.kernel.org, Alexis Bouzigues <BouziguesAlexis@JohnDeere.com>
X-Mailer: b4 0.13.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796947209; l=3056;
 i=BouziguesAlexis@JohnDeere.com; s=20260527; h=from:subject:message-id;
 bh=n3GICX9B/PhBxhYIQo9FiJVkO5DS5yZelSVI/9DC8zU=;
 b=HALTVeWo4FeXjdAAvIx+DPd/dxrm+SiuxbdPK+Og2IEYjx4l1JVI0tuIk70NHFhrwHVPYlzl9
 JOMHnc/axqGDziKwHfV8nwnYmIPYj9Pu5IgMceWnc1yAW0WN4hKOMsT
X-Developer-Key: i=BouziguesAlexis@JohnDeere.com; a=ed25519;
 pk=5KJ7ArL00x5flpPhi9zRLC2p88V1rZXDQ5SXhpRvTDk=
X-Endpoint-Received: by B4 Relay for BouziguesAlexis@JohnDeere.com/20260527 with auth_id=797
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

If a level interrupt's status is set but linux has not mapped it,
tegra186_gpio_irq currently prints warnings indefinitely and stalls the
core in hardirq context. This was encountered on an Orin, where
a ethernet phy interrupt left pending by the crashed kernel led to the
kdump kernel's makedumpfile userspace making almost no progress to collect
the dump.

Disable and clear such a pin from the handler, similar to what
pinctrl-amd does since commit 0cf9e48ff22e ("pinctrl: amd: Detect and mask
spurious interrupts"). The alternate option to mask all pins at probe is
more intrusive to pins not owned by linux. pinctrl-amd reverted that
approach in commit 65f6c7c91cb2 ("pinctrl: amd: Revert "pinctrl: amd:
disable and mask interrupts on probe"").

If a driver requests the interrupt later, it is enabled back.

Fixes: 5b2b135a87fc ("gpio: Add Tegra186 support")
Cc: stable@vger.kernel.org
Signed-off-by: Alexis Bouzigues <BouziguesAlexis@JohnDeere.com>
---
- Tested on Orin (6.12.y kernel) by crashing with the phy
  interrupt pending. Loading the ethernet driver afterwards worked,
  with the link up interrupt delivered.
- Compile tested on HEAD.
- Clearing all interrupt enables at probe was considered, but this
  is more intrusive in principle (see pinctrl-amd revert).
---
 drivers/gpio/gpio-tegra186.c | 23 +++++++++++++++++++++--
 1 file changed, 21 insertions(+), 2 deletions(-)

diff --git a/drivers/gpio/gpio-tegra186.c b/drivers/gpio/gpio-tegra186.c
index 6ee18b150b5c..3e9e90881974 100644
--- a/drivers/gpio/gpio-tegra186.c
+++ b/drivers/gpio/gpio-tegra186.c
@@ -658,6 +658,25 @@ static const struct irq_chip tegra186_gpio_irq_chip = {
 	GPIOCHIP_IRQ_RESOURCE_HELPERS,
 };
 
+static void tegra186_gpio_disable_unhandled_irq(struct tegra_gpio *gpio,
+						unsigned int hwirq)
+{
+	void __iomem *base;
+	u32 value;
+
+	base = tegra186_gpio_get_base(gpio, hwirq);
+	if (WARN_ON(base == NULL))
+		return;
+
+	value = readl(base + TEGRA186_GPIO_ENABLE_CONFIG);
+	value &= ~TEGRA186_GPIO_ENABLE_CONFIG_INTERRUPT;
+	writel(value, base + TEGRA186_GPIO_ENABLE_CONFIG);
+	writel(1, base + TEGRA186_GPIO_INTERRUPT_CLEAR);
+
+	dev_warn_ratelimited(gpio->gpio.parent,
+			     "disabled unhandled interrupt, hwirq = %u\n", hwirq);
+}
+
 static void tegra186_gpio_irq(struct irq_desc *desc)
 {
 	struct tegra_gpio *gpio = irq_desc_get_handler_data(desc);
@@ -688,8 +707,8 @@ static void tegra186_gpio_irq(struct irq_desc *desc)
 		value = readl(base + TEGRA186_GPIO_INTERRUPT_STATUS(1));
 
 		for_each_set_bit(pin, &value, port->pins) {
-			int ret = generic_handle_domain_irq(domain, offset + pin);
-			WARN_RATELIMIT(ret, "hwirq = %d", offset + pin);
+			if (generic_handle_domain_irq(domain, offset + pin))
+				tegra186_gpio_disable_unhandled_irq(gpio, offset + pin);
 		}
 
 skip:

---
base-commit: 17e6e84b2d0a9fe8d44fb3bf491cfea0729ebc19
change-id: 20261210-tegra186-gpio-unhandled-irq-1b6be5c4e894

Best regards,
-- 
Alexis Bouzigues <BouziguesAlexis@JohnDeere.com>

