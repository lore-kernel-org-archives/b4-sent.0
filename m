From: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
Date: Sat, 19 Dec 2026 01:12:07 +0200
Subject: [PATCH v16 41/70] pmdomain: qcom: add the SDM630 GFX CPR4 driver
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261219-cpr3-gfx-v16-41-34de6f321794@oss.qualcomm.com>
References: <20261219-cpr3-gfx-v16-0-34de6f321794@oss.qualcomm.com>
In-Reply-To: <20261219-cpr3-gfx-v16-0-34de6f321794@oss.qualcomm.com>
To: Rob Clark <robin.clark@oss.qualcomm.com>, Sean Paul <sean@poorly.run>, 
 Konrad Dybcio <konradybcio@kernel.org>, 
 Akhil P Oommen <akhilpo@oss.qualcomm.com>, 
 Dmitry Baryshkov <lumag@kernel.org>, 
 Abhinav Kumar <abhinav.kumar@linux.dev>, 
 Jessica Zhang <jesszhan0024@gmail.com>, 
 Marijn Suijten <marijn.suijten@somainline.org>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>, 
 Jordan Crouse <jordan@cosmicpenguin.net>, 
 Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Liam Girdwood <lgirdwood@gmail.com>, 
 Mark Brown <broonie@kernel.org>, Oleksij Rempel <o.rempel@pengutronix.de>, 
 Jon Hunter <jonathanh@nvidia.com>, 
 Romain Gantois <romain.gantois@bootlin.com>, 
 Robert Marko <robimarko@gmail.com>, Bjorn Andersson <andersson@kernel.org>, 
 Lee Jones <lee@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Stephen Boyd <sboyd@kernel.org>, Brian Masney <bmasney+clk@redhat.com>, 
 Jerome Brunet <jbrunet+clk@baylibre.com>, Ulf Hansson <ulfh@kernel.org>, 
 Viresh Kumar <viresh.kumar@linaro.org>, 
 "Rafael J. Wysocki" <rafael@kernel.org>, 
 Zhongqiu Han <zhongqiu.han@oss.qualcomm.com>, 
 Ilia Lin <ilia.lin@kernel.org>, Harry Austen <hpausten@protonmail.com>, 
 Yassine Oudjana <y.oudjana@protonmail.com>
Cc: linux-arm-msm@vger.kernel.org, dri-devel@lists.freedesktop.org, 
 freedreno@lists.freedesktop.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-pm@vger.kernel.org, mfd@lists.linux.dev, 
 linux-clk@vger.kernel.org, Krzysztof Kozlowski <krzk@kernel.org>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=6794;
 i=dmitry.baryshkov@oss.qualcomm.com; h=from:subject:message-id;
 bh=QisbfguSU9okE8ptZpCvRjV4D0szoIqQRWMZNcADVto=;
 b=owEBbQGS/pANAwAKAYs8ij4CKSjVAcsmYgBrJb25rgfBXgRjKvHPK2txBQJQxK0ghlX9eHe2y
 38U7sKEotaJATMEAAEKAB0WIQRMcISVXLJjVvC4lX+LPIo+Aiko1QUCayW9uQAKCRCLPIo+Aiko
 1amCB/9gkT3D1U4aVxG91yNsp8DUDNdn8ixyP9oJJEWnv04bJEhcNpF8TyKq/Qx6ff9MTO2CAkU
 vavOTX1i9DO0enoDBV7DAJoqreM4+kGHv2VRkJAUiO5a0cCIvctGAz6ZkzqocqXuIJ/TopWZJ3u
 6ov4zvZs0mE/KzLr6mrbEC8BW5KQQmGAeSMXMWtvE97OvGbWHW6+AF7XEd+/GgQ5YgjFksnnICz
 TXWYhoobnLdkP/7YuyFMX6I/hewz5HwpiWNkP9GBxmGTqATDq7RXJo5vev7+xPag3VPtdyp6gs3
 VVa0OgQFSWdeKhSsnpi9QZ3FW8EO4V74ZdYcyije1dM2DVwc
X-Developer-Key: i=dmitry.baryshkov@oss.qualcomm.com; a=openpgp;
 fpr=8F88381DD5C873E4AE487DA5199BF1243632046A
X-Endpoint-Received: by B4 Relay for dmitry.baryshkov@oss.qualcomm.com/default with auth_id=1899
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

