From: Miao Tianzhong <3514767322@qq.com>
Date: Thu, 10 Dec 2026 20:24:21 +0800
Subject: [PATCH 1/2] hwmon: (pcf8591) convert to
 hwmon_device_register_with_info()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261210-hwmon-pcf8591-v1-v1-1-c68a0f3b769b@qq.com>
References: <20261210-hwmon-pcf8591-v1-v1-0-c68a0f3b769b@qq.com>
In-Reply-To: <20261210-hwmon-pcf8591-v1-v1-0-c68a0f3b769b@qq.com>
To: Guenter Roeck <linux@roeck-us.net>
Cc: Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Aurelien Jarno <aurelien@aurel32.net>, 
 linux-hwmon@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Miao Tianzhong <3514767322@qq.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796905610; l=13361;
 i=3514767322@qq.com; s=default; h=from:subject:message-id;
 bh=0del0C8FrTMx2iE0qooXLtup1HZZDfmUZluQNMCZ5nk=;
 b=KVdKJOZrYTjAnxBCKUMlANItwqiO3urUHPRymCfIg1f9Y1h1QPIQrHsIPkzpuAhH8Bf5y29ob
 0SHJ+Szm7gwCSJTrQ1jEqafgc0PcwkjD0lUTiule+b5z1g5W5DQ6GDj
X-Developer-Key: i=3514767322@qq.com; a=ed25519;
 pk=VaXiL+9MRiErF9XrJB+1t1IDrfFIVne11twJP7ImNgY=
X-Endpoint-Received: by B4 Relay for 3514767322@qq.com/default with auth_id=1791
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The pcf8591 driver registers its hwmon device with
hwmon_device_register() and creates the in*_input attributes by hand on
the i2c client device, so the attributes are not available in the
standard /sys/class/hwmon directory.

Convert the driver to devm_hwmon_device_register_with_info(). The ADC
channels are described with HWMON_CHANNEL_INFO() and their attributes
are created by the hwmon core. is_visible() is used to keep the number
of exposed channels in sync with the input_mode module parameter. The
custom out0_enable and out0_output attributes are kept as an extra
attribute group on the hwmon device.

While converting, check the return value of the initial control byte
write and of the SMBus helpers. A chip which does not answer now makes
probe fail instead of registering an unusable device.

Signed-off-by: Miao Tianzhong <3514767322@qq.com>
---
 drivers/hwmon/pcf8591.c | 335 ++++++++++++++++++++++++++----------------------
 1 file changed, 182 insertions(+), 153 deletions(-)

diff --git a/drivers/hwmon/pcf8591.c b/drivers/hwmon/pcf8591.c
index ec98e6b66c49..27baab205376 100644
--- a/drivers/hwmon/pcf8591.c
+++ b/drivers/hwmon/pcf8591.c
@@ -7,25 +7,25 @@
 
 #define pr_fmt(fmt) KBUILD_MODNAME ": " fmt
 
-#include <linux/module.h>
-#include <linux/init.h>
-#include <linux/slab.h>
-#include <linux/i2c.h>
-#include <linux/mutex.h>
 #include <linux/err.h>
 #include <linux/hwmon.h>
+#include <linux/i2c.h>
+#include <linux/init.h>
 #include <linux/kstrtox.h>
+#include <linux/module.h>
+#include <linux/mutex.h>
+#include <linux/of.h>
+#include <linux/slab.h>
 
 /* Insmod parameters */
-
 static int input_mode;
 module_param(input_mode, int, 0);
 MODULE_PARM_DESC(input_mode,
-	"Analog input mode:\n"
-	" 0 = four single ended inputs\n"
-	" 1 = three differential inputs\n"
-	" 2 = single ended and differential mixed\n"
-	" 3 = two differential inputs\n");
+		 "Analog input mode:\n"
+		 " 0 = four single ended inputs\n"
+		 " 1 = three differential inputs\n"
+		 " 2 = single ended and differential mixed\n"
+		 " 3 = two differential inputs\n");
 
 /*
  * The PCF8591 control byte
@@ -62,62 +62,146 @@ MODULE_PARM_DESC(input_mode,
 #define PCF8591_INIT_AOUT	0	/* DAC out = 0 */
 
 /* Conversions */
-#define REG_TO_SIGNED(reg)	(((reg) & 0x80) ? ((reg) - 256) : (reg))
+static int pcf8591_reg_to_signed(u8 reg)
+{
+	return (reg & 0x80) ? reg - 256 : reg;
+}
 
 struct pcf8591_data {
-	struct device *hwmon_dev;
+	/* protects control and aout */
 	struct mutex update_lock;
 
+	struct i2c_client *client;
+
 	u8 control;
 	u8 aout;
 };
 
