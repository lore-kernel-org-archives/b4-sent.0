From: Miao Tianzhong <3514767322@qq.com>
Date: Thu, 17 Dec 2026 23:11:13 +0800
Subject: [PATCH v3 3/6] hwmon: (ds1621) check I2C access errors
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261217-ds1621-v1-v3-3-f56f685d27f4@qq.com>
References: <20261217-ds1621-v1-v3-0-f56f685d27f4@qq.com>
In-Reply-To: <20261217-ds1621-v1-v3-0-f56f685d27f4@qq.com>
To: Guenter Roeck <linux@roeck-us.net>
Cc: linux-hwmon@vger.kernel.org, devicetree@vger.kernel.org, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Miao Tianzhong <3514767322@qq.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797520272; l=6389;
 i=3514767322@qq.com; s=default; h=from:subject:message-id;
 bh=BWTyKdwaSWF8WTewrFRu6fzQwxQ2ZeDGhSqX3EDcuJA=;
 b=QNjoPs34S406lYkULAmWzsPwoI3ECakBTtIJMDBqLMmp59KwBXCp2Rj2EF9ID6oJepmms5IR0
 fRLcjKZgrmIC2xa93eJz0gfC7uD6xTlSA9TtAk7ETZDWtsI2C3G/9DN
X-Developer-Key: i=3514767322@qq.com; a=ed25519;
 pk=VaXiL+9MRiErF9XrJB+1t1IDrfFIVne11twJP7ImNgY=
X-Endpoint-Received: by B4 Relay for 3514767322@qq.com/default with auth_id=1791
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

I2C errors were ignored in the initialization, refresh and write paths,
so the driver could cache invalid values or fail silently. Return errors
to the caller and only update cached values after a successful write.

The resolution is now read while holding the update lock in temp_store()
to avoid a race with update_interval_store().

Signed-off-by: Miao Tianzhong <3514767322@qq.com>
---
 drivers/hwmon/ds1621.c | 79 +++++++++++++++++++++++++++++++++++---------------
 1 file changed, 56 insertions(+), 23 deletions(-)

diff --git a/drivers/hwmon/ds1621.c b/drivers/hwmon/ds1621.c
index e5f00a641637..0af860545886 100644
--- a/drivers/hwmon/ds1621.c
+++ b/drivers/hwmon/ds1621.c
@@ -114,7 +114,6 @@ struct ds1621_data {
 	enum chips kind;		/* device type */
 
 	u16 temp[3];			/* Register values, word */
-	u8 conf;			/* Register encoding, combined */
 	u8 zbits;			/* Resolution encoded as number of
 					 * zero bits */
 	u16 update_interval;		/* Conversion rate in milliseconds */
@@ -138,12 +137,16 @@ static inline u16 DS1621_TEMP_TO_REG(long temp, u8 zbits)
 	return temp;
 }
 
