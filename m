From: Miao Tianzhong <3514767322@qq.com>
Date: Thu, 17 Dec 2026 23:11:12 +0800
Subject: [PATCH v3 2/6] hwmon: (ds1621) fix alarm flag handling
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261217-ds1621-v1-v3-2-f56f685d27f4@qq.com>
References: <20261217-ds1621-v1-v3-0-f56f685d27f4@qq.com>
In-Reply-To: <20261217-ds1621-v1-v3-0-f56f685d27f4@qq.com>
To: Guenter Roeck <linux@roeck-us.net>
Cc: linux-hwmon@vger.kernel.org, devicetree@vger.kernel.org, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Miao Tianzhong <3514767322@qq.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797520272; l=5256;
 i=3514767322@qq.com; s=default; h=from:subject:message-id;
 bh=xY3j1SdMG678TA1ZQfFqIG/wuGnsslv2kS3o4yp5gM0=;
 b=MgZm+IfND05F5F83JjaL5n3lHMICAV25zjCIAnxfGd9T2Oa920k4CIF7rQ94rPN+eKk7GWp4Y
 4WDV9+xQ0HMB9coaLpBfVtoFca87UK6sjqp1qlwjQ9jL3JPHfFq/jwR
X-Developer-Key: i=3514767322@qq.com; a=ed25519;
 pk=VaXiL+9MRiErF9XrJB+1t1IDrfFIVne11twJP7ImNgY=
X-Endpoint-Received: by B4 Relay for 3514767322@qq.com/default with auth_id=1791
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Alarm flags were cleared during the periodic refresh, so a transient
alarm could be missed if userspace did not read the alarm attributes
within one refresh interval. The raw register values were also compared
as unsigned integers, which is wrong for negative temperatures.

Read the configuration register when an alarm attribute is accessed,
report the latched flags, and clear only the flag that was reported, once
the temperature is back within the corresponding limit. Compare the
temperatures as signed values.

Signed-off-by: Miao Tianzhong <3514767322@qq.com>
---
 Documentation/hwmon/ds1621.rst |  7 ++--
 drivers/hwmon/ds1621.c         | 78 +++++++++++++++++++++++++++++++++---------
 2 files changed, 65 insertions(+), 20 deletions(-)

diff --git a/Documentation/hwmon/ds1621.rst b/Documentation/hwmon/ds1621.rst
index d0808720aa07..df353c779814 100644
--- a/Documentation/hwmon/ds1621.rst
+++ b/Documentation/hwmon/ds1621.rst
@@ -82,9 +82,10 @@ of up to +/- 0.5 degrees even when compared against precise temperature
 readings. Be sure to have a high vs. low temperature limit gap of al least
 1.0 degree Celsius to avoid Tout "bouncing", though!
 
-The alarm bits are set when the high or low limits are met or exceeded and
-are reset by the module as soon as the respective temperature ranges are
-left.
+The alarm bits are set when the high or low limits are met or exceeded.
+A bit is cleared by the module when the corresponding alarm attribute is
+read and the temperature has returned to the valid range, so a transient
+alarm is reported at least once.
 
 The alarm registers are in no way suitable to find out about the actual
 status of Tout. They will only tell you about its history, whether or not
