From: Jiang Tianyou <jiangtianyou189@gmail.com>
Date: Sat, 26 Dec 2026 11:50:07 +0000
Subject: [PATCH v5 5/5] phy: samsung-usb2: Add Exynos7420 HSIC support
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261226-phy-samsung-usb2-exynos7420-hsic-v5-5-e116e4d745e1@gmail.com>
References: <20261226-phy-samsung-usb2-exynos7420-hsic-v5-0-e116e4d745e1@gmail.com>
In-Reply-To: <20261226-phy-samsung-usb2-exynos7420-hsic-v5-0-e116e4d745e1@gmail.com>
To: robh@kernel.org, krzk+dt@kernel.org, conor+dt@kernel.org, 
 vkoul@kernel.org, peter.griffin@linaro.org, s.nawrocki@samsung.com
Cc: m.szyprowski@samsung.com, linux-arm-kernel@lists.infradead.org, 
 neil.armstrong@linaro.org, linux-kernel@vger.kernel.org, 
 linux-samsung-soc@vger.kernel.org, devicetree@vger.kernel.org, 
 alim.akhtar@samsung.com, linux-phy@lists.infradead.org, mani@kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798285802; l=12128;
 i=jiangtianyou189@gmail.com; s=default; h=from:subject:message-id;
 bh=hp/TFKZ9115JqSwZ/4njNPTaXpTRdmhH+EIS+yQ3utA=;
 b=8hvBdua+ukTh9e8XMewgy7ktsta0oWaUxlUfu5bNvoSsuwOef+9tFr6yt0t2TIpt5aDcT5+oK
 II6RjhdsoBQD93uc4jHgyiK/bErQ4GxUud651KfT09eKh7aEsQnl7uo
X-Developer-Key: i=jiangtianyou189@gmail.com; a=ed25519;
 pk=4uLehdKTyYvyZDq7e33C2k5cY7Jo95krjI//yU5NOKo=
X-Endpoint-Received: by B4 Relay for jiangtianyou189@gmail.com/default with auth_id=1914
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Use the shared USB2 PHY driver for the internal modem link on
Exynos7420. Request the 480 MHz HSIC clock before its 48 MHz divider and
select the two 60 MHz PHY outputs. Check the final rates on each
power-up before enabling the gates and accessing the PHY.

Update only the HSIC isolation bit in the PMU shared with USB3.
Restore the PHY in power-up order if isolation fails on power-down.
Allow the same settling time before returning the error.

Follow the Exynos7420 sequence in Samsung's GPL universal7420 kernel
(drivers/usb/phy/phy-samsung-usb2-cal.c:28-67). It releases
HOSTPHYCTRL0_PHYSWRSTALL before programming HSICPHYCTRL1; vendor
phy-samsung-usb2-cal.c:35-37, 74-76 only toggle HOST_CTRL0_PHYSWRSTALL
on HOSTPHYCTRL0 and do not issue the individual PHYSWRST pulse used on
Exynos5250. Program HOSTOVRCURCTL after releasing PHYSWRSTALL so the
override is not lost while the host block is in reset. Samsung's
drivers/usb/phy/phy-samsung-usb2.c:242-252 writes HOSTOVRCURCTL before
samsung_exynos5_cal_usb2phy_enable() (line 261) with a REVISIT comment
asking to move it below that call; this driver follows that
recommendation. Keep the two implementations in separate objects
selected by Kconfig, allow COMPILE_TEST builds, and list the new file
in MAINTAINERS.

Link: https://github.com/project289/android_kernel_samsung_universal7420/blob/cfd6a2f80d15ff7b8e71a8a3c85b4d174c4bf378/drivers/usb/phy/phy-samsung-usb2-cal.c#L28-L67
Signed-off-by: Jiang Tianyou <jiangtianyou189@gmail.com>
---
 MAINTAINERS                               |   1 +
 drivers/phy/samsung/Kconfig               |  11 ++
 drivers/phy/samsung/Makefile              |   1 +
 drivers/phy/samsung/phy-exynos7420-usb2.c | 177 ++++++++++++++++++++++++++++++
 drivers/phy/samsung/phy-samsung-usb2.c    |   6 +
 drivers/phy/samsung/phy-samsung-usb2.h    |   1 +
 6 files changed, 197 insertions(+)