On SDM630 and SDM660 the GPU has no separate rail. It runs from
VDD_CX, and at the lowest GPU levels its memories need the low-voltage
accelerator setting. The vendor kernel switches this setting from the
GFX CPR driver around each voltage change. With the GPU voting CX
directly, nothing switches it.

Add a driver for the GFX CPR4 controller: a power domain whose parent
is CX. Its performance levels require CX levels through the OPP table,
and on the way it switches the selector bit in the TCSR. genpd raises
the parent before calling the child when the level goes up, and lowers
it after the child when the level goes down, which is the order the
setting needs. A dropped vote leaves the setting alone, since nothing
runs from the rail then. The controller itself is not touched, because
the vendor kernel runs it open loop while the GPU runs from the head
switch.

Signed-off-by: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
---
 drivers/pmdomain/qcom/Kconfig    |  16 +++++
 drivers/pmdomain/qcom/Makefile   |   1 +
 drivers/pmdomain/qcom/cpr4-gfx.c | 136 +++++++++++++++++++++++++++++++++++++++
 3 files changed, 153 insertions(+)

diff --git a/drivers/pmdomain/qcom/Kconfig b/drivers/pmdomain/qcom/Kconfig
index a2b6d8ba24d5..da1669f05725 100644
--- a/drivers/pmdomain/qcom/Kconfig
+++ b/drivers/pmdomain/qcom/Kconfig
@@ -39,6 +39,22 @@ config QCOM_CPR3_GFX
 	  in step with it, and lowers it further in closed loop when the
 	  controller clocks and interrupt are described.
 
+config QCOM_CPR4_GFX
+	tristate "Qualcomm Core Power Reduction v4 (GFX) driver"
+	depends on ARCH_QCOM || COMPILE_TEST
+	depends on HAS_IOMEM
+	default SDM_GPUCC_660
+	select MFD_SYSCON
+	select PM_GENERIC_DOMAINS
+	select PM_GENERIC_DOMAINS_OF
+	select PM_OPP
+	help
+	  Say Y here to enable support for the CPR4 driver for the GPU power
+	  rail on SDM630/SDM660-family SoCs. There the GPU runs from VDD_CX
+	  and the GFX memories need a different accelerator setting at low
+	  and high voltage levels; the driver votes the level on VDD_CX and
+	  switches the setting around the voltage change.
+
 config QCOM_CPRH
 	tristate "Qualcomm Core Power Reduction Hardened (CPRh) support"
 	depends on (ARCH_QCOM || COMPILE_TEST) && HAS_IOMEM
diff --git a/drivers/pmdomain/qcom/Makefile b/drivers/pmdomain/qcom/Makefile
index 91a5576b1fde..7b0f5d38da09 100644
--- a/drivers/pmdomain/qcom/Makefile
+++ b/drivers/pmdomain/qcom/Makefile
@@ -3,5 +3,6 @@ obj-$(CONFIG_QCOM_CPR_COMMON)	+= cpr-common.o
 obj-$(CONFIG_QCOM_CPR)		+= cpr.o
 obj-$(CONFIG_QCOM_CPR3_GFX)	+= cpr3-gfx.o
 obj-$(CONFIG_QCOM_CPRH)		+= cprh.o
+obj-$(CONFIG_QCOM_CPR4_GFX)	+= cpr4-gfx.o
 obj-$(CONFIG_QCOM_RPMPD)	+= rpmpd.o
 obj-$(CONFIG_QCOM_RPMHPD)	+= rpmhpd.o
