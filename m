From: Albert Wong <nanami@yosoro.hk>
Date: Fri, 01 Jan 2027 18:14:24 +0800
Subject: [PATCH 2/3] iio: adc: canaan-k230: Add Canaan Kendryte K230 SAR
 ADC driver
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270101-k230-adc-v1-v1-2-44bda47fdd35@yosoro.hk>
References: <20270101-k230-adc-v1-v1-0-44bda47fdd35@yosoro.hk>
In-Reply-To: <20270101-k230-adc-v1-v1-0-44bda47fdd35@yosoro.hk>
To: Albert Wong <nanami@yosoro.hk>, Jonathan Cameron <jic23@kernel.org>, 
 David Lechner <dlechner@baylibre.com>, 
 =?utf-8?q?Nuno_S=C3=A1?= <nuno.sa@analog.com>, 
 Andy Shevchenko <andy@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Philipp Zabel <p.zabel@pengutronix.de>, 
 Conor Dooley <conor@kernel.org>, Paul Walmsley <pjw@kernel.org>, 
 Palmer Dabbelt <palmer@dabbelt.com>, Albert Ou <aou@eecs.berkeley.edu>, 
 Alexandre Ghiti <alex@ghiti.fr>
Cc: linux-iio@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-riscv@lists.infradead.org
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798798472; l=11794;
 i=nanami@yosoro.hk; h=from:subject:message-id;
 bh=yUBtgrib4X6EdLga5orZqMP3lYfDOFr6aQRYBgM7W6o=;
 b=aUrskv69RC6coi/SdV3Vxwt6XyJV+fIb39HxbCbO+b/H0dz9XDA2BJzycd6w0yTj/AdTZk/mU
 wALrKii6xmjD1h97RChn0iUMMDTyt01YKBRw7XjQROOKkB3ipmP528Z
X-Developer-Key: i=nanami@yosoro.hk; a=ed25519;
 pk=547Q2jsqEWm9bjQGtAn/OBVUeMr6sXvlFoaDP8VMPnc=
X-Endpoint-Received: by B4 Relay for nanami@yosoro.hk/default with auth_id=1742
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add an IIO driver for the 6-channel 12-bit low-speed SAR ADC integrated
in the Canaan Kendryte K230 SoC, supporting single-shot direct reads and
voltage scaling from the external AVDD1P8_ADC reference supply.

Datasheet: https://kendryte-download.canaan-creative.com/developer/k230/HDK/K230%E7%A1%AC%E4%BB%B6%E6%96%87%E6%A1%A3/K230_Technical_Reference_Manual_V0.3.1_20241118.pdf
Signed-off-by: Albert Wong <nanami@yosoro.hk>
---
 MAINTAINERS                       |   7 +
 drivers/iio/adc/Kconfig           |  13 ++
 drivers/iio/adc/Makefile          |   1 +
 drivers/iio/adc/canaan-k230-adc.c | 311 ++++++++++++++++++++++++++++++++++++++
 4 files changed, 332 insertions(+)

diff --git a/MAINTAINERS b/MAINTAINERS
index 0b3fecac6..7652e8c56 100644
--- a/MAINTAINERS
+++ b/MAINTAINERS
@@ -6208,6 +6208,13 @@ F:	Documentation/devicetree/bindings/mfd/canaan,k210-sysctl.yaml
 F:	drivers/soc/canaan/
 F:	include/soc/canaan/
 
+CANAAN/KENDRYTE K230 ADC DRIVER
+M:	Albert Wong <nanami@yosoro.hk>
+L:	linux-iio@vger.kernel.org
+S:	Maintained
+F:	Documentation/devicetree/bindings/iio/adc/canaan,k230-adc.yaml
+F:	drivers/iio/adc/canaan-k230-adc.c
+
 CAPABILITIES
 M:	Serge Hallyn <serge@hallyn.com>
 L:	linux-security-module@vger.kernel.org
diff --git a/drivers/iio/adc/Kconfig b/drivers/iio/adc/Kconfig
index 560f7c16d..fd57253ea 100644
--- a/drivers/iio/adc/Kconfig
+++ b/drivers/iio/adc/Kconfig
@@ -739,6 +739,19 @@ config BERLIN2_ADC
 	  Marvell Berlin2 ADC driver. This ADC has 8 channels, with one used for
 	  temperature measurement.
 
+config CANAAN_K230_ADC
+	tristate "Canaan Kendryte K230 SAR ADC driver"
+	depends on ARCH_CANAAN || COMPILE_TEST
+	depends on HAS_IOMEM
+	depends on REGULATOR || COMPILE_TEST
+	depends on RESET_CONTROLLER || COMPILE_TEST
+	help
+	  Say yes here to build support for the 6-channel 12-bit low-speed SAR
+	  ADC integrated in the Canaan Kendryte K230 SoC.
+
+	  This driver can also be built as a module. If so, the module will be
+	  called canaan-k230-adc.
+
 config CC10001_ADC
 	tristate "Cosmic Circuits 10001 ADC driver"
 	depends on HAS_IOMEM && HAVE_CLK && REGULATOR