diff --git a/MAINTAINERS b/MAINTAINERS
index 38fdab4..7f04664 100644
--- a/MAINTAINERS
+++ b/MAINTAINERS
@@ -25148,6 +25148,7 @@ F:	Documentation/driver-api/phy/samsung-usb2.rst
 F:	drivers/phy/samsung/phy-exynos4210-usb2.c
 F:	drivers/phy/samsung/phy-exynos4x12-usb2.c
 F:	drivers/phy/samsung/phy-exynos5250-usb2.c
+F:	drivers/phy/samsung/phy-exynos7420-usb2.c
 F:	drivers/phy/samsung/phy-s5pv210-usb2.c
 F:	drivers/phy/samsung/phy-samsung-usb2.c
 F:	drivers/phy/samsung/phy-samsung-usb2.h
diff --git a/drivers/phy/samsung/Kconfig b/drivers/phy/samsung/Kconfig
index b7ab402..9be9807 100644
--- a/drivers/phy/samsung/Kconfig
+++ b/drivers/phy/samsung/Kconfig
@@ -67,6 +67,17 @@ config PHY_EXYNOS5250_USB2
 	depends on PHY_SAMSUNG_USB2
 	default SOC_EXYNOS5250 || SOC_EXYNOS5420
 
+config PHY_EXYNOS7420_USB2
+	bool "Support for Exynos7420"
+	depends on PHY_SAMSUNG_USB2
+	depends on ARCH_EXYNOS || COMPILE_TEST
+	default ARCH_EXYNOS && ARM64
+	help
+	  Enable USB2 HSIC PHY support for Samsung Exynos7420. This option
+	  requires that the Samsung USB 2.0 PHY driver is enabled and builds
+	  support for the internal HSIC link into the driver, leaving other
+	  Exynos SoCs unchanged.
+
 config PHY_S5PV210_USB2
 	bool "Support for S5PV210"
 	depends on PHY_SAMSUNG_USB2
diff --git a/drivers/phy/samsung/Makefile b/drivers/phy/samsung/Makefile
index 3426826..0e7ce94 100644
--- a/drivers/phy/samsung/Makefile
+++ b/drivers/phy/samsung/Makefile
@@ -14,6 +14,7 @@ phy-exynos-usb2-y			+= phy-samsung-usb2.o
 phy-exynos-usb2-$(CONFIG_PHY_EXYNOS4210_USB2)	+= phy-exynos4210-usb2.o
 phy-exynos-usb2-$(CONFIG_PHY_EXYNOS4X12_USB2)	+= phy-exynos4x12-usb2.o
 phy-exynos-usb2-$(CONFIG_PHY_EXYNOS5250_USB2)	+= phy-exynos5250-usb2.o
+phy-exynos-usb2-$(CONFIG_PHY_EXYNOS7420_USB2)	+= phy-exynos7420-usb2.o
 phy-exynos-usb2-$(CONFIG_PHY_S5PV210_USB2)	+= phy-s5pv210-usb2.o
 obj-$(CONFIG_PHY_EXYNOS5_USBDRD)	+= phy-exynos5-usbdrd.o
 obj-$(CONFIG_PHY_EXYNOS5250_SATA)	+= phy-exynos5250-sata.o
