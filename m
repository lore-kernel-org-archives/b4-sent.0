From: Xingjian Du <xingjian.du97@gmail.com>
Date: Sun, 27 Dec 2026 23:38:44 -0500
Subject: [PATCH 6/6] ARM: pxa27x: enable PCFR_PI2CEN when power I2C is
 enabled in DT
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261227-b4-series-1-pxa27x-fixes-v1-6-a63c1416be8d@gmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798432719; l=1729;
 i=xingjian.du97@gmail.com; s=20261228; h=from:subject:message-id;
 bh=gMFEAoDzg67WmgHSDjGApHA8LVj61OwPAQbG2al8yUg=;
 b=AGrmhCHnJy1D4uHR4H+qi5AcYtY5Pj8DtlbhOxA13i1vksYeOzR39WzxSd2qRUNrtiYSv4Tj0
 xhGs4Yz661hAQAiPJhU699xkhxk2lXyO75ZsDriwR5D7wt3cRA83Wz4
X-Developer-Key: i=xingjian.du97@gmail.com; a=ed25519;
 pk=GpFy4vAWEcPF9KpjB4bG0NmCI97UaWCgbQow8i5E0gc=
X-Endpoint-Received: by B4 Relay for xingjian.du97@gmail.com/20261228 with auth_id=2024
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

On PXA27x SoCs, the Power Manager I2C (PI2C) controller at 0x40f00180
(used to talk to the core voltage PMIC) only drives its pins when
PCFR[PI2CEN] is set. Previously, legacy board files called
pxa27x_set_i2c_power_info(), which set PCFR_PI2CEN before registering
the controller.

With legacy board files removed and boards booting from Device Tree,
nothing sets PCFR_PI2CEN if the bootloader left it clear, so transfers
on the power I2C bus fail.

In pxa27x_init() (which runs at postcore_initcall, before i2c-pxa
probes), check whether /pxabus/i2c@40f00180 is enabled in the Device
Tree and set PCFR_PI2CEN if so.

Signed-off-by: Xingjian Du <xingjian.du97@gmail.com>
---
 arch/arm/mach-pxa/pxa27x.c | 13 +++++++++++++
 1 file changed, 13 insertions(+)

diff --git a/arch/arm/mach-pxa/pxa27x.c b/arch/arm/mach-pxa/pxa27x.c
index 617af2256..06bc4ef39 100644
--- a/arch/arm/mach-pxa/pxa27x.c
+++ b/arch/arm/mach-pxa/pxa27x.c
@@ -16,6 +16,7 @@
 #include <linux/kernel.h>
 #include <linux/init.h>
 #include <linux/irqchip.h>
+#include <linux/of.h>
 #include <linux/suspend.h>
 #include <linux/platform_device.h>
 #include <linux/syscore_ops.h>
@@ -273,12 +274,24 @@ static int __init pxa27x_init(void)
 	int ret = 0;
 
 	if (cpu_is_pxa27x()) {
+		struct device_node *np;
+
 		pxa_register_wdt(RCSR);
 
 		pxa27x_init_pm();
 
 		register_syscore(&pxa_irq_syscore);
 		register_syscore(&pxa2xx_mfp_syscore);
+
+		np = of_find_node_by_path("/pxabus/i2c@40f00180");
+		if (np && of_device_is_available(np)) {
+			unsigned long flags;
+
+			local_irq_save(flags);
+			PCFR |= PCFR_PI2CEN;
+			local_irq_restore(flags);
+		}
+		of_node_put(np);
 	}
 
 	return ret;

-- 
2.98.0

