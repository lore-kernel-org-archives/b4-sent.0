From: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
Date: Sat, 19 Dec 2026 01:11:35 +0200
Subject: [PATCH v16 09/70] regulator: add a driver for the MSM8996 Kryo CPU
 cluster LDO
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261219-cpr3-gfx-v16-9-34de6f321794@oss.qualcomm.com>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=9425;
 i=dmitry.baryshkov@oss.qualcomm.com; h=from:subject:message-id;
 bh=qksz77Da2HG0MgF7BwgqfZJnqAuNzLFcIqSVJ16T2gA=;
 b=owEBbQGS/pANAwAKAYs8ij4CKSjVAcsmYgBrJb2o/NvFvn69YDsG5yrdeNZH4RonsB3CP7ayT
 MfUhPNeHSaJATMEAAEKAB0WIQRMcISVXLJjVvC4lX+LPIo+Aiko1QUCayW9qAAKCRCLPIo+Aiko
 1cIAB/0SfJg3ZQ0W8jpMubePG5+qxfVA5lgwGveI0AHapB+6hHCDCb24reizDzfc68tVL+HrC77
 qmJy6w48WoGhZd0xykxX6noHnmV18UGSpl2JpskAmdt5cAevdq2YsFZXKNrNDOburq2Yli18YsH
 nQh+yB6DQeEk2GbQN+IEL/24KqyPNvADZwx2Jil5kQu+5u8C+ggzjgSIWkc9OX5sWB5OtUZW+2a
 JocLNTY3SBlX7KZJ8niEbYW8esx7A+/E7qgnJfrrjxJpE7V6fB/QX7zq+Scn+a9qbF8M6lAsBXR
 s/979gXYs2W9ww1wAdxjplD0VItaxERgoZuVWd53uHXYyaW6
X-Developer-Key: i=dmitry.baryshkov@oss.qualcomm.com; a=openpgp;
 fpr=8F88381DD5C873E4AE487DA5199BF1243632046A
X-Endpoint-Received: by B4 Relay for dmitry.baryshkov@oss.qualcomm.com/default with auth_id=1899
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The LDOs which can supply the MSM8996 CPU clusters have no driver, so the
CPU rail always has to be at the voltage of the most demanding cluster.

Add one. The output follows a 7-bit reference, and bypassing it closes
the block head switch to the rail once the power gate sequencer is idle;
the bypass state is read back from the power gate mode. Probe programs
the LDO, array power mux and power gate delay settings of the vendor
kernel, and drops a cluster the bootloader left on its LDO back to the
rail, as nothing knows the voltage it runs at. When a cluster may use
its LDO is left to the CPU CPR, which knows the rail, the array power
mux and the memory accelerator state. Without the bypass permission
the CPR's requests are no-ops, so warn about a DT lacking it.

Signed-off-by: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
---
 MAINTAINERS                       |   1 +
 drivers/regulator/Kconfig         |  13 +++
 drivers/regulator/Makefile        |   1 +
 drivers/regulator/qcom-kryo-ldo.c | 213 ++++++++++++++++++++++++++++++++++++++
 4 files changed, 228 insertions(+)

diff --git a/MAINTAINERS b/MAINTAINERS
index ee5275471994..fa56305fd424 100644
--- a/MAINTAINERS
+++ b/MAINTAINERS
@@ -23453,6 +23453,7 @@ S:	Maintained
 F:	Documentation/devicetree/bindings/power/avs/qcom,cpr.yaml
 F:	Documentation/devicetree/bindings/regulator/qcom,msm8996-kryo-ldo.yaml
 F:	drivers/pmdomain/qcom/cpr.c
+F:	drivers/regulator/qcom-kryo-ldo.c
 
 QUALCOMM CPUCP MAILBOX DRIVER
 M:	Sibi Sankar <sibi.sankar@oss.qualcomm.com>
diff --git a/drivers/regulator/Kconfig b/drivers/regulator/Kconfig
index aba6a81aedd1..90fee78c1cab 100644
--- a/drivers/regulator/Kconfig
+++ b/drivers/regulator/Kconfig
@@ -1172,6 +1172,19 @@ config REGULATOR_QCOM_PM8008
 	  Select this option to enable support for the voltage regulators in
 	  Qualcomm PM8008 PMICs.
 
+config REGULATOR_QCOM_KRYO_LDO
+	tristate "Qualcomm Kryo CPU cluster LDO driver"
+	depends on ARCH_QCOM || COMPILE_TEST
+	depends on HAS_IOMEM
+	select REGMAP_MMIO
+	default MSM_GCC_8996
+	help
+	  This driver supports the LDOs which can supply a Kryo CPU cluster
+	  from the CPU rail on MSM8996, under the control of the CPU CPR.
+
+	  Say M here if you want to include support for this regulator as
+	  a module. The module will be named "qcom-kryo-ldo".
+
 config REGULATOR_QCOM_REFGEN
 	tristate "Qualcomm REFGEN regulator driver"
 	depends on ARCH_QCOM || COMPILE_TEST