diff --git a/drivers/phy/samsung/phy-exynos7420-usb2.c b/drivers/phy/samsung/phy-exynos7420-usb2.c
new file mode 100644
index 0000000..da0f306
--- /dev/null
+++ b/drivers/phy/samsung/phy-exynos7420-usb2.c
@@ -0,0 +1,177 @@
+// SPDX-License-Identifier: GPL-2.0-only
+/*
+ * Samsung Exynos7420 HSIC PHY
+ *
+ * Register definitions based on phy-exynos5250-usb2.c.
+ * Copyright (C) 2013 Samsung Electronics Co., Ltd.
+ */
+
+#include <linux/array_size.h>
+#include <linux/bits.h>
+#include <linux/delay.h>
+#include <linux/io.h>
+#include <linux/regmap.h>
+#include <linux/types.h>
+
+#include "phy-samsung-usb2.h"
+
+#define EXYNOS_7420_HOSTPHYCTRL0			0x0
+#define EXYNOS_7420_HOSTPHYCTRL0_PHYSWRSTALL		BIT(31)
+#define EXYNOS_7420_HSICPHYCTRL1			0x10
+#define EXYNOS_7420_HSICPHYTUNE1			0x14
+#define EXYNOS_7420_HSICPHYTUNE1_TXSRTUNE_MASK		GENMASK(7, 4)
+#define EXYNOS_7420_HSICPHYTUNE1_TXSRTUNE_DEFAULT	(0x3 << 4)
+#define EXYNOS_7420_HSICPHYTUNE1_TXPRDTUNE_MASK		GENMASK(3, 2)
+#define EXYNOS_7420_HSICPHYTUNE1_TXPRDTUNE_DEFAULT	(0x2 << 2)
+#define EXYNOS_7420_HSICPHYTUNE1_TXRPUTUNE_MASK		GENMASK(1, 0)
+#define EXYNOS_7420_HSICPHYTUNE1_TXRPUTUNE_DEFAULT	0x2
+#define EXYNOS_7420_HSICPHYCTRL1_REFCLKSEL_MASK		(0x3 << 23)
+#define EXYNOS_7420_HSICPHYCTRL1_REFCLKSEL_DEFAULT	(0x2 << 23)
+#define EXYNOS_7420_HSICPHYCTRL1_REFCLKDIV_MASK		(0x7f << 16)
+#define EXYNOS_7420_HSICPHYCTRL1_REFCLKDIV_12		(0x24 << 16)
+#define EXYNOS_7420_HSICPHYCTRL1_SIDDQ			BIT(6)
+#define EXYNOS_7420_HSICPHYCTRL1_FORCESLEEP		BIT(5)
+#define EXYNOS_7420_HSICPHYCTRL1_FORCESUSPEND		BIT(4)
+#define EXYNOS_7420_HSICPHYCTRL1_PHYSWRST		BIT(0)
+#define EXYNOS_7420_HOSTEHCICTRL			0x30
+#define EXYNOS_7420_HOSTEHCICTRL_ENAINCRXALIGN		BIT(29)
+#define EXYNOS_7420_HOSTEHCICTRL_ENAINCR4		BIT(28)
+#define EXYNOS_7420_HOSTEHCICTRL_ENAINCR8		BIT(27)
+#define EXYNOS_7420_HOSTEHCICTRL_ENAINCR16		BIT(26)
+#define EXYNOS_7420_HOSTOVRCURCTL			0x58
+#define EXYNOS_7420_HOSTOVRCURCTL_OVERCUR_SEL		BIT(1)
+#define EXYNOS_7420_HOSTOVRCURCTL_OVER_CURRENT		BIT(0)
+#define EXYNOS_7420_USB_ISOL_HSIC_OFFSET	0x704
+#define EXYNOS_7420_USB_ISOL_HSIC_ENABLE	BIT(1)
+
+static void exynos7420_hsic_configure(struct samsung_usb2_phy_driver *drv)
+{
+	u32 val;
+
+	/*
+	 * Follow the Exynos7420 CAL sequence from Samsung's universal7420
+	 * kernel (drivers/usb/phy/phy-samsung-usb2-cal.c:28-67 at
+	 * cfd6a2f80d15). Release HOSTPHYCTRL0_PHYSWRSTALL before
+	 * configuring HSICPHYCTRL1. Vendor phy-samsung-usb2-cal.c:35-37,
+	 * 74-76 only toggle HOST_CTRL0_PHYSWRSTALL on HOSTPHYCTRL0 and
+	 * do not issue the Exynos5250 PHYSWRST pulse.
+	 */
+	val = readl(drv->reg_phy + EXYNOS_7420_HOSTPHYCTRL0);
+	val &= ~EXYNOS_7420_HOSTPHYCTRL0_PHYSWRSTALL;
+	writel(val, drv->reg_phy + EXYNOS_7420_HOSTPHYCTRL0);
+
+	val = readl(drv->reg_phy + EXYNOS_7420_HSICPHYCTRL1);
+	val &= ~(EXYNOS_7420_HSICPHYCTRL1_REFCLKSEL_MASK |
+		 EXYNOS_7420_HSICPHYCTRL1_REFCLKDIV_MASK |
+		 EXYNOS_7420_HSICPHYCTRL1_SIDDQ |
+		 EXYNOS_7420_HSICPHYCTRL1_FORCESLEEP |
+		 EXYNOS_7420_HSICPHYCTRL1_FORCESUSPEND |
+		 EXYNOS_7420_HSICPHYCTRL1_PHYSWRST);
+	val |= EXYNOS_7420_HSICPHYCTRL1_REFCLKSEL_DEFAULT |
+	       EXYNOS_7420_HSICPHYCTRL1_REFCLKDIV_12;
+	writel(val, drv->reg_phy + EXYNOS_7420_HSICPHYCTRL1);
+
+	val = readl(drv->reg_phy + EXYNOS_7420_HOSTEHCICTRL);
+	val |= EXYNOS_7420_HOSTEHCICTRL_ENAINCRXALIGN |
+	       EXYNOS_7420_HOSTEHCICTRL_ENAINCR4 |
+	       EXYNOS_7420_HOSTEHCICTRL_ENAINCR8 |
+	       EXYNOS_7420_HOSTEHCICTRL_ENAINCR16;
+	writel(val, drv->reg_phy + EXYNOS_7420_HOSTEHCICTRL);
+
+	val = readl(drv->reg_phy + EXYNOS_7420_HSICPHYTUNE1);
+	val &= ~(EXYNOS_7420_HSICPHYTUNE1_TXSRTUNE_MASK |
+		 EXYNOS_7420_HSICPHYTUNE1_TXPRDTUNE_MASK |
+		 EXYNOS_7420_HSICPHYTUNE1_TXRPUTUNE_MASK);
+	val |= EXYNOS_7420_HSICPHYTUNE1_TXSRTUNE_DEFAULT |
+	       EXYNOS_7420_HSICPHYTUNE1_TXPRDTUNE_DEFAULT |
+	       EXYNOS_7420_HSICPHYTUNE1_TXRPUTUNE_DEFAULT;
+	writel(val, drv->reg_phy + EXYNOS_7420_HSICPHYTUNE1);
+
+	/*
+	 * Program HOSTOVRCURCTL after releasing PHYSWRSTALL so the write
+	 * is not lost while the host block is held in reset. Samsung's
+	 * universal7420 driver (drivers/usb/phy/phy-samsung-usb2.c:242-252)
+	 * writes HOSTOVRCURCTL before samsung_exynos5_cal_usb2phy_enable()
+	 * with a REVISIT comment asking to move it below that call. The
+	 * internal HSIC link has no external overcurrent input.
+	 */
+	val = readl(drv->reg_phy + EXYNOS_7420_HOSTOVRCURCTL);
+	val |= EXYNOS_7420_HOSTOVRCURCTL_OVERCUR_SEL |
+	       EXYNOS_7420_HOSTOVRCURCTL_OVER_CURRENT;
+	writel(val, drv->reg_phy + EXYNOS_7420_HOSTOVRCURCTL);
+
+	fsleep(50);
+}
+
+static int exynos7420_hsic_power_on(struct samsung_usb2_phy_instance *inst)
+{
+	struct samsung_usb2_phy_driver *drv = inst->drv;
+	int ret;
+
+	/* Bit 0 in the same register controls the USB3 PHY. */
+	ret = regmap_set_bits(drv->reg_pmu, EXYNOS_7420_USB_ISOL_HSIC_OFFSET,
+			      EXYNOS_7420_USB_ISOL_HSIC_ENABLE);
+	if (ret)
+		return ret;
+
+	fsleep(10);
+	exynos7420_hsic_configure(drv);
+
+	return 0;
+}
+
+static int exynos7420_hsic_power_off(struct samsung_usb2_phy_instance *inst)
+{
+	struct samsung_usb2_phy_driver *drv = inst->drv;
+	void __iomem *host = drv->reg_phy + EXYNOS_7420_HOSTPHYCTRL0;
+	void __iomem *hsic = drv->reg_phy + EXYNOS_7420_HSICPHYCTRL1;
+	u32 host_ctrl = readl(host);
+	u32 hsic_ctrl = readl(hsic);
+	int ret;
+
+	writel(host_ctrl | EXYNOS_7420_HOSTPHYCTRL0_PHYSWRSTALL, host);
+	writel(hsic_ctrl | EXYNOS_7420_HSICPHYCTRL1_SIDDQ |
+	       EXYNOS_7420_HSICPHYCTRL1_FORCESLEEP |
+	       EXYNOS_7420_HSICPHYCTRL1_FORCESUSPEND, hsic);
+
+	ret = regmap_clear_bits(drv->reg_pmu, EXYNOS_7420_USB_ISOL_HSIC_OFFSET,
+				EXYNOS_7420_USB_ISOL_HSIC_ENABLE);
+	if (ret)
+		/*
+		 * The PHY core retains the power reference on error, and
+		 * PHYSWRSTALL may have reset the host/tune/overcurrent
+		 * registers. Re-apply the full power-up sequence.
+		 */
+		exynos7420_hsic_configure(drv);
+
+	return ret;
+}
+
+/* Set the HSIC PLL rate before programming its 48 MHz divider. */
+static const struct samsung_usb2_phy_clk exynos7420_hsic_clks[] = {
+	{ "ahb" },
+	{ "ahb2axi" },
+	{ "axius" },
+	{ "hsic", 480 * MHZ },
+	{ "usbhost", 48 * MHZ },
+	{ "free", 60 * MHZ },
+	{ "hsic_phy", 60 * MHZ },
+};
+
+static const struct samsung_usb2_common_phy exynos7420_phys[] = {
+	{
+		.label		= "hsic",
+		.id		= 0,
+		.power_on	= exynos7420_hsic_power_on,
+		.power_off	= exynos7420_hsic_power_off,
+	},
+};
+
+const struct samsung_usb2_phy_config exynos7420_usb2_phy_config = {
+	.no_vbus		= true,
+	.extra_clks		= exynos7420_hsic_clks,
+	.num_extra_clks		= ARRAY_SIZE(exynos7420_hsic_clks),
+	.ref_rate		= 12 * MHZ,
+	.num_phys		= ARRAY_SIZE(exynos7420_phys),
+	.phys			= exynos7420_phys,
+};
diff --git a/drivers/phy/samsung/phy-samsung-usb2.c b/drivers/phy/samsung/phy-samsung-usb2.c
index 2a24a53..93dd6ce 100644
--- a/drivers/phy/samsung/phy-samsung-usb2.c
+++ b/drivers/phy/samsung/phy-samsung-usb2.c
@@ -295,6 +295,12 @@ static const struct of_device_id samsung_usb2_phy_of_match[] = {
 		.data = &exynos5420_usb2_phy_config,
 	},
 #endif
+#ifdef CONFIG_PHY_EXYNOS7420_USB2
+	{
+		.compatible = "samsung,exynos7420-usb2-phy",
+		.data = &exynos7420_usb2_phy_config,
+	},
+#endif
 #ifdef CONFIG_PHY_S5PV210_USB2
 	{
 		.compatible = "samsung,s5pv210-usb2-phy",
diff --git a/drivers/phy/samsung/phy-samsung-usb2.h b/drivers/phy/samsung/phy-samsung-usb2.h
index 22086b9..61750ad 100644
--- a/drivers/phy/samsung/phy-samsung-usb2.h
+++ b/drivers/phy/samsung/phy-samsung-usb2.h
@@ -81,5 +81,6 @@ extern const struct samsung_usb2_phy_config exynos4210_usb2_phy_config;
 extern const struct samsung_usb2_phy_config exynos4x12_usb2_phy_config;
 extern const struct samsung_usb2_phy_config exynos5250_usb2_phy_config;
 extern const struct samsung_usb2_phy_config exynos5420_usb2_phy_config;
+extern const struct samsung_usb2_phy_config exynos7420_usb2_phy_config;
 extern const struct samsung_usb2_phy_config s5pv210_usb2_phy_config;
 #endif

-- 
2.98.0