diff --git a/drivers/pmdomain/qcom/cpr4-gfx.c b/drivers/pmdomain/qcom/cpr4-gfx.c
new file mode 100644
index 000000000000..b88c6538c683
--- /dev/null
+++ b/drivers/pmdomain/qcom/cpr4-gfx.c
@@ -0,0 +1,136 @@
+// SPDX-License-Identifier: GPL-2.0-only
+/*
+ * Copyright (c) Qualcomm Technologies, Inc. and/or its subsidiaries.
+ */
+
+#include <linux/mfd/syscon.h>
+#include <linux/mod_devicetable.h>
+#include <linux/module.h>
+#include <linux/platform_device.h>
+#include <linux/pm_domain.h>
+#include <linux/pm_runtime.h>
+#include <linux/regmap.h>
+
+#define GFX_MEM_ACC_SEL_LOW_VOLTAGE	BIT(0)
+
+/**
+ * struct gfx_mem_acc_desc - SoC specific memory accelerator settings
+ * @reg:         offset of the selector in the TCSR
+ * @low_voltage: per performance state, starting from 1: whether the GFX
+ *               memories need the low voltage setting
+ * @num_levels:  number of entries in @low_voltage
+ */
+struct gfx_mem_acc_desc {
+	unsigned int reg;
+	const bool *low_voltage;
+	unsigned int num_levels;
+};
+
+struct gfx_mem_acc {
+	struct generic_pm_domain pd;
+	struct regmap *tcsr;
+	const struct gfx_mem_acc_desc *desc;
+};
+
+static int gfx_mem_acc_set_performance_state(struct generic_pm_domain *pd,
+					     unsigned int state)
+{
+	struct gfx_mem_acc *acc = container_of(pd, struct gfx_mem_acc, pd);
+
+	/* Nothing runs from the rail without a vote, keep the last setting */
+	if (!state)
+		return 0;
+
+	if (state > acc->desc->num_levels)
+		return -EINVAL;
+
+	return regmap_assign_bits(acc->tcsr, acc->desc->reg,
+				  GFX_MEM_ACC_SEL_LOW_VOLTAGE,
+				  acc->desc->low_voltage[state - 1]);
+}
+
+static int gfx_mem_acc_probe(struct platform_device *pdev)
+{
+	struct device *dev = &pdev->dev;
+	struct gfx_mem_acc *acc;
+	int ret;
+
+	/* The rail is the parent domain, the levels are voted on it */
+	if (!dev->pm_domain)
+		return dev_err_probe(dev, -ENODEV, "no parent power domain\n");
+
+	acc = devm_kzalloc(dev, sizeof(*acc), GFP_KERNEL);
+	if (!acc)
+		return -ENOMEM;
+
+	acc->desc = of_device_get_match_data(dev);
+	if (!acc->desc)
+		return -EINVAL;
+
+	acc->tcsr = syscon_regmap_lookup_by_phandle(dev->of_node, "acc-syscon");
+	if (IS_ERR(acc->tcsr))
+		return dev_err_probe(dev, PTR_ERR(acc->tcsr),
+				     "failed to get the TCSR regmap\n");
+
+	ret = devm_pm_runtime_enable(dev);
+	if (ret)
+		return ret;
+
+	acc->pd.name = dev_name(dev);
+	acc->pd.set_performance_state = gfx_mem_acc_set_performance_state;
+
+	ret = pm_genpd_init(&acc->pd, NULL, true);
+	if (ret)
+		return ret;
+
+	ret = pm_genpd_add_subdomain(pd_to_genpd(dev->pm_domain), &acc->pd);
+	if (ret)
+		goto err_remove_genpd;
+
+	ret = of_genpd_add_provider_simple(dev->of_node, &acc->pd);
+	if (ret)
+		goto err_remove_subdomain;
+
+	return 0;
+
+err_remove_subdomain:
+	pm_genpd_remove_subdomain(pd_to_genpd(dev->pm_domain), &acc->pd);
+err_remove_genpd:
+	pm_genpd_remove(&acc->pd);
+
+	return ret;
+}
+
+static const bool sdm630_gfx_mem_acc_low_voltage[] = {
+	true, true, true, false, false, false, false,
+};
+
+static const struct gfx_mem_acc_desc sdm630_gfx_mem_acc = {
+	.reg = 0xf004,
+	.low_voltage = sdm630_gfx_mem_acc_low_voltage,
+	.num_levels = ARRAY_SIZE(sdm630_gfx_mem_acc_low_voltage),
+};
+
+static const struct of_device_id gfx_mem_acc_match[] = {
+	{ .compatible = "qcom,sdm630-cpr4-gfx", .data = &sdm630_gfx_mem_acc },
+	{ }
+};
+MODULE_DEVICE_TABLE(of, gfx_mem_acc_match);
+
+static struct platform_driver gfx_mem_acc_driver = {
+	.probe = gfx_mem_acc_probe,
+	.driver = {
+		.name = "qcom-cpr4-gfx",
+		.of_match_table = gfx_mem_acc_match,
+		.suppress_bind_attrs = true,
+	},
+};
+
+static int __init gfx_mem_acc_init(void)
+{
+	return platform_driver_register(&gfx_mem_acc_driver);
+}
+module_init(gfx_mem_acc_init);
+
+MODULE_DESCRIPTION("SDM630/SDM660 GFX Core Power Reduction (CPR4) driver");
+MODULE_LICENSE("GPL");

-- 
2.47.3