diff --git a/drivers/regulator/Makefile b/drivers/regulator/Makefile
index dbde398ebe46..9f87ca5ddca8 100644
--- a/drivers/regulator/Makefile
+++ b/drivers/regulator/Makefile
@@ -125,6 +125,7 @@ obj-$(CONFIG_REGULATOR_NEX10000UB) += nex10000ub-regulator.o
 obj-$(CONFIG_REGULATOR_QCOM_LABIBB) += qcom-labibb-regulator.o
 obj-$(CONFIG_REGULATOR_QCOM_LCDB) += qcom-lcdb-regulator.o
 obj-$(CONFIG_REGULATOR_QCOM_PM8008) += qcom-pm8008-regulator.o
+obj-$(CONFIG_REGULATOR_QCOM_KRYO_LDO) += qcom-kryo-ldo.o
 obj-$(CONFIG_REGULATOR_QCOM_REFGEN) += qcom-refgen-regulator.o
 obj-$(CONFIG_REGULATOR_QCOM_RPM) += qcom_rpm-regulator.o
 obj-$(CONFIG_REGULATOR_QCOM_RPMH) += qcom-rpmh-regulator.o
diff --git a/drivers/regulator/qcom-kryo-ldo.c b/drivers/regulator/qcom-kryo-ldo.c
new file mode 100644
index 000000000000..bc6ce45e203a
--- /dev/null
+++ b/drivers/regulator/qcom-kryo-ldo.c
@@ -0,0 +1,213 @@
+// SPDX-License-Identifier: GPL-2.0-only
+/*
+ * Copyright (c) Qualcomm Technologies, Inc. and/or its subsidiaries.
+ */
+
+#include <linux/bitfield.h>
+#include <linux/bits.h>
+#include <linux/io.h>
+#include <linux/module.h>
+#include <linux/of.h>
+#include <linux/platform_device.h>
+#include <linux/regmap.h>
+#include <linux/regulator/driver.h>
+#include <linux/regulator/machine.h>
+#include <linux/regulator/of_regulator.h>
+
+#define APC_LDO_VREF_SET		0x08
+#define APC_LDO_VREF			GENMASK(6, 0)
+#define APC_PWR_GATE_MODE		0x18
+#define APC_PWR_GATE_MODE_BHS		BIT(0)
+#define APC_PWR_GATE_DLY		0x28
+#define APC_PWR_GATE_DLY_MASK		GENMASK(11, 0)
+#define APC_LDO_CFG			0x40
+#define APC_APM_CFG			0x50
+#define APC_APM_CFG_MASK		GENMASK(7, 0)
+#define APC_PGSCTL_STS			0x60
+#define APC_PGSCTL_STS_FSM		GENMASK(5, 4)
+
+#define APC_PGS_SWITCH_TIMEOUT_US	10
+
+/**
+ * struct kryo_ldo_data - SoC specific LDO settings
+ * @min_uV:       output at the lowest reference setting
+ * @uV_step:      output change per reference step
+ * @ldo_cfg:      LDO configuration
+ * @apm_cfg:      cluster array power mux configuration
+ * @pwr_gate_dly: power gate sequencer delays
+ */
+struct kryo_ldo_data {
+	unsigned int min_uV;
+	unsigned int uV_step;
+	u32 ldo_cfg;
+	u32 apm_cfg;
+	u32 pwr_gate_dly;
+};
+
+/* Bypassing the LDO closes the block head switch (BHS) to the CPU rail */
+static int kryo_ldo_switch(struct regmap *map, bool bhs)
+{
+	u32 sts;
+	int ret;
+
+	ret = regmap_update_bits(map, APC_PWR_GATE_MODE, APC_PWR_GATE_MODE_BHS,
+				 bhs ? APC_PWR_GATE_MODE_BHS : 0);
+	if (ret)
+		return ret;
+
+	return regmap_read_poll_timeout_atomic(map, APC_PGSCTL_STS, sts,
+					       !(sts & APC_PGSCTL_STS_FSM), 1,
+					       APC_PGS_SWITCH_TIMEOUT_US);
+}
+
+static int kryo_ldo_set_bypass(struct regulator_dev *rdev, bool enable)
+{
+	struct regmap *map = rdev_get_regmap(rdev);
+	int ret;
+
+	ret = kryo_ldo_switch(map, enable);
+	if (ret) {
+		dev_err(&rdev->dev, "switch to %s failed: %d\n",
+			enable ? "BHS" : "LDO", ret);
+		kryo_ldo_switch(map, !enable);
+	}
+
+	return ret;
+}
+
+static int kryo_ldo_get_bypass(struct regulator_dev *rdev, bool *enable)
+{
+	u32 val;
+	int ret;
+
+	ret = regmap_read(rdev_get_regmap(rdev), APC_PWR_GATE_MODE, &val);
+	if (ret)
+		return ret;
+
+	*enable = val & APC_PWR_GATE_MODE_BHS;
+
+	return 0;
+}
+
+static const struct regulator_ops kryo_ldo_ops = {
+	.list_voltage = regulator_list_voltage_linear,
+	.map_voltage = regulator_map_voltage_linear,
+	.set_voltage_sel = regulator_set_voltage_sel_regmap,
+	.get_voltage_sel = regulator_get_voltage_sel_regmap,
+	.set_bypass = kryo_ldo_set_bypass,
+	.get_bypass = kryo_ldo_get_bypass,
+};
+
+static const struct regmap_config kryo_ldo_regmap_config = {
+	.reg_bits = 32,
+	.val_bits = 32,
+	.reg_stride = 4,
+	.max_register = APC_PGSCTL_STS,
+	.fast_io = true,
+};
+
+static int kryo_ldo_probe(struct platform_device *pdev)
+{
+	struct device *dev = &pdev->dev;
+	const struct kryo_ldo_data *data;
+	struct regulator_config config = { };
+	struct regulator_desc *desc;
+	struct regulator_dev *rdev;
+	void __iomem *base;
+	struct regmap *map;
+	u32 val;
+	int ret;
+
+	data = of_device_get_match_data(dev);
+	if (!data)
+		return -EINVAL;
+
+	desc = devm_kzalloc(dev, sizeof(*desc), GFP_KERNEL);
+	if (!desc)
+		return -ENOMEM;
+
+	base = devm_platform_ioremap_resource(pdev, 0);
+	if (IS_ERR(base))
+		return PTR_ERR(base);
+
+	map = devm_regmap_init_mmio(dev, base, &kryo_ldo_regmap_config);
+	if (IS_ERR(map))
+		return PTR_ERR(map);
+
+	desc->name = dev_name(dev);
+	desc->supply_name = "vin";
+	desc->ops = &kryo_ldo_ops;
+	desc->type = REGULATOR_VOLTAGE;
+	desc->owner = THIS_MODULE;
+	desc->min_uV = data->min_uV;
+	desc->uV_step = data->uV_step;
+	desc->n_voltages = FIELD_MAX(APC_LDO_VREF) + 1;
+	desc->vsel_reg = APC_LDO_VREF_SET;
+	desc->vsel_mask = APC_LDO_VREF;
+
+	/*
+	 * Nothing knows the voltage a bootloader left the cluster at, so
+	 * start from the CPU rail.
+	 */
+	ret = regmap_read(map, APC_PWR_GATE_MODE, &val);
+	if (ret)
+		return ret;
+
+	if (!(val & APC_PWR_GATE_MODE_BHS)) {
+		dev_info(dev, "switching the cluster to the CPU rail\n");
+		ret = kryo_ldo_switch(map, true);
+		if (ret)
+			return dev_err_probe(dev, ret,
+					     "failed to switch to the CPU rail\n");
+	}
+
+	regmap_write(map, APC_LDO_CFG, data->ldo_cfg);
+	regmap_update_bits(map, APC_APM_CFG, APC_APM_CFG_MASK, data->apm_cfg);
+	regmap_update_bits(map, APC_PWR_GATE_DLY, APC_PWR_GATE_DLY_MASK,
+			   data->pwr_gate_dly);
+
+	config.dev = dev;
+	config.regmap = map;
+	config.of_node = dev->of_node;
+	config.init_data = of_get_regulator_init_data(dev, dev->of_node, desc);
+	if (!config.init_data)
+		return -ENOMEM;
+
+	if (!(config.init_data->constraints.valid_ops_mask &
+	      REGULATOR_CHANGE_BYPASS))
+		dev_warn(dev, "no regulator-allow-bypass, the cluster stays on the CPU rail\n");
+
+	rdev = devm_regulator_register(dev, desc, &config);
+	if (IS_ERR(rdev))
+		return dev_err_probe(dev, PTR_ERR(rdev),
+				     "failed to register the LDO\n");
+
+	return 0;
+}
+
+static const struct kryo_ldo_data msm8996_kryo_ldo_data = {
+	.min_uV = 325285,
+	.uV_step = 4466,
+	.ldo_cfg = 0xf1f0e471,
+	.apm_cfg = 0,
+	.pwr_gate_dly = 0x101,
+};
+
+static const struct of_device_id kryo_ldo_match_table[] = {
+	{ .compatible = "qcom,msm8996-kryo-ldo", .data = &msm8996_kryo_ldo_data },
+	{ }
+};
+MODULE_DEVICE_TABLE(of, kryo_ldo_match_table);
+
+static struct platform_driver kryo_ldo_driver = {
+	.probe = kryo_ldo_probe,
+	.driver = {
+		.name = "qcom-kryo-ldo",
+		.of_match_table = kryo_ldo_match_table,
+		.probe_type = PROBE_PREFER_ASYNCHRONOUS,
+	},
+};
+module_platform_driver(kryo_ldo_driver);
+
+MODULE_DESCRIPTION("Qualcomm Kryo CPU cluster LDO driver");
+MODULE_LICENSE("GPL");

-- 
2.47.3