diff --git a/drivers/iio/adc/Makefile b/drivers/iio/adc/Makefile
index 341b78eff..3d2f3c2ac 100644
--- a/drivers/iio/adc/Makefile
+++ b/drivers/iio/adc/Makefile
@@ -61,6 +61,7 @@ obj-$(CONFIG_AXP20X_ADC) += axp20x_adc.o
 obj-$(CONFIG_AXP288_ADC) += axp288_adc.o
 obj-$(CONFIG_BCM_IPROC_ADC) += bcm_iproc_adc.o
 obj-$(CONFIG_BERLIN2_ADC) += berlin2-adc.o
+obj-$(CONFIG_CANAAN_K230_ADC) += canaan-k230-adc.o
 obj-$(CONFIG_CC10001_ADC) += cc10001_adc.o
 obj-$(CONFIG_CPCAP_ADC) += cpcap-adc.o
 obj-$(CONFIG_CROS_EC_PWRMON) += cros_ec_pwrmon.o
diff --git a/drivers/iio/adc/canaan-k230-adc.c b/drivers/iio/adc/canaan-k230-adc.c
new file mode 100644
index 000000000..2e9a55c4e
--- /dev/null
+++ b/drivers/iio/adc/canaan-k230-adc.c
@@ -0,0 +1,311 @@
+// SPDX-License-Identifier: GPL-2.0-only
+/*
+ * Canaan Kendryte K230 Low-Speed SAR ADC driver
+ *
+ * Copyright (C) 2026 Albert Wong <nanami@yosoro.hk>
+ *
+ * Datasheet: K230 Technical Reference Manual V0.3.1
+ * https://kendryte-download.canaan-creative.com/developer/k230/HDK/K230%E7%A1%AC%E4%BB%B6%E6%96%87%E6%A1%A3/K230_Technical_Reference_Manual_V0.3.1_20241118.pdf
+ */
+
+#include <linux/array_size.h>
+#include <linux/bitfield.h>
+#include <linux/bits.h>
+#include <linux/cleanup.h>
+#include <linux/clk.h>
+#include <linux/delay.h>
+#include <linux/err.h>
+#include <linux/io.h>
+#include <linux/iopoll.h>
+#include <linux/math.h>
+#include <linux/module.h>
+#include <linux/mutex.h>
+#include <linux/platform_device.h>
+#include <linux/regulator/consumer.h>
+#include <linux/reset.h>
+#include <linux/time64.h>
+#include <linux/types.h>
+#include <linux/units.h>
+
+#include <linux/iio/iio.h>
+
+#define K230_ADC_TRIM_REG		0x00
+#define   K230_ADC_TRIM_OSCAL_EN	BIT(20)
+#define   K230_ADC_TRIM_INTREFSEL	BIT(4)
+#define   K230_ADC_TRIM_ENADC		BIT(0)
+
+#define K230_ADC_CFG_REG		0x04
+#define   K230_ADC_CFG_OUTEN		BIT(16)
+#define   K230_ADC_CFG_SOC		BIT(4)
+#define   K230_ADC_CFG_INSEL		GENMASK(2, 0)
+
+#define K230_ADC_MODE_REG		0x08
+#define   K230_ADC_MODE_SEL		GENMASK(1, 0)
+#define   K230_ADC_MODE_SINGLE		0
+
+#define K230_ADC_DATA_REG(ch)		(0x14 + (ch) * 4)
+#define   K230_ADC_DATA_MASK		GENMASK(11, 0)
+
+#define K230_ADC_RESOLUTION_BITS	12
+
+/*
+ * TRM V0.3.1 12.7.7 init timing: >= 1 LSADC cycle (2 us at min 500 kHz) before
+ * deasserting reset, >= 100 us before starting offset calibration, and
+ * 2048-2064 LSADC cycles for offset calibration.
+ */
+#define K230_ADC_RESET_DELAY_US		10
+#define K230_ADC_CALIB_DELAY_US		100
+#define K230_ADC_CALIB_CYCLES		2064UL
+#define K230_ADC_CALIB_MARGIN_US	100
+#define K230_ADC_CONV_POLL_US		10
+#define K230_ADC_CONV_TIMEOUT_US	(10 * USEC_PER_MSEC)
+
+#define K230_ADC_CHANNEL(index)						\
+	{								\
+		.type = IIO_VOLTAGE,					\
+		.indexed = 1,						\
+		.channel = (index),					\
+		.info_mask_separate = BIT(IIO_CHAN_INFO_RAW),		\
+		.info_mask_shared_by_type = BIT(IIO_CHAN_INFO_SCALE),	\
+		.datasheet_name = "ADCIN" #index,			\
+	}
+
+struct k230_adc {
+	void __iomem *base;
+	/* Serializes single-shot conversions across channels. */
+	struct mutex lock;
+	int vref_mv;
+};
+
+static const struct iio_chan_spec k230_adc_channels[] = {
+	K230_ADC_CHANNEL(0),
+	K230_ADC_CHANNEL(1),
+	K230_ADC_CHANNEL(2),
+	K230_ADC_CHANNEL(3),
+	K230_ADC_CHANNEL(4),
+	K230_ADC_CHANNEL(5),
+};
+
+static int k230_adc_read_channel(struct k230_adc *priv, unsigned int channel,
+				 int *val)
+{
+	u32 reg;
+	int ret;
+
+	guard(mutex)(&priv->lock);
+
+	/*
+	 * CFG_REG status bits (OUTEN, EOC, BUSY) are latched read-to-clear and
+	 * are not cleared by writes; flush any stale flags before starting.
+	 */
+	readl(priv->base + K230_ADC_CFG_REG);
+
+	writel(FIELD_PREP(K230_ADC_CFG_INSEL, channel) | K230_ADC_CFG_SOC,
+	       priv->base + K230_ADC_CFG_REG);
+
+	/*
+	 * Because BUSY stays latched alongside OUTEN until CFG_REG is read,
+	 * poll OUTEN alone so a completed conversion is not discarded.
+	 */
+	ret = readl_poll_timeout(priv->base + K230_ADC_CFG_REG, reg,
+				 reg & K230_ADC_CFG_OUTEN,
+				 K230_ADC_CONV_POLL_US,
+				 K230_ADC_CONV_TIMEOUT_US);
+	if (ret)
+		return ret;
+
+	*val = FIELD_GET(K230_ADC_DATA_MASK,
+			 readl(priv->base + K230_ADC_DATA_REG(channel)));
+
+	return 0;
+}
+
+static int k230_adc_read_raw(struct iio_dev *indio_dev,
+			     struct iio_chan_spec const *chan,
+			     int *val, int *val2, long mask)
+{
+	struct k230_adc *priv = iio_priv(indio_dev);
+	int ret;
+
+	switch (mask) {
+	case IIO_CHAN_INFO_RAW:
+		ret = k230_adc_read_channel(priv, chan->channel, val);
+		if (ret)
+			return ret;
+
+		return IIO_VAL_INT;
+	case IIO_CHAN_INFO_SCALE:
+		*val = priv->vref_mv;
+		*val2 = K230_ADC_RESOLUTION_BITS;
+		return IIO_VAL_FRACTIONAL_LOG2;
+	default:
+		return -EINVAL;
+	}
+}
+
+static const struct iio_info k230_adc_info = {
+	.read_raw = k230_adc_read_raw,
+};
+
+static void k230_adc_power_down(void *data)
+{
+	struct k230_adc *priv = data;
+	u32 val;
+
+	val = readl(priv->base + K230_ADC_TRIM_REG);
+	val &= ~K230_ADC_TRIM_ENADC;
+	writel(val, priv->base + K230_ADC_TRIM_REG);
+}
+
+static void k230_adc_reset_assert(void *data)
+{
+	struct reset_control *rst = data;
+
+	/* Best-effort reset assert on device detach */
+	reset_control_assert(rst);
+}
+
+static int k230_adc_init(struct device *dev, struct k230_adc *priv,
+			 struct reset_control *adc_rst,
+			 unsigned long adc_rate)
+{
+	unsigned long calib_us;
+	u32 val;
+	int ret;
+
+	ret = reset_control_assert(adc_rst);
+	if (ret)
+		return dev_err_probe(dev, ret, "failed to assert adc reset\n");
+
+	/* Power cycle analog block and select external AVDD1P8_ADC reference. */
+	val = readl(priv->base + K230_ADC_TRIM_REG);
+	val &= ~(K230_ADC_TRIM_ENADC | K230_ADC_TRIM_INTREFSEL);
+	writel(val, priv->base + K230_ADC_TRIM_REG);
+
+	val |= K230_ADC_TRIM_ENADC;
+	writel(val, priv->base + K230_ADC_TRIM_REG);
+
+	ret = devm_add_action_or_reset(dev, k230_adc_power_down, priv);
+	if (ret)
+		return ret;
+
+	fsleep(K230_ADC_RESET_DELAY_US);
+
+	ret = reset_control_deassert(adc_rst);
+	if (ret)
+		return dev_err_probe(dev, ret, "failed to deassert adc reset\n");
+
+	ret = devm_add_action_or_reset(dev, k230_adc_reset_assert, adc_rst);
+	if (ret)
+		return ret;
+
+	fsleep(K230_ADC_CALIB_DELAY_US);
+
+	val |= K230_ADC_TRIM_OSCAL_EN;
+	writel(val, priv->base + K230_ADC_TRIM_REG);
+
+	/*
+	 * OSCAL_DONE was not observed to assert on the K230 hardware tested.
+	 * Wait for the full calibration duration instead of relying on it.
+	 */
+	calib_us = DIV_ROUND_UP(K230_ADC_CALIB_CYCLES * USEC_PER_SEC, adc_rate) +
+		   K230_ADC_CALIB_MARGIN_US;
+	fsleep(calib_us);
+
+	val &= ~K230_ADC_TRIM_OSCAL_EN;
+	writel(val, priv->base + K230_ADC_TRIM_REG);
+
+	writel(FIELD_PREP(K230_ADC_MODE_SEL, K230_ADC_MODE_SINGLE),
+	       priv->base + K230_ADC_MODE_REG);
+
+	/* Flush any latched read-to-clear status bits in CFG_REG. */
+	readl(priv->base + K230_ADC_CFG_REG);
+
+	return 0;
+}
+
+static int k230_adc_probe(struct platform_device *pdev)
+{
+	struct reset_control *apb_rst, *adc_rst;
+	struct device *dev = &pdev->dev;
+	struct iio_dev *indio_dev;
+	unsigned long adc_rate;
+	struct k230_adc *priv;
+	struct clk *clk;
+	int ret;
+
+	indio_dev = devm_iio_device_alloc(dev, sizeof(*priv));
+	if (!indio_dev)
+		return -ENOMEM;
+
+	priv = iio_priv(indio_dev);
+
+	priv->base = devm_platform_ioremap_resource(pdev, 0);
+	if (IS_ERR(priv->base))
+		return PTR_ERR(priv->base);
+
+	clk = devm_clk_get_enabled(dev, "apb");
+	if (IS_ERR(clk))
+		return dev_err_probe(dev, PTR_ERR(clk),
+				     "failed to get apb clock\n");
+
+	clk = devm_clk_get_enabled(dev, "adc");
+	if (IS_ERR(clk))
+		return dev_err_probe(dev, PTR_ERR(clk),
+				     "failed to get adc clock\n");
+
+	adc_rate = clk_get_rate(clk);
+	if (!adc_rate)
+		return dev_err_probe(dev, -EINVAL, "invalid adc clock rate\n");
+
+	ret = devm_regulator_get_enable_read_voltage(dev, "avdd");
+	if (ret < 0)
+		return dev_err_probe(dev, ret, "failed to get avdd voltage\n");
+
+	priv->vref_mv = ret / (MICRO / MILLI);
+
+	apb_rst = devm_reset_control_get_exclusive_deasserted(dev, "apb");
+	if (IS_ERR(apb_rst))
+		return dev_err_probe(dev, PTR_ERR(apb_rst),
+				     "failed to get apb reset\n");
+
+	adc_rst = devm_reset_control_get_exclusive(dev, "adc");
+	if (IS_ERR(adc_rst))
+		return dev_err_probe(dev, PTR_ERR(adc_rst),
+				     "failed to get adc reset\n");
+
+	ret = devm_mutex_init(dev, &priv->lock);
+	if (ret)
+		return ret;
+
+	ret = k230_adc_init(dev, priv, adc_rst, adc_rate);
+	if (ret)
+		return ret;
+
+	indio_dev->name = "k230-adc";
+	indio_dev->info = &k230_adc_info;
+	indio_dev->modes = INDIO_DIRECT_MODE;
+	indio_dev->channels = k230_adc_channels;
+	indio_dev->num_channels = ARRAY_SIZE(k230_adc_channels);
+
+	return devm_iio_device_register(dev, indio_dev);
+}
+
+static const struct of_device_id k230_adc_of_match[] = {
+	{ .compatible = "canaan,k230-adc", },
+	{ }
+};
+MODULE_DEVICE_TABLE(of, k230_adc_of_match);
+
+static struct platform_driver k230_adc_driver = {
+	.probe = k230_adc_probe,
+	.driver = {
+		.name = "canaan-k230-adc",
+		.of_match_table = k230_adc_of_match,
+	},
+};
+module_platform_driver(k230_adc_driver);
+
+MODULE_AUTHOR("Albert Wong <nanami@yosoro.hk>");
+MODULE_DESCRIPTION("Canaan Kendryte K230 Low-Speed SAR ADC driver");
+MODULE_LICENSE("GPL");

-- 
2.56.1

