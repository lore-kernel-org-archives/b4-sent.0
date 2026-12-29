From: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
Date: Tue, 29 Dec 2026 18:17:17 +0200
Subject: [PATCH RFC v2 21/55] thermal: qcom: adc-tm5: Support devices
 created by the PMIC driver
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261229-b4-spmi-pmic-flat-v2-21-93df25316059@oss.qualcomm.com>
References: <20261229-b4-spmi-pmic-flat-v2-0-93df25316059@oss.qualcomm.com>
In-Reply-To: <20261229-b4-spmi-pmic-flat-v2-0-93df25316059@oss.qualcomm.com>
To: Stephen Boyd <sboyd@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Lee Jones <lee@kernel.org>, 
 Pavel Machek <pavel@kernel.org>, Griffin Kroah-Hartman <griffin@kroah.com>, 
 Bjorn Andersson <andersson@kernel.org>, Dmitry Baryshkov <lumag@kernel.org>, 
 Greg Kroah-Hartman <gregkh@linuxfoundation.org>, 
 "Rafael J. Wysocki" <rafael@kernel.org>, Danilo Krummrich <dakr@kernel.org>, 
 Johan Hovold <johan@kernel.org>, Saravana Kannan <saravanak@kernel.org>, 
 Marek Szyprowski <m.szyprowski@samsung.com>, 
 Konrad Dybcio <konradybcio@kernel.org>, 
 Srinivas Kandagatla <srini@kernel.org>, Amit Kucheria <amitk@kernel.org>, 
 Thara Gopinath <thara.gopinath@gmail.com>, 
 Daniel Lezcano <daniel.lezcano@kernel.org>, Zhang Rui <rui.zhang@intel.com>, 
 Lukasz Luba <lukasz.luba@arm.com>, Bartosz Golaszewski <brgl@kernel.org>, 
 Linus Walleij <linusw@kernel.org>, Jonathan Cameron <jic23@kernel.org>, 
 David Lechner <dlechner@baylibre.com>, 
 =?utf-8?q?Nuno_S=C3=A1?= <nuno.sa@analog.com>, 
 Andy Shevchenko <andy@kernel.org>, 
 Alexandre Belloni <alexandre.belloni@bootlin.com>, 
 Sebastian Reichel <sre@kernel.org>, 
 Dmitry Torokhov <dmitry.torokhov@gmail.com>, 
 Wim Van Sebroeck <wim@linux-watchdog.org>, 
 Guenter Roeck <linux@roeck-us.net>, Nam Tran <trannamatk@gmail.com>, 
 Liam Girdwood <lgirdwood@gmail.com>, Mark Brown <broonie@kernel.org>, 
 Bryan O'Donoghue <bryan.odonoghue@linaro.org>, 
 Heikki Krogerus <heikki.krogerus@linux.intel.com>, 
 Jaroslav Kysela <perex@perex.cz>, Takashi Iwai <tiwai@suse.com>
Cc: linux-kernel@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-leds@vger.kernel.org, linux-arm-msm@vger.kernel.org, 
 mfd@lists.linux.dev, driver-core@lists.linux.dev, linux-pm@vger.kernel.org, 
 linux-gpio@vger.kernel.org, linux-iio@vger.kernel.org, 
 linux-rtc@vger.kernel.org, linux-input@vger.kernel.org, 
 linux-watchdog@vger.kernel.org, linux-usb@vger.kernel.org, 
 linux-sound@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=15741;
 i=dmitry.baryshkov@oss.qualcomm.com; h=from:subject:message-id;
 bh=yd39KIeAi0AA62LrTZV/5j2nTHH6IGKjE6i9n1onMHg=;
 b=kA0DAAoBizyKPgIpKNUByyZiAGsz3TyhCYquPJTklfU4F3hT8gJ/NHw4NUWh2Fzam1neHFQS1
 IkBMwQAAQoAHRYhBExwhJVcsmNW8LiVf4s8ij4CKSjVBQJrM908AAoJEIs8ij4CKSjVL68H/0A5
 HtGmvcNmLHXrxs81zGcqolf6dizHsiWGAv2fuy2XzzZ1M1JNLFcT3cRbQCSC5X1cCYFfCaySNgx
 cUgi/bd9/z2s1d91If98u/vggrFkQlyJ0Qrn+Hqzc5H5/OpNbhAoCohpOWdPiHQfcEFISdOpiEy
 FXIN2kxWaJHsbx8OBNRP9n+gcqTLMQ7g+zEL4XGRmgfW1A9dJHjIyhhNHxjkc8ROLKtocRUGnWy
 fEPGEwOufYiISH7UHvcHEq11DC4MeGS3Y7+C9lL00T8jP8suzCiVXPUJNvWHyIR5Gey+9OF5V8I
 Mq5vq1VXK+64/KKD+r6ygm2eJXlF7QKoayGnyRM=
