From: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
Date: Sun, 13 Dec 2026 14:04:57 +0530
Subject: [PATCH 5/6] soc: mediatek: Add the MT6983 MCUPM timesync
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-aries-scp-v1-5-c971ecd4f07f@yahoo.com>
References: <20261213-aries-scp-v1-0-c971ecd4f07f@yahoo.com>
In-Reply-To: <20261213-aries-scp-v1-0-c971ecd4f07f@yahoo.com>
To: Jassi Brar <jassisinghbrar@gmail.com>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 Jjian Zhou <Jjian.Zhou@mediatek.com>, Jonathan Cameron <jic23@kernel.org>, 
 David Lechner <dlechner@baylibre.com>, 
 =?utf-8?q?Nuno_S=C3=A1?= <nuno.sa@analog.com>, 
 Andy Shevchenko <andy@kernel.org>
Cc: linux-kernel@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, linux-mediatek@lists.infradead.org, 
 linux-iio@vger.kernel.org, phone-devel@vger.kernel.org, 
 Venkat Yadlapati <venkat.yadlapati@yahoo.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797150893; l=6888;
 i=venkat.yadlapati@yahoo.com; s=20261023; h=from:subject:message-id;
 bh=wuzPtesZ1MXXn+Wg4WokHCt3HLYzq7FoT8sx7H+nBRM=;
 b=4puuNeHSUbSZCG9l4fwkyk4LTsbF9vNWmlv1ORZNE0VfBDfNUP+H2/h1GjHvWrle/KUGRWX8d
 R7MejGBdxEvDxFvob3sKtpXGyRNO7TY4NC/qnkI/FaJFpgtMLlhyQ0W
X-Developer-Key: i=venkat.yadlapati@yahoo.com; a=ed25519;
 pk=e8KStCtEMvUP1Se/riB/KVnDAQFEVR2Dw2PcuA8/eME=
X-Endpoint-Received: by B4 Relay for venkat.yadlapati@yahoo.com/20261023 with auth_id=1303
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The firmware of the CPU power management microcontroller (MCUPM) of the
MT6983 (Dimensity 9000) uses a reference of the kernel timer to
initialize CPU idle support and synchronize its timestamps.

Publish the reference in the shared SRAM before the PSCI CPU idle
initcall.

Signed-off-by: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
---
 MAINTAINERS                               |  10 +++
 drivers/soc/mediatek/Kconfig              |   9 ++
 drivers/soc/mediatek/Makefile             |   1 +
 drivers/soc/mediatek/mtk-mcupm-timesync.c | 132 ++++++++++++++++++++++++++++++
 4 files changed, 152 insertions(+)

diff --git a/MAINTAINERS b/MAINTAINERS
index a6474e59d1e5..66693527f57c 100644
--- a/MAINTAINERS
+++ b/MAINTAINERS
@@ -17488,6 +17488,16 @@ L:	netdev@vger.kernel.org
 S:	Supported
 F:	drivers/net/wwan/t7xx/
 
+MEDIATEK TINYSYS SCP DRIVER
+M:	Venkat Yadlapati <venkat.yadlapati@yahoo.com>
+L:	linux-mediatek@lists.infradead.org (moderated for non-subscribers)
+S:	Maintained
+F:	Documentation/devicetree/bindings/soc/mediatek/mediatek,mt6983-mcupm-timesync.yaml
+F:	Documentation/devicetree/bindings/soc/mediatek/mediatek,tinysys-scp.yaml
+F:	drivers/soc/mediatek/mtk-mcupm-timesync.c
+F:	drivers/soc/mediatek/mtk-tinysys-scp.c
+F:	include/linux/soc/mediatek/mtk-tinysys-scp.h
+
 MEDIATEK USB3 DRD IP DRIVER
 M:	Chunfeng Yun <chunfeng.yun@mediatek.com>
 L:	linux-usb@vger.kernel.org