diff --git a/drivers/hwmon/ds1621.c b/drivers/hwmon/ds1621.c
index 9c4590efee7a..e5f00a641637 100644
--- a/drivers/hwmon/ds1621.c
+++ b/drivers/hwmon/ds1621.c
@@ -186,7 +186,6 @@ static struct ds1621_data *ds1621_update_client(struct device *dev)
 {
 	struct ds1621_data *data = dev_get_drvdata(dev);
 	struct i2c_client *client = data->client;
-	u8 new_conf;
 
 	mutex_lock(&data->update_lock);
 
@@ -196,22 +195,10 @@ static struct ds1621_data *ds1621_update_client(struct device *dev)
 
 		dev_dbg(&client->dev, "Starting ds1621 update\n");
 
-		data->conf = i2c_smbus_read_byte_data(client, DS1621_REG_CONF);
-
 		for (i = 0; i < ARRAY_SIZE(data->temp); i++)
 			data->temp[i] = i2c_smbus_read_word_swapped(client,
 							 DS1621_REG_TEMP[i]);
 
-		/* reset alarms if necessary */
-		new_conf = data->conf;
-		if (data->temp[0] > data->temp[1])	/* input > min */
-			new_conf &= ~DS1621_ALARM_TEMP_LOW;
-		if (data->temp[0] < data->temp[2])	/* input < max */
-			new_conf &= ~DS1621_ALARM_TEMP_HIGH;
-		if (data->conf != new_conf)
-			i2c_smbus_write_byte_data(client, DS1621_REG_CONF,
-						  new_conf);
-
 		data->last_updated = jiffies;
 		data->valid = true;
 	}
@@ -250,19 +237,76 @@ static ssize_t temp_store(struct device *dev, struct device_attribute *da,
 	return count;
 }
 
+static int ds1621_read_alarm_flags(struct device *dev, u8 mask)
+{
+	struct ds1621_data *data = dev_get_drvdata(dev);
+	struct i2c_client *client = data->client;
+	u16 in, min, max;
+	u8 conf, new_conf;
+	int err;
+
+	mutex_lock(&data->update_lock);
+
+	err = i2c_smbus_read_byte_data(client, DS1621_REG_CONF);
+	if (err < 0)
+		goto unlock;
+	conf = err;
+
+	if (conf & mask) {
+		err = i2c_smbus_read_word_swapped(client, DS1621_REG_TEMP[0]);
+		if (err < 0)
+			goto unlock;
+		in = err;
+		err = i2c_smbus_read_word_swapped(client, DS1621_REG_TEMP[1]);
+		if (err < 0)
+			goto unlock;
+		min = err;
+		err = i2c_smbus_read_word_swapped(client, DS1621_REG_TEMP[2]);
+		if (err < 0)
+			goto unlock;
+		max = err;
+
+		new_conf = conf;
+		if ((mask & DS1621_ALARM_TEMP_LOW) && (s16)in > (s16)min)
+			new_conf &= ~DS1621_ALARM_TEMP_LOW;
+		if ((mask & DS1621_ALARM_TEMP_HIGH) && (s16)in < (s16)max)
+			new_conf &= ~DS1621_ALARM_TEMP_HIGH;
+		if (new_conf != conf) {
+			err = i2c_smbus_write_byte_data(client, DS1621_REG_CONF,
+							new_conf);
+			if (err < 0)
+				goto unlock;
+		}
+	}
+
+	err = conf;
+unlock:
+	mutex_unlock(&data->update_lock);
+	return err;
+}
+
 static ssize_t alarms_show(struct device *dev, struct device_attribute *da,
 			   char *buf)
 {
-	struct ds1621_data *data = ds1621_update_client(dev);
-	return sprintf(buf, "%d\n", ALARMS_FROM_REG(data->conf));
+	int conf = ds1621_read_alarm_flags(dev, DS1621_ALARM_TEMP_LOW |
+					   DS1621_ALARM_TEMP_HIGH);
+
+	if (conf < 0)
+		return conf;
+
+	return sysfs_emit(buf, "%d\n", ALARMS_FROM_REG(conf));
 }
 
 static ssize_t alarm_show(struct device *dev, struct device_attribute *da,
 			  char *buf)
 {
 	struct sensor_device_attribute *attr = to_sensor_dev_attr(da);
-	struct ds1621_data *data = ds1621_update_client(dev);
-	return sprintf(buf, "%d\n", !!(data->conf & attr->index));
+	int conf = ds1621_read_alarm_flags(dev, attr->index);
+
+	if (conf < 0)
+		return conf;
+
+	return sysfs_emit(buf, "%d\n", !!(conf & attr->index));
 }
 
 static ssize_t update_interval_show(struct device *dev,

-- 
2.56.1