X-Developer-Key: i=dmitry.baryshkov@oss.qualcomm.com; a=openpgp;
 fpr=8F88381DD5C873E4AE487DA5199BF1243632046A
X-Endpoint-Received: by B4 Relay for dmitry.baryshkov@oss.qualcomm.com/default with auth_id=1899
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The driver depends on the device node of the function for the register
base and the match data. This prevents it from being used if the
function is instantiated by the PMIC driver, as such a function has no
reg or compatible properties.

Moreover, the channel nodes of the ADC_TM function repeat the settings
of the ADC channels they monitor and refer to them by io-channels. The
reg property of these nodes is the index of the monitoring slot, which
the thermal zones have to use as the sensor ID, although it has no
meaning outside of the driver.

Use the helpers which support both cases and add a platform device ID
table, so that the driver can be matched and loaded for such devices.

The PMIC driver creates the function with the node of the ADC, as it
does for ADC5 Gen3. Monitor the channels marked with qcom,adc-tm, taking
the settings from the ADC channel and assigning the slots in the order
of the channels. Use the ADC channel number as the sensor ID and fail if
more channels are marked than there are slots.

Gen1 ADC_TM applies one decimation and number of samples to all
channels, while the ADC applies them per channel. Keep describing them
per channel rather than adding ADC_TM-wide properties to the ADC node:
take them from the monitored channels and fail if they differ. The
hardware settling time is read in the units used by the ADC, the delays
which only the older ADC5 versions support are rejected. Channels
without qcom,pre-scaling are monitored with 1:1 pre-scaling, the default
of the thermistor channels.

Signed-off-by: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
---
 drivers/thermal/qcom/qcom-spmi-adc-tm5.c | 267 +++++++++++++++++++++++--------
 1 file changed, 202 insertions(+), 65 deletions(-)

diff --git a/drivers/thermal/qcom/qcom-spmi-adc-tm5.c b/drivers/thermal/qcom/qcom-spmi-adc-tm5.c
index 12d30affcc5d..d2c04054cfb6 100644
--- a/drivers/thermal/qcom/qcom-spmi-adc-tm5.c
+++ b/drivers/thermal/qcom/qcom-spmi-adc-tm5.c
@@ -15,11 +15,14 @@
 #include <linux/module.h>
 #include <linux/of.h>
 #include <linux/platform_device.h>
+#include <linux/property.h>
 #include <linux/regmap.h>
 #include <linux/thermal.h>
 
 #include <linux/unaligned.h>
 