-static void ds1621_init_client(struct ds1621_data *data,
-			       struct i2c_client *client)
+static int ds1621_init_client(struct ds1621_data *data,
+			      struct i2c_client *client)
 {
 	u8 conf, new_conf, sreg, resol;
+	int err;
 
-	new_conf = conf = i2c_smbus_read_byte_data(client, DS1621_REG_CONF);
+	err = i2c_smbus_read_byte_data(client, DS1621_REG_CONF);
+	if (err < 0)
+		return err;
+	new_conf = conf = err;
 	/* switch to continuous conversion mode */
 	new_conf &= ~DS1621_REG_CONFIG_1SHOT;
 
@@ -153,8 +156,12 @@ static void ds1621_init_client(struct ds1621_data *data,
 	else if (polarity == 1)
 		new_conf |= DS1621_REG_CONFIG_POLARITY;
 
-	if (conf != new_conf)
-		i2c_smbus_write_byte_data(client, DS1621_REG_CONF, new_conf);
+	if (conf != new_conf) {
+		err = i2c_smbus_write_byte_data(client, DS1621_REG_CONF,
+						new_conf);
+		if (err)
+			return err;
+	}
 
 	switch (data->kind) {
 	case ds1625:
@@ -179,13 +186,14 @@ static void ds1621_init_client(struct ds1621_data *data,
 	}
 
 	/* start conversion */
-	i2c_smbus_write_byte(client, sreg);
+	return i2c_smbus_write_byte(client, sreg);
 }
 
-static struct ds1621_data *ds1621_update_client(struct device *dev)
+static int ds1621_update_client(struct device *dev)
 {
 	struct ds1621_data *data = dev_get_drvdata(dev);
 	struct i2c_client *client = data->client;
+	int err = 0;
 
 	mutex_lock(&data->update_lock);
 
@@ -195,24 +203,36 @@ static struct ds1621_data *ds1621_update_client(struct device *dev)
 
 		dev_dbg(&client->dev, "Starting ds1621 update\n");
 
-		for (i = 0; i < ARRAY_SIZE(data->temp); i++)
-			data->temp[i] = i2c_smbus_read_word_swapped(client,
-							 DS1621_REG_TEMP[i]);
+		for (i = 0; i < ARRAY_SIZE(data->temp); i++) {
+			err = i2c_smbus_read_word_swapped(client,
+							  DS1621_REG_TEMP[i]);
+			if (err < 0)
+				goto unlock;
+			data->temp[i] = err;
+		}
 
 		data->last_updated = jiffies;
 		data->valid = true;
 	}
 
+	err = 0;
+unlock:
 	mutex_unlock(&data->update_lock);
 
-	return data;
+	return err;
 }
 
 static ssize_t temp_show(struct device *dev, struct device_attribute *da,
 			 char *buf)
 {
 	struct sensor_device_attribute *attr = to_sensor_dev_attr(da);
-	struct ds1621_data *data = ds1621_update_client(dev);
+	struct ds1621_data *data = dev_get_drvdata(dev);
+	int err;
+
+	err = ds1621_update_client(dev);
+	if (err)
+		return err;
+
 	return sprintf(buf, "%d\n",
 		       DS1621_TEMP_FROM_REG(data->temp[attr->index]));
 }
@@ -222,6 +242,7 @@ static ssize_t temp_store(struct device *dev, struct device_attribute *da,
 {
 	struct sensor_device_attribute *attr = to_sensor_dev_attr(da);
 	struct ds1621_data *data = dev_get_drvdata(dev);
+	u16 reg;
 	long val;
 	int err;
 
@@ -230,11 +251,13 @@ static ssize_t temp_store(struct device *dev, struct device_attribute *da,
 		return err;
 
 	mutex_lock(&data->update_lock);
-	data->temp[attr->index] = DS1621_TEMP_TO_REG(val, data->zbits);
-	i2c_smbus_write_word_swapped(data->client, DS1621_REG_TEMP[attr->index],
-				     data->temp[attr->index]);
+	reg = DS1621_TEMP_TO_REG(val, data->zbits);
+	err = i2c_smbus_write_word_swapped(data->client,
+					   DS1621_REG_TEMP[attr->index], reg);
+	if (!err)
+		data->temp[attr->index] = reg;
 	mutex_unlock(&data->update_lock);
-	return count;
+	return err < 0 ? err : count;
 }
 
 static int ds1621_read_alarm_flags(struct device *dev, u8 mask)
@@ -323,6 +346,7 @@ static ssize_t update_interval_store(struct device *dev,
 	struct ds1621_data *data = dev_get_drvdata(dev);
 	struct i2c_client *client = data->client;
 	unsigned long convrate;
+	u8 conf;
 	s32 err;
 	int resol = 0;
 
@@ -336,15 +360,21 @@ static ssize_t update_interval_store(struct device *dev,
 		resol++;
 
 	mutex_lock(&data->update_lock);
-	data->conf = i2c_smbus_read_byte_data(client, DS1621_REG_CONF);
-	data->conf &= ~DS1621_REG_CONFIG_RESOL;
-	data->conf |= (resol << DS1621_REG_CONFIG_RESOL_SHIFT);
-	i2c_smbus_write_byte_data(client, DS1621_REG_CONF, data->conf);
+	err = i2c_smbus_read_byte_data(client, DS1621_REG_CONF);
+	if (err < 0)
+		goto unlock;
+	conf = err;
+	conf &= ~DS1621_REG_CONFIG_RESOL;
+	conf |= (resol << DS1621_REG_CONFIG_RESOL_SHIFT);
+	err = i2c_smbus_write_byte_data(client, DS1621_REG_CONF, conf);
+	if (err < 0)
+		goto unlock;
 	data->update_interval = ds1721_convrates[resol];
 	data->zbits = 7 - resol;
+unlock:
 	mutex_unlock(&data->update_lock);
 
-	return count;
+	return err < 0 ? err : count;
 }
 
 static DEVICE_ATTR_RO(alarms);
@@ -390,6 +420,7 @@ static int ds1621_probe(struct i2c_client *client)
 {
 	struct ds1621_data *data;
 	struct device *hwmon_dev;
+	int err;
 
 	data = devm_kzalloc_obj(&client->dev, struct ds1621_data);
 	if (!data)
@@ -401,7 +432,9 @@ static int ds1621_probe(struct i2c_client *client)
 	data->client = client;
 
 	/* Initialize the DS1621 chip */
-	ds1621_init_client(data, client);
+	err = ds1621_init_client(data, client);
+	if (err)
+		return dev_err_probe(&client->dev, err, "failed to initialize chip\n");
 
 	hwmon_dev = devm_hwmon_device_register_with_groups(&client->dev,
 							   client->name, data,

-- 
2.56.1