-static void pcf8591_init_client(struct i2c_client *client);
-static int pcf8591_read_channel(struct device *dev, int channel);
-
-/* following are the sysfs callback functions */
-#define show_in_channel(channel)					\
-static ssize_t show_in##channel##_input(struct device *dev,		\
-					struct device_attribute *attr,	\
-					char *buf)			\
-{									\
-	return sprintf(buf, "%d\n", pcf8591_read_channel(dev, channel));\
-}									\
-static DEVICE_ATTR(in##channel##_input, S_IRUGO,			\
-		   show_in##channel##_input, NULL);
-
-show_in_channel(0);
-show_in_channel(1);
-show_in_channel(2);
-show_in_channel(3);
+static int pcf8591_read_channel(struct pcf8591_data *data, int channel,
+				long *val)
+{
+	u8 value;
+	int ret;
+
+	mutex_lock(&data->update_lock);
+
+	if ((data->control & PCF8591_CONTROL_AICH_MASK) != channel) {
+		data->control = (data->control & ~PCF8591_CONTROL_AICH_MASK)
+				| channel;
+		ret = i2c_smbus_write_byte(data->client, data->control);
+		if (ret)
+			goto out;
+
+		/*
+		 * The first byte transmitted after a channel change
+		 * contains the conversion code of the previous read cycle.
+		 * FLUSH IT!
+		 */
+		ret = i2c_smbus_read_byte(data->client);
+		if (ret < 0)
+			goto out;
+	}
+
+	ret = i2c_smbus_read_byte(data->client);
+	if (ret < 0)
+		goto out;
+	value = ret;
+
+	if ((channel == 2 && input_mode == 2) ||
+	    (channel != 3 && (input_mode == 1 || input_mode == 3)))
+		*val = 10 * pcf8591_reg_to_signed(value);
+	else
+		*val = 10 * value;
+
+	ret = 0;
+out:
+	mutex_unlock(&data->update_lock);
+	return ret;
+}
+
+static bool pcf8591_channel_visible(int channel)
+{
+	switch (input_mode) {
+	case 0:	/* four single ended inputs */
+		return true;
+	case 3:	/* two differential inputs */
+		return channel < 2;
+	default:	/* three differential or mixed inputs */
+		return channel < 3;
+	}
+}
+
+static umode_t pcf8591_is_visible(const void *drvdata,
+				  enum hwmon_sensor_types type,
+				  u32 attr, int channel)
+{
+	if (type != hwmon_in || attr != hwmon_in_input)
+		return 0;
+
+	return pcf8591_channel_visible(channel) ? 0444 : 0;
+}
+
+static int pcf8591_read(struct device *dev, enum hwmon_sensor_types type,
+			u32 attr, int channel, long *val)
+{
+	struct pcf8591_data *data = dev_get_drvdata(dev);
+
+	if (type != hwmon_in || attr != hwmon_in_input)
+		return -EOPNOTSUPP;
+
+	return pcf8591_read_channel(data, channel, val);
+}
+
+static const struct hwmon_ops pcf8591_hwmon_ops = {
+	.is_visible = pcf8591_is_visible,
+	.read = pcf8591_read,
+};
+
+static const struct hwmon_channel_info * const pcf8591_info[] = {
+	HWMON_CHANNEL_INFO(in,
+			   HWMON_I_INPUT,
+			   HWMON_I_INPUT,
+			   HWMON_I_INPUT,
+			   HWMON_I_INPUT),
+	NULL
+};
+
+static const struct hwmon_chip_info pcf8591_chip_info = {
+	.ops = &pcf8591_hwmon_ops,
+	.info = pcf8591_info,
+};
 
 static ssize_t out0_output_show(struct device *dev,
 				struct device_attribute *attr, char *buf)
 {
-	struct pcf8591_data *data = i2c_get_clientdata(to_i2c_client(dev));
-	return sprintf(buf, "%d\n", data->aout * 10);
+	struct pcf8591_data *data = dev_get_drvdata(dev);
+
+	return sysfs_emit(buf, "%d\n", data->aout * 10);
 }
 
 static ssize_t out0_output_store(struct device *dev,
 				 struct device_attribute *attr,
 				 const char *buf, size_t count)
 {
+	struct pcf8591_data *data = dev_get_drvdata(dev);
 	unsigned long val;
-	struct i2c_client *client = to_i2c_client(dev);
-	struct pcf8591_data *data = i2c_get_clientdata(client);
-	int err;
+	int ret;
 
-	err = kstrtoul(buf, 10, &val);
-	if (err)
-		return err;
+	ret = kstrtoul(buf, 10, &val);
+	if (ret)
+		return ret;
 
 	val /= 10;
 	if (val > 255)
 		return -EINVAL;
 
+	mutex_lock(&data->update_lock);
 	data->aout = val;
-	i2c_smbus_write_byte_data(client, data->control, data->aout);
-	return count;
+	ret = i2c_smbus_write_byte_data(data->client, data->control,
+					data->aout);
+	mutex_unlock(&data->update_lock);
+
+	return ret ? ret : count;
 }
 
 static DEVICE_ATTR_RW(out0_output);
@@ -125,176 +209,121 @@ static DEVICE_ATTR_RW(out0_output);
 static ssize_t out0_enable_show(struct device *dev,
 				struct device_attribute *attr, char *buf)
 {
-	struct pcf8591_data *data = i2c_get_clientdata(to_i2c_client(dev));
-	return sprintf(buf, "%u\n", !(!(data->control & PCF8591_CONTROL_AOEF)));
+	struct pcf8591_data *data = dev_get_drvdata(dev);
+
+	return sysfs_emit(buf, "%u\n",
+			  !!(data->control & PCF8591_CONTROL_AOEF));
 }
 
 static ssize_t out0_enable_store(struct device *dev,
 				 struct device_attribute *attr,
 				 const char *buf, size_t count)
 {
-	struct i2c_client *client = to_i2c_client(dev);
-	struct pcf8591_data *data = i2c_get_clientdata(client);
+	struct pcf8591_data *data = dev_get_drvdata(dev);
 	unsigned long val;
-	int err;
+	int ret;
 
-	err = kstrtoul(buf, 10, &val);
-	if (err)
-		return err;
+	ret = kstrtoul(buf, 10, &val);
+	if (ret)
+		return ret;
 
 	mutex_lock(&data->update_lock);
 	if (val)
 		data->control |= PCF8591_CONTROL_AOEF;
 	else
 		data->control &= ~PCF8591_CONTROL_AOEF;
-	i2c_smbus_write_byte(client, data->control);
+	ret = i2c_smbus_write_byte(data->client, data->control);
 	mutex_unlock(&data->update_lock);
-	return count;
+
+	return ret ? ret : count;
 }
 
 static DEVICE_ATTR_RW(out0_enable);
 
-static struct attribute *pcf8591_attributes[] = {
+static struct attribute *pcf8591_extra_attrs[] = {
 	&dev_attr_out0_enable.attr,
 	&dev_attr_out0_output.attr,
-	&dev_attr_in0_input.attr,
-	&dev_attr_in1_input.attr,
 	NULL
 };
 
-static const struct attribute_group pcf8591_attr_group = {
-	.attrs = pcf8591_attributes,
+static const struct attribute_group pcf8591_extra_group = {
+	.attrs = pcf8591_extra_attrs,
 };
 
-static struct attribute *pcf8591_attributes_opt[] = {
-	&dev_attr_in2_input.attr,
-	&dev_attr_in3_input.attr,
+static const struct attribute_group *pcf8591_extra_groups[] = {
+	&pcf8591_extra_group,
 	NULL
 };
 
-static const struct attribute_group pcf8591_attr_group_opt = {
-	.attrs = pcf8591_attributes_opt,
-};
-
-/*
- * Real code
- */
-
-static int pcf8591_probe(struct i2c_client *client)
-{
-	struct pcf8591_data *data;
-	int err;
-
-	data = devm_kzalloc_obj(&client->dev, struct pcf8591_data);
-	if (!data)
-		return -ENOMEM;
-
-	i2c_set_clientdata(client, data);
-	mutex_init(&data->update_lock);
-
-	/* Initialize the PCF8591 chip */
-	pcf8591_init_client(client);
-
-	/* Register sysfs hooks */
-	err = sysfs_create_group(&client->dev.kobj, &pcf8591_attr_group);
-	if (err)
-		return err;
-
-	/* Register input2 if not in "two differential inputs" mode */
-	if (input_mode != 3) {
-		err = device_create_file(&client->dev, &dev_attr_in2_input);
-		if (err)
-			goto exit_sysfs_remove;
-	}
-
-	/* Register input3 only in "four single ended inputs" mode */
-	if (input_mode == 0) {
-		err = device_create_file(&client->dev, &dev_attr_in3_input);
-		if (err)
-			goto exit_sysfs_remove;
-	}
-
-	data->hwmon_dev = hwmon_device_register(&client->dev);
-	if (IS_ERR(data->hwmon_dev)) {
-		err = PTR_ERR(data->hwmon_dev);
-		goto exit_sysfs_remove;
-	}
-
-	return 0;
-
-exit_sysfs_remove:
-	sysfs_remove_group(&client->dev.kobj, &pcf8591_attr_group_opt);
-	sysfs_remove_group(&client->dev.kobj, &pcf8591_attr_group);
-	return err;
-}
-
-static void pcf8591_remove(struct i2c_client *client)
+static int pcf8591_init_client(struct pcf8591_data *data)
 {
-	struct pcf8591_data *data = i2c_get_clientdata(client);
-
-	hwmon_device_unregister(data->hwmon_dev);
-	sysfs_remove_group(&client->dev.kobj, &pcf8591_attr_group_opt);
-	sysfs_remove_group(&client->dev.kobj, &pcf8591_attr_group);
-}
+	int ret;
 
-/* Called when we have found a new PCF8591. */
-static void pcf8591_init_client(struct i2c_client *client)
-{
-	struct pcf8591_data *data = i2c_get_clientdata(client);
 	data->control = PCF8591_INIT_CONTROL;
 	data->aout = PCF8591_INIT_AOUT;
 
-	i2c_smbus_write_byte_data(client, data->control, data->aout);
+	ret = i2c_smbus_write_byte_data(data->client, data->control,
+					data->aout);
+	if (ret)
+		return ret;
 
 	/*
 	 * The first byte transmitted contains the conversion code of the
 	 * previous read cycle. FLUSH IT!
 	 */
-	i2c_smbus_read_byte(client);
+	i2c_smbus_read_byte(data->client);
+
+	return 0;
 }
 
-static int pcf8591_read_channel(struct device *dev, int channel)
+static int pcf8591_probe(struct i2c_client *client)
 {
-	u8 value;
-	struct i2c_client *client = to_i2c_client(dev);
-	struct pcf8591_data *data = i2c_get_clientdata(client);
+	struct pcf8591_data *data;
+	struct device *hwmon;
+	int ret;
 
-	mutex_lock(&data->update_lock);
+	if (!i2c_check_functionality(client->adapter,
+				     I2C_FUNC_SMBUS_BYTE | I2C_FUNC_SMBUS_BYTE_DATA))
+		return -EOPNOTSUPP;
 
-	if ((data->control & PCF8591_CONTROL_AICH_MASK) != channel) {
-		data->control = (data->control & ~PCF8591_CONTROL_AICH_MASK)
-			      | channel;
-		i2c_smbus_write_byte(client, data->control);
+	data = devm_kzalloc_obj(&client->dev, struct pcf8591_data);
+	if (!data)
+		return -ENOMEM;
 
-		/*
-		 * The first byte transmitted contains the conversion code of
-		 * the previous read cycle. FLUSH IT!
-		 */
-		i2c_smbus_read_byte(client);
-	}
-	value = i2c_smbus_read_byte(client);
+	data->client = client;
+	mutex_init(&data->update_lock);
 
-	mutex_unlock(&data->update_lock);
+	ret = pcf8591_init_client(data);
+	if (ret) {
+		dev_err(&client->dev, "failed to initialize chip: %d\n", ret);
+		return ret;
+	}
 
-	if ((channel == 2 && input_mode == 2) ||
-	    (channel != 3 && (input_mode == 1 || input_mode == 3)))
-		return 10 * REG_TO_SIGNED(value);
-	else
-		return 10 * value;
+	hwmon = devm_hwmon_device_register_with_info(&client->dev, "pcf8591",
+						     data,
+						     &pcf8591_chip_info,
+						     pcf8591_extra_groups);
+	return PTR_ERR_OR_ZERO(hwmon);
 }
 
 static const struct i2c_device_id pcf8591_id[] = {
-	{ .name = "pcf8591" },
+	{ "pcf8591", 0 },
 	{ }
 };
 MODULE_DEVICE_TABLE(i2c, pcf8591_id);
 
+static const struct of_device_id pcf8591_of_match[] = {
+	{ .compatible = "nxp,pcf8591" },
+	{ }
+};
+MODULE_DEVICE_TABLE(of, pcf8591_of_match);
+
 static struct i2c_driver pcf8591_driver = {
 	.driver = {
-		.name	= "pcf8591",
+		.name		= "pcf8591",
+		.of_match_table	= pcf8591_of_match,
 	},
 	.probe		= pcf8591_probe,
-	.remove		= pcf8591_remove,
 	.id_table	= pcf8591_id,
 };
 

-- 
2.56.1