+#include <soc/qcom/qcom-spmi-pmic.h>
+
 #include "../thermal_hwmon.h"
 
 /*
@@ -166,6 +169,7 @@ struct adc_tm5_data {
 	const u32 full_scale_code_volt;
 	unsigned int *decimation;
 	unsigned int *hw_settle;
+	unsigned int *adc_hw_settle;
 	int (*disable_channel)(struct adc_tm5_channel *channel);
 	int (*configure)(struct adc_tm5_channel *channel, int low, int high);
 	irqreturn_t (*isr)(int irq, void *data);
@@ -178,6 +182,7 @@ struct adc_tm5_data {
  * struct adc_tm5_channel - ADC Thermal Monitoring channel data.
  * @channel: channel number.
  * @adc_channel: corresponding ADC channel number.
+ * @sensor_id: thermal sensor ID of the channel.
  * @cal_method: calibration method.
  * @prescale: channel scaling performed on the input signal.
  * @hw_settle_time: the time between AMUX being configured and the
@@ -195,6 +200,7 @@ struct adc_tm5_data {
 struct adc_tm5_channel {
 	unsigned int		channel;
 	unsigned int		adc_channel;
+	unsigned int		sensor_id;
 	enum adc_tm5_cal_method	cal_method;
 	unsigned int		prescale;
 	unsigned int		hw_settle_time;
@@ -670,18 +676,18 @@ static int adc_tm5_register_tzd(struct adc_tm5_chip *adc_tm)
 	for (i = 0; i < adc_tm->nchannels; i++) {
 		adc_tm->channels[i].chip = adc_tm;
 		tzd = devm_thermal_of_zone_register(adc_tm->dev,
-						    adc_tm->channels[i].channel,
+						    adc_tm->channels[i].sensor_id,
 						    &adc_tm->channels[i],
 						    &adc_tm5_thermal_ops);
 		if (IS_ERR(tzd)) {
 			if (PTR_ERR(tzd) == -ENODEV) {
 				dev_dbg(adc_tm->dev, "thermal sensor on channel %d is not used\n",
-					 adc_tm->channels[i].channel);
+					 adc_tm->channels[i].sensor_id);
 				continue;
 			}
 
 			dev_err(adc_tm->dev, "Error registering TZ zone for channel %d: %pe\n",
-				adc_tm->channels[i].channel, tzd);
+				adc_tm->channels[i].sensor_id, tzd);
 			return PTR_ERR(tzd);
 		}
 		adc_tm->channels[i].tzd = tzd;
@@ -729,7 +735,8 @@ static int adc_tm5_init(struct adc_tm5_chip *chip)
 
 	for (i = 0; i < chip->nchannels; i++) {
 		if (chip->channels[i].channel >= channels_available) {
-			dev_err(chip->dev, "Invalid channel %d\n", chip->channels[i].channel);
+			dev_err(chip->dev, "Invalid channel %d, %u channels available\n",
+				chip->channels[i].channel, channels_available);
 			return -EINVAL;
 		}
 	}
@@ -764,7 +771,8 @@ static int adc_tm5_gen2_init(struct adc_tm5_chip *chip)
 
 	for (i = 0; i < chip->nchannels; i++) {
 		if (chip->channels[i].channel >= channels_available) {
-			dev_err(chip->dev, "Invalid channel %d\n", chip->channels[i].channel);
+			dev_err(chip->dev, "Invalid channel %d, %u channels available\n",
+				chip->channels[i].channel, channels_available);
 			return -EINVAL;
 		}
 	}
@@ -774,12 +782,83 @@ static int adc_tm5_gen2_init(struct adc_tm5_chip *chip)
 	return ret;
 }
 
+static int adc_tm5_get_dt_channel_config(struct adc_tm5_chip *adc_tm,
+					 struct adc_tm5_channel *channel,
+					 struct device_node *node,
+					 const char *hw_settle_prop,
+					 const unsigned int *hw_settle)
+{
+	const char *name = node->name;
+	struct device *dev = adc_tm->dev;
+	u32 value, varr[2];
+	int ret;
+
+	ret = of_property_read_u32_array(node, "qcom,pre-scaling", varr, 2);
+	if (!ret) {
+		ret = qcom_adc5_prescaling_from_dt(varr[0], varr[1]);
+		if (ret < 0) {
+			dev_err(dev, "%s: invalid pre-scaling <%d %d>\n",
+				name, varr[0], varr[1]);
+			return ret;
+		}
+		channel->prescale = ret;
+	} else {
+		/* 1:1 prescale is index 0 */
+		channel->prescale = 0;
+	}
+
+	ret = of_property_read_u32(node, hw_settle_prop, &value);
+	if (!ret) {
+		ret = qcom_adc5_hw_settle_time_from_dt(value, hw_settle);
+		if (ret < 0) {
+			dev_err(dev, "%s invalid %s %d\n", name, hw_settle_prop, value);
+			return ret;
+		}
+		channel->hw_settle_time = ret;
+	} else {
+		channel->hw_settle_time = VADC_DEF_HW_SETTLE_TIME;
+	}
+
+	if (of_property_read_bool(node, "qcom,ratiometric"))
+		channel->cal_method = ADC_TM5_RATIOMETRIC_CAL;
+	else
+		channel->cal_method = ADC_TM5_ABSOLUTE_CAL;
+
+	if (adc_tm->data->gen == ADC_TM5_GEN2 || dev_of_node_reused(dev)) {
+		ret = of_property_read_u32(node, "qcom,decimation", &value);
+		if (!ret) {
+			ret = qcom_adc5_decimation_from_dt(value, adc_tm->data->decimation);
+			if (ret < 0) {
+				dev_err(dev, "invalid decimation %d\n", value);
+				return ret;
+			}
+			channel->decimation = ret;
+		} else {
+			channel->decimation = ADC5_DECIMATION_DEFAULT;
+		}
+
+		ret = of_property_read_u32(node, "qcom,avg-samples", &value);
+		if (!ret) {
+			ret = qcom_adc5_avg_samples_from_dt(value);
+			if (ret < 0) {
+				dev_err(dev, "invalid avg-samples %d\n", value);
+				return ret;
+			}
+			channel->avg_samples = ret;
+		} else {
+			channel->avg_samples = VADC_DEF_AVG_SAMPLES;
+		}
+	}
+
+	return 0;
+}
+
 static int adc_tm5_get_dt_channel_data(struct adc_tm5_chip *adc_tm,
 				       struct adc_tm5_channel *channel,
 				       struct device_node *node)
 {
 	const char *name = node->name;
-	u32 chan, value, adc_channel, varr[2];
+	u32 chan, adc_channel;
 	int ret;
 	struct device *dev = adc_tm->dev;
 	struct of_phandle_args args;
@@ -796,6 +875,7 @@ static int adc_tm5_get_dt_channel_data(struct adc_tm5_chip *adc_tm,
 	}
 
 	channel->channel = chan;
+	channel->sensor_id = chan;
 
 	/*
 	 * We are tied to PMIC's ADC controller, which always use single
@@ -830,65 +910,43 @@ static int adc_tm5_get_dt_channel_data(struct adc_tm5_chip *adc_tm,
 		return dev_err_probe(dev, PTR_ERR(channel->iio), "%s: error getting channel\n",
 				     name);
 
-	ret = of_property_read_u32_array(node, "qcom,pre-scaling", varr, 2);
-	if (!ret) {
-		ret = qcom_adc5_prescaling_from_dt(varr[0], varr[1]);
-		if (ret < 0) {
-			dev_err(dev, "%s: invalid pre-scaling <%d %d>\n",
-				name, varr[0], varr[1]);
-			return ret;
-		}
-		channel->prescale = ret;
-	} else {
-		/* 1:1 prescale is index 0 */
-		channel->prescale = 0;
-	}
+	return adc_tm5_get_dt_channel_config(adc_tm, channel, node, "qcom,hw-settle-time-us",
+					     adc_tm->data->hw_settle);
+}
 