diff --git a/drivers/soc/mediatek/Kconfig b/drivers/soc/mediatek/Kconfig
index 152f2fb65b8d..645c1e66bd49 100644
--- a/drivers/soc/mediatek/Kconfig
+++ b/drivers/soc/mediatek/Kconfig
@@ -56,6 +56,15 @@ config MTK_INFRACFG
 	  INFRACFG controller contains various infrastructure registers not
 	  directly associated to any device.
 
+config MTK_MCUPM_TIMESYNC
+	bool "MediaTek MCUPM timer synchronization"
+	depends on ARM64 && ARM_ARCH_TIMER
+	help
+	  Publish the kernel timer reference to the CPU power management
+	  microcontroller (MCUPM) on MT6983. Its firmware uses the reference
+	  to initialize CPU idle support and synchronize its timestamps, and
+	  needs it before the PSCI CPU idle states are used.
+
 config MTK_PMIC_WRAP
 	tristate "MediaTek PMIC Wrapper Support"
 	depends on RESET_CONTROLLER
diff --git a/drivers/soc/mediatek/Makefile b/drivers/soc/mediatek/Makefile
index a4d9ca5ad897..13d41042836a 100644
--- a/drivers/soc/mediatek/Makefile
+++ b/drivers/soc/mediatek/Makefile
@@ -4,6 +4,7 @@ obj-$(CONFIG_MTK_TINYSYS_SCP) += mtk-tinysys-scp.o
 obj-$(CONFIG_MTK_DEVAPC) += mtk-devapc.o
 obj-$(CONFIG_MTK_DVFSRC) += mtk-dvfsrc.o
 obj-$(CONFIG_MTK_INFRACFG) += mtk-infracfg.o
+obj-$(CONFIG_MTK_MCUPM_TIMESYNC) += mtk-mcupm-timesync.o
 obj-$(CONFIG_MTK_PMIC_WRAP) += mtk-pmic-wrap.o
 obj-$(CONFIG_MTK_REGULATOR_COUPLER) += mtk-regulator-coupler.o
 obj-$(CONFIG_MTK_MMSYS) += mtk-mmsys.o
