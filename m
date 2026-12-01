From: Ronald Claveau <linux-kernel-dev@aliel.fr>
Date: Tue, 01 Dec 2026 21:12:51 +0100
Subject: [PATCH v6 03/13] soc: amlogic: Add Meson GX HHI system controller
 driver
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261201-meson-drm-create-hdmitx-phy-v6-3-5ccdf57a6cf5@aliel.fr>
References: <20261201-meson-drm-create-hdmitx-phy-v6-0-5ccdf57a6cf5@aliel.fr>
In-Reply-To: <20261201-meson-drm-create-hdmitx-phy-v6-0-5ccdf57a6cf5@aliel.fr>
To: Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Neil Armstrong <neil.armstrong@linaro.org>, 
 Kevin Hilman <khilman@baylibre.com>, Jerome Brunet <jbrunet@baylibre.com>, 
 Martin Blumenstingl <martin.blumenstingl@googlemail.com>, 
 Vinod Koul <vkoul@kernel.org>, Manivannan Sadhasivam <mani@kernel.org>, 
 Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>, 
 Ulf Hansson <ulfh@kernel.org>
Cc: devicetree@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-amlogic@lists.infradead.org, linux-kernel@vger.kernel.org, 
 linux-phy@lists.infradead.org, dri-devel@lists.freedesktop.org, 
 Ronald Claveau <linux-kernel-dev@aliel.fr>, linux-pm@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=4268;
 i=linux-kernel-dev@aliel.fr; h=from:subject:message-id;
 bh=HaSieu6jx4MZRg6GOCITeSl8mFrR6SkXhXM/4vst2vA=;
 b=owGbwMvMwCWm1SvKXP3cUInxtFoSQza/Vvz0snev/l85HiS9Wk1ntoqcv2Nbr8ErtovTjvhNa
 RDnj13fUcrCIMbFICumyNI/1/LEu8tHz3zdo54CM4eVCWQIAxenAEykQ4qR4f41qZTJV44sMd/2
 4ZFj2QWv64Vv5n6+VPamKKnKXfLaxEiGf8aFSf5rRM/PkanbdJjN7Wx8yJJgFdUzr230NthvT5z
 kxwoA
X-Developer-Key: i=linux-kernel-dev@aliel.fr; a=openpgp;
 fpr=DFD863F61375BF917F0012173953305EF1D0EC3E
X-Endpoint-Received: by B4 Relay for linux-kernel-dev@aliel.fr/default with auth_id=744
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The HDMI TX PHY on GXBB, GXL, GXM and G12A SoCs is controlled through
registers of the HHI system controller and has no resources of its
own, so it is not described in the device tree.

Add a driver binding the HHI system controller. It registers the
controller as a PHY provider ("#phy-cells = <0>") and creates an
auxiliary device named after the SoC family, selected from the
SoC-specific compatible. The auxiliary device is bound by the HDMI TX
PHY driver, which creates the PHY with the system controller node as
provider node.

Signed-off-by: Ronald Claveau <linux-kernel-dev@aliel.fr>
---
 drivers/soc/amlogic/Kconfig                | 13 +++++++
 drivers/soc/amlogic/Makefile               |  1 +
 drivers/soc/amlogic/meson-gx-hhi-sysctrl.c | 58 ++++++++++++++++++++++++++++++
 3 files changed, 72 insertions(+)

diff --git a/drivers/soc/amlogic/Kconfig b/drivers/soc/amlogic/Kconfig
index d08e398bdad4..c0d05d92078b 100644
--- a/drivers/soc/amlogic/Kconfig
+++ b/drivers/soc/amlogic/Kconfig
@@ -36,4 +36,17 @@ config MESON_MX_SOCINFO
 	  Meson8b and Meson8m2 SoC family information about the type
 	  and version.
 
+config MESON_GX_HHI_SYSCTRL
+	tristate "Amlogic Meson GX HHI System Controller driver"
+	depends on ARCH_MESON || COMPILE_TEST
+	depends on OF
+	default ARCH_MESON
+	select AUXILIARY_BUS
+	select GENERIC_PHY
+	help
+	  Say yes to enable the HHI system controller driver for
+	  Amlogic Meson GXBB, GXL, GXM and G12 SoCs. It registers
+	  the system controller as the provider of the internal
+	  HDMI TX PHY.
+
 endmenu