-	ret = of_property_read_u32(node, "qcom,hw-settle-time-us", &value);
-	if (!ret) {
-		ret = qcom_adc5_hw_settle_time_from_dt(value, adc_tm->data->hw_settle);
-		if (ret < 0) {
-			dev_err(dev, "%s invalid hw-settle-time-us %d us\n",
-				name, value);
-			return ret;
-		}
-		channel->hw_settle_time = ret;
-	} else {
-		channel->hw_settle_time = VADC_DEF_HW_SETTLE_TIME;
-	}
+static int adc_tm5_get_dt_adc_channel_data(struct adc_tm5_chip *adc_tm,
+					   struct adc_tm5_channel *channel,
+					   unsigned int slot,
+					   struct device_node *node)
+{
+	struct fwnode_reference_args iiospec = {
+		.fwnode = dev_fwnode(adc_tm->dev),
+		.nargs = 1,
+	};
+	struct device *dev = adc_tm->dev;
+	u32 adc_channel;
+	int ret;
 
-	if (of_property_read_bool(node, "qcom,ratiometric"))
-		channel->cal_method = ADC_TM5_RATIOMETRIC_CAL;
-	else
-		channel->cal_method = ADC_TM5_ABSOLUTE_CAL;
+	ret = of_property_read_u32(node, "reg", &adc_channel);
+	if (ret)
+		return dev_err_probe(dev, ret, "%pOFn: invalid ADC channel\n", node);
 
-	if (adc_tm->data->gen == ADC_TM5_GEN2) {
-		ret = of_property_read_u32(node, "qcom,decimation", &value);
-		if (!ret) {
-			ret = qcom_adc5_decimation_from_dt(value, adc_tm->data->decimation);
-			if (ret < 0) {
-				dev_err(dev, "invalid decimation %d\n", value);
-				return ret;
-			}
-			channel->decimation = ret;
-		} else {
-			channel->decimation = ADC5_DECIMATION_DEFAULT;
-		}
+	if ((adc_tm->data->gen == ADC_TM5_GEN2 ? adc_channel & 0xff : adc_channel) >=
+	    ADC5_MAX_CHANNEL)
+		return dev_err_probe(dev, -EINVAL, "%pOFn: invalid ADC channel\n", node);
 
-		ret = of_property_read_u32(node, "qcom,avg-samples", &value);
-		if (!ret) {
-			ret = qcom_adc5_avg_samples_from_dt(value);
-			if (ret < 0) {
-				dev_err(dev, "invalid avg-samples %d\n", value);
-				return ret;
-			}
-			channel->avg_samples = ret;
-		} else {
-			channel->avg_samples = VADC_DEF_AVG_SAMPLES;
-		}
-	}
+	channel->channel = slot;
+	channel->adc_channel = adc_channel;
+	channel->sensor_id = adc_channel;
 
-	return 0;
+	iiospec.args[0] = adc_channel;
+	channel->iio = devm_fwnode_iio_channel_get_by_args(dev, &iiospec);
+	if (IS_ERR(channel->iio))
+		return dev_err_probe(dev, PTR_ERR(channel->iio), "%pOFn: error getting channel\n",
+				     node);
+
+	return adc_tm5_get_dt_channel_config(adc_tm, channel, node, "qcom,hw-settle-time",
+					     adc_tm->data->adc_hw_settle);
 }
 
 static const struct adc_tm5_data adc_tm5_data_pmic = {
@@ -897,6 +955,9 @@ static const struct adc_tm5_data adc_tm5_data_pmic = {
 	.hw_settle = (unsigned int []) { 15, 100, 200, 300, 400, 500, 600, 700,
 					 1000, 2000, 4000, 8000, 16000, 32000,
 					 64000, 128000 },
+	/* The ADC lists the delays from 1 ms in milliseconds */
+	.adc_hw_settle = (unsigned int []) { 15, 100, 200, 300, 400, 500, 600,
+					     700, 1, 2, 4, 8, 16, 32, 64, 128 },
 	.disable_channel = adc_tm5_disable_channel,
 	.configure = adc_tm5_configure,
 	.isr = adc_tm5_isr,
@@ -924,6 +985,9 @@ static const struct adc_tm5_data adc_tm5_gen2_data_pmic = {
 	.hw_settle = (unsigned int []) { 15, 100, 200, 300, 400, 500, 600, 700,
 					 1000, 2000, 4000, 8000, 16000, 32000,
 					 64000, 128000 },
+	.adc_hw_settle = (unsigned int []) { 15, 100, 200, 300, 400, 500, 600,
+					     700, 1000, 2000, 4000, 8000, 16000,
+					     32000, 64000, 128000 },
 	.disable_channel = adc_tm5_gen2_disable_channel,
 	.configure = adc_tm5_gen2_configure,
 	.isr = adc_tm5_gen2_isr,
@@ -932,16 +996,72 @@ static const struct adc_tm5_data adc_tm5_gen2_data_pmic = {
 	.gen = ADC_TM5_GEN2,
 };
 
+static unsigned int adc_tm5_count_adc_channels(struct device_node *node)
+{
+	unsigned int count = 0;
+
+	for_each_available_child_of_node_scoped(node, child)
+		if (of_property_read_bool(child, "qcom,adc-tm"))
+			count++;
+
+	return count;
+}
+
+static int adc_tm5_get_dt_adc_channels(struct adc_tm5_chip *adc_tm, struct device_node *node)
+{
+	unsigned int slot = 0;
+	int ret;
+
+	for_each_available_child_of_node_scoped(node, child) {
+		if (!of_property_read_bool(child, "qcom,adc-tm"))
+			continue;
+
+		ret = adc_tm5_get_dt_adc_channel_data(adc_tm, &adc_tm->channels[slot],
+						      slot, child);
+		if (ret)
+			return ret;
+
+		slot++;
+	}
+
+	if (adc_tm->data->gen == ADC_TM5_GEN2)
+		return 0;
+
+	adc_tm->decimation = adc_tm->channels[0].decimation;
+	adc_tm->avg_samples = adc_tm->channels[0].avg_samples;
+
+	for (slot = 1; slot < adc_tm->nchannels; slot++)
+		if (adc_tm->channels[slot].decimation != adc_tm->decimation ||
+		    adc_tm->channels[slot].avg_samples != adc_tm->avg_samples)
+			return dev_err_probe(adc_tm->dev, -EINVAL,
+					     "ADC channel %#x: decimation or averaging differs from other monitored channels\n",
+					     adc_tm->channels[slot].adc_channel);
+
+	return 0;
+}
+
 static int adc_tm5_get_dt_data(struct adc_tm5_chip *adc_tm, struct device_node *node)
 {
 	struct adc_tm5_channel *channels;
+	bool adc_node = dev_of_node_reused(adc_tm->dev);
 	u32 value;
 	int ret;
 	struct device *dev = adc_tm->dev;
 
-	adc_tm->nchannels = of_get_available_child_count(node);
-	if (!adc_tm->nchannels)
-		return -EINVAL;
+	if (adc_node) {
+		adc_tm->nchannels = adc_tm5_count_adc_channels(node);
+		if (!adc_tm->nchannels)
+			return -ENODEV;
+
+		if (adc_tm->nchannels > ADC_TM5_NUM_CHANNELS)
+			return dev_err_probe(dev, -EINVAL,
+					     "%u ADC channels are monitored, at most %u are supported\n",
+					     adc_tm->nchannels, ADC_TM5_NUM_CHANNELS);
+	} else {
+		adc_tm->nchannels = of_get_available_child_count(node);
+		if (!adc_tm->nchannels)
+			return -EINVAL;
+	}
 
 	adc_tm->channels = devm_kzalloc_objs(dev, *adc_tm->channels,
 					     adc_tm->nchannels);
@@ -950,10 +1070,13 @@ static int adc_tm5_get_dt_data(struct adc_tm5_chip *adc_tm, struct device_node *
 
 	channels = adc_tm->channels;
 
-	adc_tm->data = of_device_get_match_data(dev);
+	adc_tm->data = platform_get_match_data(to_platform_device(dev));
 	if (!adc_tm->data)
 		adc_tm->data = &adc_tm5_data_pmic;
 
+	if (adc_node)
+		return adc_tm5_get_dt_adc_channels(adc_tm, node);
+
 	ret = of_property_read_u32(node, "qcom,decimation", &value);
 	if (!ret) {
 		ret = qcom_adc5_decimation_from_dt(value, adc_tm->data->decimation);
@@ -1002,7 +1125,7 @@ static int adc_tm5_probe(struct platform_device *pdev)
 	if (!regmap)
 		return -ENODEV;
 
-	ret = of_property_read_u32(node, "reg", &reg);
+	ret = qcom_pmic_get_base(pdev, 0, &reg);
 	if (ret)
 		return ret;
 
@@ -1055,7 +1178,21 @@ static const struct of_device_id adc_tm5_match_table[] = {
 };
 MODULE_DEVICE_TABLE(of, adc_tm5_match_table);
 
+static const struct platform_device_id adc_tm5_id_table[] = {
+	{
+		.name = "qcom-spmi-adc-tm5",
+		.driver_data = (kernel_ulong_t)&adc_tm5_data_pmic,
+	},
+	{
+		.name = "qcom-spmi-adc-tm5-gen2",
+		.driver_data = (kernel_ulong_t)&adc_tm5_gen2_data_pmic,
+	},
+	{ }
+};
+MODULE_DEVICE_TABLE(platform, adc_tm5_id_table);
+
 static struct platform_driver adc_tm5_driver = {
+	.id_table = adc_tm5_id_table,
 	.driver = {
 		.name = "qcom-spmi-adc-tm5",
 		.of_match_table = adc_tm5_match_table,

-- 
2.47.3

