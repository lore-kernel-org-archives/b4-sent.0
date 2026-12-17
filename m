From: Lorenzo Golluscio <gollusciolorenzo@gmail.com>
Date: Thu, 17 Dec 2026 14:02:40 +0100
Subject: [PATCH v2 5/8] phy: qcom: add SM8750 M31 eUSB2 HS-PHY driver
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261217-qcom-sm8750-support-v2-5-c3270d36bfa4@gmail.com>
References: <20261217-qcom-sm8750-support-v2-0-c3270d36bfa4@gmail.com>
In-Reply-To: <20261217-qcom-sm8750-support-v2-0-c3270d36bfa4@gmail.com>
To: Sumit Garg <sumit.garg@kernel.org>, u-boot@lists.u-boot-project.org, 
 u-boot-qcom@groups.io
Cc: Tom Rini <trini@konsulko.com>, Lukasz Majewski <lukma@nabladev.com>, 
 Casey Connolly <casey.connolly@linaro.org>, 
 Neil Armstrong <neil.armstrong@linaro.org>, 
 Marek Vasut <marek.vasut+usb@mailbox.org>, 
 Sumit Garg <sumit.garg@oss.qualcomm.com>, Linus Walleij <linusw@kernel.org>, 
 Lorenzo Golluscio <gollusciolorenzo@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797512562; l=8215;
 i=gollusciolorenzo@gmail.com; s=default; h=from:subject:message-id;
 bh=B6kz5NgwBhPWtIWlgNp0YhxqI+904c2XigncNZu599s=;
 b=tWT5rEteXvlLeBo7UzsOWhRv+swBhBQj3svv8T0zseir9FoMwfcRZUsVNVGO9cvVzej9MlO1x
 6XEglP+R0hFBeyaKDA/q3HrtZ5dmJjTen1B410c7h4b4h8JEzuq7Yhi
X-Developer-Key: i=gollusciolorenzo@gmail.com; a=ed25519;
 pk=vjvEHm9EM/iCs/65F4jmg3XrFaZZvYGvZQRkjy5izFE=
X-Endpoint-Received: by B4 Relay for gollusciolorenzo@gmail.com/default with auth_id=1767
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Port the Qualcomm M31 eUSB2 High-Speed PHY driver from mainline Linux
drivers/phy/qualcomm/phy-qcom-m31-eusb2.c for DWC3 USB operation on
Snapdragon SM8750.

Signed-off-by: Lorenzo Golluscio <gollusciolorenzo@gmail.com>
Reviewed-by: Sumit Garg <sumit.garg@oss.qualcomm.com>
---
Changes in v2:
- No code changes. Add Sumit Garg's Reviewed-by.
---
 drivers/phy/qcom/Kconfig              |   7 ++
 drivers/phy/qcom/Makefile             |   1 +
 drivers/phy/qcom/phy-qcom-m31-eusb2.c | 229 ++++++++++++++++++++++++++++++++++
 3 files changed, 237 insertions(+)

diff --git a/drivers/phy/qcom/Kconfig b/drivers/phy/qcom/Kconfig
index 1fdadacc..93cdc358 100644
--- a/drivers/phy/qcom/Kconfig
+++ b/drivers/phy/qcom/Kconfig
@@ -55,6 +55,13 @@ config PHY_QCOM_SNPS_EUSB2
 	  High-Speed PHY driver. This driver supports the Hi-Speed PHY which
 	  is usually paired with Synopsys DWC3 USB IPs on MSM SOCs.
 
+config PHY_QCOM_M31_EUSB2
+	bool "Qualcomm M31 eUSB2 High-Speed PHY"
+	depends on PHY && ARCH_SNAPDRAGON
+	help
+	  Enable this to support the Qualcomm M31 eUSB2 High-Speed PHY driver
+	  found on Snapdragon SM8750 and newer SoCs.
+
 config PHY_QCOM_USB_HS_28NM
 	bool "Qualcomm 28nm High-Speed PHY"
 	depends on PHY && ARCH_SNAPDRAGON