diff --git a/drivers/soc/amlogic/Makefile b/drivers/soc/amlogic/Makefile
index c25f835e6a26..b3cc34a5ae57 100644
--- a/drivers/soc/amlogic/Makefile
+++ b/drivers/soc/amlogic/Makefile
@@ -3,3 +3,4 @@ obj-$(CONFIG_MESON_CANVAS) += meson-canvas.o
 obj-$(CONFIG_MESON_CLK_MEASURE) += meson-clk-measure.o
 obj-$(CONFIG_MESON_GX_SOCINFO) += meson-gx-socinfo.o
 obj-$(CONFIG_MESON_MX_SOCINFO) += meson-mx-socinfo.o
+obj-$(CONFIG_MESON_GX_HHI_SYSCTRL) += meson-gx-hhi-sysctrl.o
diff --git a/drivers/soc/amlogic/meson-gx-hhi-sysctrl.c b/drivers/soc/amlogic/meson-gx-hhi-sysctrl.c
new file mode 100644
index 000000000000..d4ef41e422a2
--- /dev/null
+++ b/drivers/soc/amlogic/meson-gx-hhi-sysctrl.c
@@ -0,0 +1,58 @@
+// SPDX-License-Identifier: GPL-2.0+
+/*
+ * Amlogic Meson GX HHI System Controller
+ *
+ * Copyright (C) 2026 Ronald Claveau <linux-kernel-dev@aliel.fr>
+ */
+
+#include <linux/auxiliary_bus.h>
+#include <linux/err.h>
+#include <linux/module.h>
+#include <linux/phy/phy.h>
+#include <linux/platform_device.h>
+
+static int meson_gx_hhi_sysctrl_probe(struct platform_device *pdev)
+{
+	struct phy_provider *phy_provider;
+	struct auxiliary_device *auxdev;
+	const char *phy_aux_name;
+	struct device *dev = &pdev->dev;
+
+	phy_aux_name = device_get_match_data(dev);
+	if (!phy_aux_name)
+		return dev_err_probe(dev, -ENODEV, "missing PHY match data\n");
+
+	phy_provider = devm_of_phy_provider_register(dev, of_phy_simple_xlate);
+	if (IS_ERR(phy_provider))
+		return dev_err_probe(dev, PTR_ERR(phy_provider),
+				     "failed to register PHY provider\n");
+
+	auxdev = devm_auxiliary_device_create(dev, phy_aux_name, NULL);
+	if (!auxdev)
+		return dev_err_probe(dev, -ENOMEM,
+				     "failed to create %s auxiliary device\n",
+				     phy_aux_name);
+
+	return 0;
+}
+
+static const struct of_device_id meson_gx_hhi_sysctrl_of_match[] = {
+	{ .compatible = "amlogic,meson-gxbb-hhi-sysctrl", .data = "gxbb-hdmi-phy" },
+	{ .compatible = "amlogic,meson-gxl-hhi-sysctrl",  .data = "gxl-hdmi-phy" },
+	{ .compatible = "amlogic,meson-g12a-hhi-sysctrl", .data = "g12a-hdmi-phy" },
+	{ /* sentinel */ }
+};
+MODULE_DEVICE_TABLE(of, meson_gx_hhi_sysctrl_of_match);
+
+static struct platform_driver meson_gx_hhi_sysctrl_driver = {
+	.probe = meson_gx_hhi_sysctrl_probe,
+	.driver = {
+		.name = "meson-gx-hhi-sysctrl",
+		.of_match_table = meson_gx_hhi_sysctrl_of_match,
+	},
+};
+module_platform_driver(meson_gx_hhi_sysctrl_driver);
+
+MODULE_AUTHOR("Ronald Claveau <linux-kernel-dev@aliel.fr>");
+MODULE_DESCRIPTION("Amlogic Meson GX HHI System Controller driver");
+MODULE_LICENSE("GPL");

-- 
2.56.1

