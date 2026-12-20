From: Miao Tianzhong <3514767322@qq.com>
Date: Sun, 20 Dec 2026 16:30:46 +0800
Subject: [PATCH v4 2/3] iio: adc: add NXP PCF8591 driver
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261220-iio-pcf8591-v1-v4-2-5be1c0a301c9@qq.com>
References: <20261220-iio-pcf8591-v1-v4-0-5be1c0a301c9@qq.com>
In-Reply-To: <20261220-iio-pcf8591-v1-v4-0-5be1c0a301c9@qq.com>
To: Jonathan Cameron <jic23@kernel.org>
Cc: linux-iio@vger.kernel.org, devicetree@vger.kernel.org, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor.dooley@microchip.com>, 
 Guenter Roeck <linux@roeck-us.net>, Aurelien Jarno <aurelien@aurel32.net>, 
 Maxwell Doose <maxwell@maxwelld.cc>, Joshua Crofts <crofts@kernel.org>, 
 Miao Tianzhong <3514767322@qq.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797755447; l=13096;
 i=3514767322@qq.com; s=default; h=from:subject:message-id;
 bh=jEwPcMCMP+ydf+kQBYzhKy8OTWnb90PKr1M+fccV5nk=;
 b=sGtyMTsDhko7Aop/JK18IsmY1nlu+aydu4s7wxeRjK8UV7V66dz+7iX7Ud+4Y+xFJlCKKv8T9
 jj0HW/5crejASpOyCN8ou2OBUh7m/vRDVzORd6G0SLjzRZdNSLp2/9z
X-Developer-Key: i=3514767322@qq.com; a=ed25519;
 pk=VaXiL+9MRiErF9XrJB+1t1IDrfFIVne11twJP7ImNgY=
X-Endpoint-Received: by B4 Relay for 3514767322@qq.com/default with auth_id=1791
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The PCF8591 is currently supported by the hwmon driver, although it is
an A/D converter with a single D/A output. Add an IIO driver for it, so
that the support can move to the IIO subsystem.

The driver is based on the old hwmon driver, which is referenced in the
file header together with its copyright.

The driver exposes all input configurations as channels: the four
single-ended inputs and the differential pairs AIN0-AIN1, AIN0-AIN3,
AIN1-AIN3 and AIN2-AIN3. The analog output is exposed as an output
voltage channel; its powerdown state is available as an attribute.

The reference voltage is taken from vref-supply; if it is not available
(for example when the device is instantiated from sysfs), only raw
values are exposed. The vdd supply is required, and the optional
external clock input is enabled when present.

The module is named pcf8591-adc so that it does not conflict with the
existing hwmon module, which is marked as deprecated in a following
patch.

Signed-off-by: Miao Tianzhong <3514767322@qq.com>
---
 drivers/iio/adc/Kconfig       |  10 ++
 drivers/iio/adc/Makefile      |   1 +
 drivers/iio/adc/pcf8591-adc.c | 367 ++++++++++++++++++++++++++++++++++++++++++
 3 files changed, 378 insertions(+)

diff --git a/drivers/iio/adc/Kconfig b/drivers/iio/adc/Kconfig
index a802d8ee4dd9..3ac74385ac74 100644
--- a/drivers/iio/adc/Kconfig
+++ b/drivers/iio/adc/Kconfig
@@ -1391,6 +1391,16 @@ config PALMAS_GPADC
 	  is used in smartphones and tablets and supports a 16 channel
 	  general purpose ADC.
 
+config PCF8591_ADC
+	tristate "NXP PCF8591 8-bit ADC/DAC driver"
+	depends on I2C
+	help
+	  Say yes here to build support for the NXP (formerly Philips)
+	  PCF8591 4-channel 8-bit ADC and 1-channel 8-bit DAC over I2C.
+
+	  To compile this driver as a module, choose M here: the module
+	  will be called pcf8591-adc.
+
 config QCOM_VADC_COMMON
 	tristate
 