diff --git a/drivers/soc/mediatek/mtk-mcupm-timesync.c b/drivers/soc/mediatek/mtk-mcupm-timesync.c
new file mode 100644
index 000000000000..b019aeb13c59
--- /dev/null
+++ b/drivers/soc/mediatek/mtk-mcupm-timesync.c
@@ -0,0 +1,132 @@
+// SPDX-License-Identifier: GPL-2.0-only
+#include <clocksource/arm_arch_timer.h>
+#include <linux/bitfield.h>
+#include <linux/devm-helpers.h>
+#include <linux/io.h>
+#include <linux/mod_devicetable.h>
+#include <linux/platform_device.h>
+#include <linux/pm.h>
+#include <linux/sched/clock.h>
+#include <linux/slab.h>
+
+#define MCUPM_TICK_HI		0x00
+#define MCUPM_TICK_LO		0x04
+#define MCUPM_NS_HI		0x08
+#define MCUPM_NS_LO		0x0c
+#define MCUPM_TIME_FROZEN	BIT(31)
+#define MCUPM_TIME_VERSION	GENMASK(30, 28)
+#define MCUPM_TIME_HIGH_WORD	GENMASK(27, 0)
+
+#define MCUPM_REFRESH_INTERVAL	(30 * 60 * HZ)
+
+struct mtk_mcupm_timesync {
+	void __iomem *base;
+	struct delayed_work work;
+	u32 version;
+};
+
+static void mtk_mcupm_publish_time(struct mtk_mcupm_timesync *sync, bool frozen)
+{
+	unsigned long flags;
+	u64 tick, ns;
+	u32 header;
+
+	local_irq_save(flags);
+	tick = arch_timer_read_counter();
+	ns = sched_clock();
+	local_irq_restore(flags);
+
+	sync->version = (sync->version + 1) & FIELD_MAX(MCUPM_TIME_VERSION);
+	header = FIELD_PREP(MCUPM_TIME_VERSION, sync->version);
+	if (frozen)
+		header |= MCUPM_TIME_FROZEN;
+
+	/* Firmware reads the pair when the headers in both high words match. */
+	writel((upper_32_bits(tick) & MCUPM_TIME_HIGH_WORD) | header,
+	       sync->base + MCUPM_TICK_HI);
+	writel(lower_32_bits(tick), sync->base + MCUPM_TICK_LO);
+	writel(lower_32_bits(ns), sync->base + MCUPM_NS_LO);
+	writel((upper_32_bits(ns) & MCUPM_TIME_HIGH_WORD) | header,
+	       sync->base + MCUPM_NS_HI);
+}
+
+static void mtk_mcupm_refresh(struct mtk_mcupm_timesync *sync)
+{
+	mtk_mcupm_publish_time(sync, false);
+	queue_delayed_work(system_freezable_wq, &sync->work, MCUPM_REFRESH_INTERVAL);
+}
+
+static void mtk_mcupm_sync_work(struct work_struct *work)
+{
+	struct mtk_mcupm_timesync *sync =
+		container_of(to_delayed_work(work), struct mtk_mcupm_timesync, work);
+
+	mtk_mcupm_refresh(sync);
+}
+
+static int mtk_mcupm_timesync_suspend(struct device *dev)
+{
+	struct mtk_mcupm_timesync *sync = dev_get_drvdata(dev);
+
+	cancel_delayed_work_sync(&sync->work);
+	mtk_mcupm_publish_time(sync, true);
+
+	return 0;
+}
+
+static int mtk_mcupm_timesync_resume(struct device *dev)
+{
+	mtk_mcupm_refresh(dev_get_drvdata(dev));
+
+	return 0;
+}
+
+static DEFINE_SIMPLE_DEV_PM_OPS(mtk_mcupm_timesync_pm_ops,
+				mtk_mcupm_timesync_suspend, mtk_mcupm_timesync_resume);
+
+static int mtk_mcupm_timesync_probe(struct platform_device *pdev)
+{
+	struct device *dev = &pdev->dev;
+	struct mtk_mcupm_timesync *sync;
+	int ret;
+
+	sync = devm_kzalloc_obj(dev, *sync);
+	if (!sync)
+		return -ENOMEM;
+
+	sync->base = devm_platform_ioremap_resource(pdev, 0);
+	if (IS_ERR(sync->base))
+		return PTR_ERR(sync->base);
+
+	ret = devm_delayed_work_autocancel(dev, &sync->work, mtk_mcupm_sync_work);
+	if (ret)
+		return ret;
+
+	platform_set_drvdata(pdev, sync);
+	sync->version = FIELD_GET(MCUPM_TIME_VERSION, readl(sync->base + MCUPM_NS_HI));
+	mtk_mcupm_refresh(sync);
+
+	return 0;
+}
+
+static const struct of_device_id mtk_mcupm_timesync_of_match[] = {
+	{ .compatible = "mediatek,mt6983-mcupm-timesync" },
+	{ }
+};
+
+static struct platform_driver mtk_mcupm_timesync_driver = {
+	.probe = mtk_mcupm_timesync_probe,
+	.driver = {
+		.name = "mtk-mcupm-timesync",
+		.of_match_table = mtk_mcupm_timesync_of_match,
+		.pm = pm_sleep_ptr(&mtk_mcupm_timesync_pm_ops),
+	},
+};
+
+static int __init mtk_mcupm_timesync_init(void)
+{
+	return platform_driver_register(&mtk_mcupm_timesync_driver);
+}
+
+/* The firmware needs a timer reference before the PSCI cpuidle initcall. */
+arch_initcall(mtk_mcupm_timesync_init);

-- 
2.56.1