diff --git a/drivers/phy/qcom/Makefile b/drivers/phy/qcom/Makefile
index 714013dc..3c659133 100644
--- a/drivers/phy/qcom/Makefile
+++ b/drivers/phy/qcom/Makefile
@@ -6,5 +6,6 @@ obj-$(CONFIG_PHY_QCOM_QMP_UFS) += phy-qcom-qmp-ufs.o
 obj-$(CONFIG_PHY_QCOM_QUSB2) += phy-qcom-qusb2.o
 obj-$(CONFIG_PHY_QCOM_USB_SNPS_FEMTO_V2) += phy-qcom-snps-femto-v2.o
 obj-$(CONFIG_PHY_QCOM_SNPS_EUSB2) += phy-qcom-snps-eusb2.o
+obj-$(CONFIG_PHY_QCOM_M31_EUSB2) += phy-qcom-m31-eusb2.o
 obj-$(CONFIG_PHY_QCOM_USB_HS_28NM) += phy-qcom-usb-hs-28nm.o
 obj-$(CONFIG_PHY_QCOM_USB_SS) += phy-qcom-usb-ss.o
diff --git a/drivers/phy/qcom/phy-qcom-m31-eusb2.c b/drivers/phy/qcom/phy-qcom-m31-eusb2.c
new file mode 100644
index 00000000..30e1a3fe
--- /dev/null
+++ b/drivers/phy/qcom/phy-qcom-m31-eusb2.c
@@ -0,0 +1,229 @@
+// SPDX-License-Identifier: GPL-2.0-only
+/*
+ * Qualcomm M31 eUSB2 High-Speed PHY driver for U-Boot
+ *
+ * Based on Linux drivers/phy/qualcomm/phy-qcom-m31-eusb2.c
+ * Copyright (c) 2024-2025 Qualcomm Innovation Center, Inc.
+ */
+
+#include <clk.h>
+#include <dm.h>
+#include <dm/device_compat.h>
+#include <generic-phy.h>
+#include <reset.h>
+#include <asm/io.h>
+#include <linux/bitfield.h>
+#include <linux/bitops.h>
+#include <linux/delay.h>
+
+#define USB_PHY_UTMI_CTRL0		0x3c
+#define SLEEPM				BIT(0)
+
+#define USB_PHY_UTMI_CTRL5		0x50
+#define POR				BIT(1)
+
+#define USB_PHY_HS_PHY_CTRL_COMMON0	0x54
+#define PHY_ENABLE			BIT(0)
+#define SIDDQ_SEL			BIT(1)
+#define SIDDQ				BIT(2)
+#define FSEL				GENMASK(6, 4)
+#define FSEL_38_4_MHZ_VAL		0x6
+
+#define USB_PHY_HS_PHY_CTRL2		0x64
+#define USB2_SUSPEND_N			BIT(2)
+#define USB2_SUSPEND_N_SEL		BIT(3)
+
+#define USB_PHY_CFG0			0x94
+#define UTMI_PHY_CMN_CTRL_OVERRIDE_EN	BIT(1)
+
+#define USB_PHY_FSEL_SEL		0xb8
+#define FSEL_SEL			BIT(0)
+
+#define USB_PHY_CFG1			0x154
+#define PLL_EN				BIT(0)
+
+#define USB_PHY_XCFGI_7_0		0x15c
+#define PLL_LOCK_TIME			GENMASK(1, 0)
+
+#define USB_PHY_XCFGI_31_24		0x168
+#define HSTX_SLEW			GENMASK(2, 0)
+
+#define USB_PHY_XCFGI_39_32		0x16c
+#define HSTX_PE				GENMASK(3, 2)
+
+#define USB_PHY_XCFGI_71_64		0x17c
+#define HSTX_SWING			GENMASK(3, 0)
+
+struct m31_phy_tbl_entry {
+	u32 off;
+	u32 mask;
+	u32 val;
+};
+
+#define M31_EUSB_PHY_INIT_CFG(o, b, v)	{ .off = (o), .mask = (b), .val = (v) }
+
+static const struct m31_phy_tbl_entry m31_eusb2_setup_tbl[] = {
+	M31_EUSB_PHY_INIT_CFG(USB_PHY_CFG0, UTMI_PHY_CMN_CTRL_OVERRIDE_EN, 1),
+	M31_EUSB_PHY_INIT_CFG(USB_PHY_UTMI_CTRL5, POR, 1),
+	M31_EUSB_PHY_INIT_CFG(USB_PHY_HS_PHY_CTRL_COMMON0, PHY_ENABLE, 1),
+	M31_EUSB_PHY_INIT_CFG(USB_PHY_CFG1, PLL_EN, 0),
+	M31_EUSB_PHY_INIT_CFG(USB_PHY_FSEL_SEL, FSEL_SEL, 1),
+};
+
+static const struct m31_phy_tbl_entry m31_eusb2_override_tbl[] = {
+	M31_EUSB_PHY_INIT_CFG(USB_PHY_XCFGI_39_32, HSTX_PE, 0),
+	M31_EUSB_PHY_INIT_CFG(USB_PHY_XCFGI_71_64, HSTX_SWING, 7),
+	M31_EUSB_PHY_INIT_CFG(USB_PHY_XCFGI_31_24, HSTX_SLEW, 0),
+	M31_EUSB_PHY_INIT_CFG(USB_PHY_XCFGI_7_0, PLL_LOCK_TIME, 0),
+};
+
+static const struct m31_phy_tbl_entry m31_eusb2_reset_tbl[] = {
+	M31_EUSB_PHY_INIT_CFG(USB_PHY_HS_PHY_CTRL2, USB2_SUSPEND_N_SEL, 1),
+	M31_EUSB_PHY_INIT_CFG(USB_PHY_HS_PHY_CTRL2, USB2_SUSPEND_N, 1),
+	M31_EUSB_PHY_INIT_CFG(USB_PHY_UTMI_CTRL0, SLEEPM, 1),
+	M31_EUSB_PHY_INIT_CFG(USB_PHY_HS_PHY_CTRL_COMMON0, SIDDQ_SEL, 1),
+	M31_EUSB_PHY_INIT_CFG(USB_PHY_HS_PHY_CTRL_COMMON0, SIDDQ, 0),
+	M31_EUSB_PHY_INIT_CFG(USB_PHY_UTMI_CTRL5, POR, 0),
+	M31_EUSB_PHY_INIT_CFG(USB_PHY_HS_PHY_CTRL2, USB2_SUSPEND_N_SEL, 0),
+	M31_EUSB_PHY_INIT_CFG(USB_PHY_CFG0, UTMI_PHY_CMN_CTRL_OVERRIDE_EN, 0),
+};
+
+struct qcom_m31_eusb2_priv {
+	void __iomem *base;
+	struct clk *ref_clk;
+	struct reset_ctl_bulk resets;
+};
+
+static int m31_eusb2_write_readback(void __iomem *base, u32 offset,
+				    u32 mask, u32 val)
+{
+	u32 tmp;
+
+	tmp = readl(base + offset);
+	tmp &= ~mask;
+	writel(tmp | val, base + offset);
+
+	tmp = readl(base + offset) & mask;
+	if (tmp != val) {
+		pr_err("m31-eusb2: write %#x to %#x failed (read %#x)\n",
+		       val, offset, tmp);
+		return -EINVAL;
+	}
+
+	return 0;
+}
+
+static int m31_eusb2_write_seq(void __iomem *base,
+			       const struct m31_phy_tbl_entry *tbl,
+			       size_t num)
+{
+	size_t i;
+	int ret;
+
+	for (i = 0; i < num; i++, tbl++) {
+		ret = m31_eusb2_write_readback(base, tbl->off, tbl->mask,
+					       tbl->val << __ffs(tbl->mask));
+		if (ret)
+			return ret;
+	}
+
+	return 0;
+}
+
+static int qcom_m31_eusb2_power_on(struct phy *phy)
+{
+	struct qcom_m31_eusb2_priv *priv = dev_get_priv(phy->dev);
+	int ret;
+
+	ret = clk_prepare_enable(priv->ref_clk);
+	if (ret)
+		return ret;
+
+	ret = reset_assert_bulk(&priv->resets);
+	if (ret)
+		goto err_clk;
+	udelay(5);
+	ret = reset_deassert_bulk(&priv->resets);
+	if (ret)
+		goto err_clk;
+
+	ret = m31_eusb2_write_seq(priv->base, m31_eusb2_setup_tbl,
+				  ARRAY_SIZE(m31_eusb2_setup_tbl));
+	if (ret)
+		goto err_clk;
+
+	ret = m31_eusb2_write_readback(priv->base, USB_PHY_HS_PHY_CTRL_COMMON0,
+				       FSEL, FIELD_PREP(FSEL, FSEL_38_4_MHZ_VAL));
+	if (ret)
+		goto err_clk;
+
+	ret = m31_eusb2_write_seq(priv->base, m31_eusb2_override_tbl,
+				  ARRAY_SIZE(m31_eusb2_override_tbl));
+	if (ret)
+		goto err_clk;
+
+	ret = m31_eusb2_write_seq(priv->base, m31_eusb2_reset_tbl,
+				  ARRAY_SIZE(m31_eusb2_reset_tbl));
+	if (ret)
+		goto err_clk;
+
+	return 0;
+
+err_clk:
+	clk_disable_unprepare(priv->ref_clk);
+	return ret;
+}
+
+static int qcom_m31_eusb2_power_off(struct phy *phy)
+{
+	struct qcom_m31_eusb2_priv *priv = dev_get_priv(phy->dev);
+
+	reset_assert_bulk(&priv->resets);
+	clk_disable_unprepare(priv->ref_clk);
+
+	return 0;
+}
+
+static int qcom_m31_eusb2_probe(struct udevice *dev)
+{
+	struct qcom_m31_eusb2_priv *priv = dev_get_priv(dev);
+	int ret;
+
+	priv->base = dev_read_addr_ptr(dev);
+	if (!priv->base)
+		return -EINVAL;
+
+	priv->ref_clk = devm_clk_get(dev, "ref");
+	if (IS_ERR(priv->ref_clk)) {
+		ret = PTR_ERR(priv->ref_clk);
+		dev_err(dev, "failed to get ref clk (%d)\n", ret);
+		return ret;
+	}
+
+	ret = reset_get_bulk(dev, &priv->resets);
+	if (ret < 0) {
+		dev_err(dev, "failed to get resets (%d)\n", ret);
+		return ret;
+	}
+
+	return 0;
+}
+
+static const struct phy_ops qcom_m31_eusb2_ops = {
+	.power_on = qcom_m31_eusb2_power_on,
+	.power_off = qcom_m31_eusb2_power_off,
+};
+
+static const struct udevice_id qcom_m31_eusb2_ids[] = {
+	{ .compatible = "qcom,sm8750-m31-eusb2-phy" },
+	{ }
+};
+
+U_BOOT_DRIVER(qcom_m31_eusb2_phy) = {
+	.name = "qcom-m31-eusb2-hsphy",
+	.id = UCLASS_PHY,
+	.of_match = qcom_m31_eusb2_ids,
+	.ops = &qcom_m31_eusb2_ops,
+	.probe = qcom_m31_eusb2_probe,
+	.priv_auto = sizeof(struct qcom_m31_eusb2_priv),
+};

-- 
2.56.1

