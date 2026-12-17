From: Miao Tianzhong <3514767322@qq.com>
Date: Thu, 17 Dec 2026 23:11:14 +0800
Subject: [PATCH v3 4/6] hwmon: (ds1621) wait for nonvolatile writes
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261217-ds1621-v1-v3-4-f56f685d27f4@qq.com>
References: <20261217-ds1621-v1-v3-0-f56f685d27f4@qq.com>
In-Reply-To: <20261217-ds1621-v1-v3-0-f56f685d27f4@qq.com>
To: Guenter Roeck <linux@roeck-us.net>
Cc: linux-hwmon@vger.kernel.org, devicetree@vger.kernel.org, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Miao Tianzhong <3514767322@qq.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797520272; l=2708;
 i=3514767322@qq.com; s=default; h=from:subject:message-id;
 bh=h7qgNFV9vPrV64BmI7AujikEt8Rekf3WHCD1j4A2CAY=;
 b=h5TxNyZVrZ5kh4CLRMIKZR5sxQYnmFtAFCP65E7pCqAPD6nNWuXRCx/ZeKcYpXTgXt/KdxtYs
 gF0IsVZNDmICll618POMifqy2Zr65tilMjAypd2JS2aZz26YuoA3pdJ
X-Developer-Key: i=3514767322@qq.com; a=ed25519;
 pk=VaXiL+9MRiErF9XrJB+1t1IDrfFIVne11twJP7ImNgY=
X-Endpoint-Received: by B4 Relay for 3514767322@qq.com/default with auth_id=1791
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

TH, TL and the configuration register are stored in nonvolatile memory.
A write can take up to 10 ms, and a second write issued too early can be
lost. Poll the NVB bit after such writes instead of returning immediately.

The DS1721 has no NVB bit and is skipped.

Signed-off-by: Miao Tianzhong <3514767322@qq.com>
---
 drivers/hwmon/ds1621.c | 34 +++++++++++++++++++++++++++++++++-
 1 file changed, 33 insertions(+), 1 deletion(-)

diff --git a/drivers/hwmon/ds1621.c b/drivers/hwmon/ds1621.c
index 0af860545886..a993ac7b6e43 100644
--- a/drivers/hwmon/ds1621.c
+++ b/drivers/hwmon/ds1621.c
@@ -29,6 +29,7 @@
 #include <linux/hwmon.h>
 #include <linux/hwmon-sysfs.h>
 #include <linux/err.h>
+#include <linux/delay.h>
 #include <linux/mutex.h>
 #include <linux/sysfs.h>
 #include <linux/kernel.h>
@@ -137,6 +138,26 @@ static inline u16 DS1621_TEMP_TO_REG(long temp, u8 zbits)
 	return temp;
 }
 
+static int ds1621_wait_nvb(struct ds1621_data *data)
+{
+	struct i2c_client *client = data->client;
+	int i, conf;
+
+	if (data->kind == ds1721)
+		return 0;
+
+	for (i = 0; i < 20; i++) {
+		conf = i2c_smbus_read_byte_data(client, DS1621_REG_CONF);
+		if (conf < 0)
+			return conf;
+		if (!(conf & DS1621_REG_CONFIG_NVB))
+			return 0;
+		usleep_range(1000, 1500);
+	}
+
+	return -ETIMEDOUT;
+}
+
 static int ds1621_init_client(struct ds1621_data *data,
 			      struct i2c_client *client)
 {
@@ -161,6 +182,9 @@ static int ds1621_init_client(struct ds1621_data *data,
 						new_conf);
 		if (err)
 			return err;
+		err = ds1621_wait_nvb(data);
+		if (err)
+			return err;
 	}
 
 	switch (data->kind) {
@@ -254,8 +278,10 @@ static ssize_t temp_store(struct device *dev, struct device_attribute *da,
 	reg = DS1621_TEMP_TO_REG(val, data->zbits);
 	err = i2c_smbus_write_word_swapped(data->client,
 					   DS1621_REG_TEMP[attr->index], reg);
-	if (!err)
+	if (!err) {
 		data->temp[attr->index] = reg;
+		err = ds1621_wait_nvb(data);
+	}
 	mutex_unlock(&data->update_lock);
 	return err < 0 ? err : count;
 }
@@ -299,6 +325,9 @@ static int ds1621_read_alarm_flags(struct device *dev, u8 mask)
 							new_conf);
 			if (err < 0)
 				goto unlock;
+			err = ds1621_wait_nvb(data);
+			if (err < 0)
+				goto unlock;
 		}
 	}
 
@@ -367,6 +396,9 @@ static ssize_t update_interval_store(struct device *dev,
 	conf &= ~DS1621_REG_CONFIG_RESOL;
 	conf |= (resol << DS1621_REG_CONFIG_RESOL_SHIFT);
 	err = i2c_smbus_write_byte_data(client, DS1621_REG_CONF, conf);
+	if (err < 0)
+		goto unlock;
+	err = ds1621_wait_nvb(data);
 	if (err < 0)
 		goto unlock;
 	data->update_interval = ds1721_convrates[resol];

-- 
2.56.1