diff --git a/drivers/iio/adc/Makefile b/drivers/iio/adc/Makefile
index 9e82c21dbd37..99fa4521ffb4 100644
--- a/drivers/iio/adc/Makefile
+++ b/drivers/iio/adc/Makefile
@@ -120,6 +120,7 @@ obj-$(CONFIG_NXP_SAR_ADC) += nxp-sar-adc.o
 obj-$(CONFIG_PAC1921) += pac1921.o
 obj-$(CONFIG_PAC1934) += pac1934.o
 obj-$(CONFIG_PALMAS_GPADC) += palmas_gpadc.o
+obj-$(CONFIG_PCF8591_ADC) += pcf8591-adc.o
 obj-$(CONFIG_QCOM_PM8XXX_XOADC) += qcom-pm8xxx-xoadc.o
 obj-$(CONFIG_QCOM_SPMI_ADC5) += qcom-spmi-adc5.o
 obj-$(CONFIG_QCOM_SPMI_ADC5_GEN3) += qcom-spmi-adc5-gen3.o
diff --git a/drivers/iio/adc/pcf8591-adc.c b/drivers/iio/adc/pcf8591-adc.c
new file mode 100644
index 000000000000..6067c3f01b25
--- /dev/null
+++ b/drivers/iio/adc/pcf8591-adc.c
@@ -0,0 +1,367 @@
+// SPDX-License-Identifier: GPL-2.0-or-later
+/*
+ * NXP PCF8591 8-bit A/D and D/A converter IIO driver
+ *
+ * Based on drivers/hwmon/pcf8591.c:
+ * Copyright (C) 2001-2004 Aurelien Jarno <aurelien@aurel32.net>
+ *
+ * Datasheet: https://www.nxp.com/docs/en/data-sheet/PCF8591.pdf
+ */
+
+#include <linux/array_size.h>
+#include <linux/bitfield.h>
+#include <linux/bitops.h>
+#include <linux/cleanup.h>
+#include <linux/clk.h>
+#include <linux/dev_printk.h>
+#include <linux/err.h>
+#include <linux/i2c.h>
+#include <linux/kstrtox.h>
+#include <linux/module.h>
+#include <linux/mutex.h>
+#include <linux/regulator/consumer.h>
+#include <linux/sysfs.h>
+#include <linux/types.h>
+#include <linux/units.h>
+
+#include <linux/iio/iio.h>
+
+#define PCF8591_ADC_RESOLUTION		8
+
+/*
+ * The PCF8591 control byte:
+ *      7    6    5    4    3    2    1    0
+ *   |  0 |AOEF|   AIP   |  0 |AINC|  AICH   |
+ */
+#define PCF8591_CONTROL_AOEF		BIT(6)
+#define PCF8591_CONTROL_AIP_MASK	GENMASK(5, 4)
+#define PCF8591_CONTROL_AICH_MASK	GENMASK(1, 0)
+#define PCF8591_CONTROL_MUX_MASK	(PCF8591_CONTROL_AIP_MASK | \
+					 PCF8591_CONTROL_AICH_MASK)
+
+/* Analog input programming modes */
+#define PCF8591_AIP_4_SINGLE		0
+#define PCF8591_AIP_3_DIFF		1
+#define PCF8591_AIP_MIXED		2
+#define PCF8591_AIP_2_DIFF		3
+
+/* Combined AIP and AICH fields selecting one input configuration */
+#define PCF8591_MUX(_aip, _aich) \
+	(FIELD_PREP_CONST(PCF8591_CONTROL_AIP_MASK, _aip) | (_aich))
+
+struct pcf8591_state {
+	struct i2c_client *client;
+	struct mutex lock;	/* protects control/aout and I2C transfers */
+	int vref_mv;
+	u8 control;
+	u8 aout;
+};
+
+static int pcf8591_read_adc(struct pcf8591_state *st,
+			    const struct iio_chan_spec *chan, int *val)
+{
+	u8 control;
+	int ret;
+
+	guard(mutex)(&st->lock);
+
+	control = (st->control & ~PCF8591_CONTROL_MUX_MASK) | chan->address;
+	if (control != st->control) {
+		ret = i2c_smbus_write_byte(st->client, control);
+		if (ret)
+			return ret;
+
+		st->control = control;
+	}
+
+	/*
+	 * The first byte read is the result of the previous conversion
+	 * cycle; the second one belongs to the channel selected above.
+	 */
+	ret = i2c_smbus_read_byte(st->client);
+	if (ret < 0)
+		return ret;
+	ret = i2c_smbus_read_byte(st->client);
+	if (ret < 0)
+		return ret;
+
+	if (chan->differential)
+		*val = sign_extend32(ret, PCF8591_ADC_RESOLUTION - 1);
+	else
+		*val = ret;
+
+	return 0;
+}
+
+static int pcf8591_read_raw(struct iio_dev *indio_dev,
+			    const struct iio_chan_spec *chan, int *val,
+			    int *val2, long mask)
+{
+	struct pcf8591_state *st = iio_priv(indio_dev);
+	int ret;
+
+	switch (mask) {
+	case IIO_CHAN_INFO_RAW: {
+		if (chan->output) {
+			guard(mutex)(&st->lock);
+
+			*val = st->aout;
+			return IIO_VAL_INT;
+		}
+
+		ret = pcf8591_read_adc(st, chan, val);
+		if (ret)
+			return ret;
+
+		return IIO_VAL_INT;
+	}
+	case IIO_CHAN_INFO_SCALE:
+		*val = st->vref_mv;
+		*val2 = PCF8591_ADC_RESOLUTION;
+		return IIO_VAL_FRACTIONAL_LOG2;
+
+	default:
+		return -EINVAL;
+	}
+}
+
+static int pcf8591_write_raw(struct iio_dev *indio_dev,
+			     const struct iio_chan_spec *chan, int val,
+			     int val2, long mask)
+{
+	struct pcf8591_state *st = iio_priv(indio_dev);
+	int ret;
+
+	if (mask != IIO_CHAN_INFO_RAW || !chan->output)
+		return -EINVAL;
+
+	if (val < 0 || val > U8_MAX || val2 != 0)
+		return -ERANGE;
+
+	guard(mutex)(&st->lock);
+
+	ret = i2c_smbus_write_byte_data(st->client, st->control, val);
+	if (ret)
+		return ret;
+
+	st->aout = val;
+	return 0;
+}
+
+static ssize_t pcf8591_dac_powerdown_show(struct iio_dev *indio_dev,
+					  uintptr_t private,
+					  const struct iio_chan_spec *chan,
+					  char *buf)
+{
+	struct pcf8591_state *st = iio_priv(indio_dev);
+	bool powerdown;
+
+	scoped_guard(mutex, &st->lock)
+		powerdown = !(st->control & PCF8591_CONTROL_AOEF);
+
+	return sysfs_emit(buf, "%d\n", powerdown);
+}
+
+static ssize_t pcf8591_dac_powerdown_store(struct iio_dev *indio_dev,
+					   uintptr_t private,
+					   const struct iio_chan_spec *chan,
+					   const char *buf, size_t len)
+{
+	struct pcf8591_state *st = iio_priv(indio_dev);
+	bool powerdown;
+	u8 control;
+	int ret;
+
+	ret = kstrtobool(buf, &powerdown);
+	if (ret)
+		return ret;
+
+	guard(mutex)(&st->lock);
+
+	if (powerdown)
+		control = st->control & ~PCF8591_CONTROL_AOEF;
+	else
+		control = st->control | PCF8591_CONTROL_AOEF;
+
+	ret = i2c_smbus_write_byte_data(st->client, control, st->aout);
+	if (ret)
+		return ret;
+
+	st->control = control;
+
+	return len;
+}
+
+static const struct iio_chan_spec_ext_info pcf8591_dac_ext_info[] = {
+	{
+		.name = "powerdown",
+		.read = pcf8591_dac_powerdown_show,
+		.write = pcf8591_dac_powerdown_store,
+		.shared = IIO_SEPARATE,
+	},
+	{ }
+};
+
+#define PCF8591_CHAN_SE(_chan, _mux, _shared) {			\
+	.type = IIO_VOLTAGE,						\
+	.indexed = 1,							\
+	.channel = (_chan),						\
+	.address = (_mux),						\
+	.info_mask_separate = BIT(IIO_CHAN_INFO_RAW),			\
+	.info_mask_shared_by_type = (_shared),				\
+	.datasheet_name = "AIN" #_chan,					\
+}
+
+#define PCF8591_CHAN_DIFF(_chan, _chan2, _mux, _shared) {		\
+	.type = IIO_VOLTAGE,						\
+	.differential = 1,						\
+	.indexed = 1,							\
+	.channel = (_chan),						\
+	.channel2 = (_chan2),						\
+	.address = (_mux),						\
+	.info_mask_separate = BIT(IIO_CHAN_INFO_RAW),			\
+	.info_mask_shared_by_type = (_shared),				\
+	.datasheet_name = "AIN" #_chan "-AIN" #_chan2,			\
+}
+
+#define PCF8591_CHAN_DAC(_shared) {					\
+	.type = IIO_VOLTAGE,						\
+	.indexed = 1,							\
+	.output = 1,							\
+	.channel = 0,							\
+	.info_mask_separate = BIT(IIO_CHAN_INFO_RAW),			\
+	.info_mask_shared_by_type = (_shared),				\
+	.ext_info = pcf8591_dac_ext_info,				\
+	.datasheet_name = "AOUT",					\
+}
+
+static const struct iio_chan_spec pcf8591_channels[] = {
+	PCF8591_CHAN_SE(0, PCF8591_MUX(PCF8591_AIP_4_SINGLE, 0), 0),
+	PCF8591_CHAN_SE(1, PCF8591_MUX(PCF8591_AIP_4_SINGLE, 1), 0),
+	PCF8591_CHAN_SE(2, PCF8591_MUX(PCF8591_AIP_4_SINGLE, 2), 0),
+	PCF8591_CHAN_SE(3, PCF8591_MUX(PCF8591_AIP_4_SINGLE, 3), 0),
+	PCF8591_CHAN_DIFF(0, 1, PCF8591_MUX(PCF8591_AIP_2_DIFF, 0), 0),
+	PCF8591_CHAN_DIFF(0, 3, PCF8591_MUX(PCF8591_AIP_3_DIFF, 0), 0),
+	PCF8591_CHAN_DIFF(1, 3, PCF8591_MUX(PCF8591_AIP_3_DIFF, 1), 0),
+	PCF8591_CHAN_DIFF(2, 3, PCF8591_MUX(PCF8591_AIP_3_DIFF, 2), 0),
+	PCF8591_CHAN_DAC(0),
+};
+
+static const struct iio_chan_spec pcf8591_channels_with_scale[] = {
+	PCF8591_CHAN_SE(0, PCF8591_MUX(PCF8591_AIP_4_SINGLE, 0),
+			BIT(IIO_CHAN_INFO_SCALE)),
+	PCF8591_CHAN_SE(1, PCF8591_MUX(PCF8591_AIP_4_SINGLE, 1),
+			BIT(IIO_CHAN_INFO_SCALE)),
+	PCF8591_CHAN_SE(2, PCF8591_MUX(PCF8591_AIP_4_SINGLE, 2),
+			BIT(IIO_CHAN_INFO_SCALE)),
+	PCF8591_CHAN_SE(3, PCF8591_MUX(PCF8591_AIP_4_SINGLE, 3),
+			BIT(IIO_CHAN_INFO_SCALE)),
+	PCF8591_CHAN_DIFF(0, 1, PCF8591_MUX(PCF8591_AIP_2_DIFF, 0),
+			  BIT(IIO_CHAN_INFO_SCALE)),
+	PCF8591_CHAN_DIFF(0, 3, PCF8591_MUX(PCF8591_AIP_3_DIFF, 0),
+			  BIT(IIO_CHAN_INFO_SCALE)),
+	PCF8591_CHAN_DIFF(1, 3, PCF8591_MUX(PCF8591_AIP_3_DIFF, 1),
+			  BIT(IIO_CHAN_INFO_SCALE)),
+	PCF8591_CHAN_DIFF(2, 3, PCF8591_MUX(PCF8591_AIP_3_DIFF, 2),
+			  BIT(IIO_CHAN_INFO_SCALE)),
+	PCF8591_CHAN_DAC(BIT(IIO_CHAN_INFO_SCALE)),
+};
+
+static const struct iio_info pcf8591_info = {
+	.read_raw = pcf8591_read_raw,
+	.write_raw = pcf8591_write_raw,
+};
+
+static int pcf8591_probe(struct i2c_client *client)
+{
+	struct device *dev = &client->dev;
+	struct iio_dev *indio_dev;
+	struct pcf8591_state *st;
+	int ret;
+
+	if (!i2c_check_functionality(client->adapter,
+				     I2C_FUNC_SMBUS_BYTE |
+				     I2C_FUNC_SMBUS_BYTE_DATA))
+		return -EOPNOTSUPP;
+
+	indio_dev = devm_iio_device_alloc(dev, sizeof(*st));
+	if (!indio_dev)
+		return -ENOMEM;
+
+	st = iio_priv(indio_dev);
+	st->client = client;
+
+	ret = devm_mutex_init(dev, &st->lock);
+	if (ret)
+		return ret;
+
+	ret = PTR_ERR_OR_ZERO(devm_clk_get_optional_enabled(dev, NULL));
+	if (ret)
+		return dev_err_probe(dev, ret, "failed to enable clock\n");
+
+	ret = devm_regulator_get_enable(dev, "vdd");
+	if (ret)
+		return dev_err_probe(dev, ret, "failed to enable vdd supply\n");
+
+	/*
+	 * Older DT files and manually instantiated devices do not provide
+	 * vref-supply; fall back to raw values for them.
+	 */
+	ret = devm_regulator_get_enable_read_voltage(dev, "vref");
+	if (ret < 0 && ret != -ENODEV)
+		return dev_err_probe(dev, ret, "failed to get vref voltage\n");
+
+	if (ret >= 0) {
+		st->vref_mv = ret / (MICRO / MILLI);
+		if (!st->vref_mv)
+			return dev_err_probe(dev, -EINVAL, "invalid vref voltage\n");
+		indio_dev->channels = pcf8591_channels_with_scale;
+		indio_dev->num_channels = ARRAY_SIZE(pcf8591_channels_with_scale);
+	} else {
+		indio_dev->channels = pcf8591_channels;
+		indio_dev->num_channels = ARRAY_SIZE(pcf8591_channels);
+	}
+
+	indio_dev->name = "pcf8591";
+	indio_dev->modes = INDIO_DIRECT_MODE;
+	indio_dev->info = &pcf8591_info;
+
+	/*
+	 * Enable the analog output with an initial value of 0 and select
+	 * single-ended channel 0.
+	 */
+	st->control = PCF8591_CONTROL_AOEF | PCF8591_MUX(PCF8591_AIP_4_SINGLE, 0);
+	st->aout = 0;
+
+	ret = i2c_smbus_write_byte_data(client, st->control, st->aout);
+	if (ret)
+		return dev_err_probe(dev, ret, "failed to initialize chip\n");
+
+	return devm_iio_device_register(dev, indio_dev);
+}
+
+static const struct of_device_id pcf8591_of_match[] = {
+	{ .compatible = "nxp,pcf8591" },
+	{ }
+};
+MODULE_DEVICE_TABLE(of, pcf8591_of_match);
+
+static const struct i2c_device_id pcf8591_id[] = {
+	{ .name = "pcf8591" },
+	{ }
+};
+MODULE_DEVICE_TABLE(i2c, pcf8591_id);
+
+static struct i2c_driver pcf8591_driver = {
+	.driver = {
+		.name = "pcf8591-adc",
+		.of_match_table = pcf8591_of_match,
+	},
+	.probe = pcf8591_probe,
+	.id_table = pcf8591_id,
+};
+module_i2c_driver(pcf8591_driver);
+
+MODULE_AUTHOR("Miao Tianzhong <3514767322@qq.com>");
+MODULE_DESCRIPTION("NXP PCF8591 8-bit ADC/DAC IIO driver");
+MODULE_LICENSE("GPL");

-- 
2.56.1

