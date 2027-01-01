From: Joseph Morse <still_@mailum.com>
Date: Fri, 01 Jan 2027 11:36:49 -0500
Subject: [PATCH] iio: common: ms_sensors: use guard(mutex) for locking
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270101-iio-ms-sensors-guard-v1-1-67379e4b7600@mailum.com>
X-B4-Tracking: v=1; b=H4sIACDWN2sC/x3MPQqAMAxA4atIZgON4O9VxKHYqBlsJUERxLtbH
 L/hvQeMVdhgKB5QvsQkxQwqC5g3H1dGCdlQuap15AhFEu6GxtGSGq6n14D9Qt5RPfvQdJDTQ3m
 R+9+O0/t+tETZBWYAAAA=
X-Change-ID: 20270101-iio-ms-sensors-guard-9f1a015cad68
To: Jonathan Cameron <jic23@kernel.org>, 
 David Lechner <dlechner@baylibre.com>, 
 =?utf-8?q?Nuno_S=C3=A1?= <nuno.sa@analog.com>, 
 Andy Shevchenko <andy@kernel.org>
Cc: linux-iio@vger.kernel.org, Joseph Morse <still_@mailum.com>
X-Mailer: b4 0.14.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798821467; l=4140;
 i=still_@mailum.com; h=from:subject:message-id;
 bh=j4ijox2EqSQpt2XwIo2ZjbQv1Mtru+/4dmrr8fw/OvM=;
 b=mrpExBObLwX5VVVsr6RsTacg85+UWHRQNuK4hx40537eNOYl2D1aveTapOZT5zULOwGWfQ3zE
 55eqyOdFor8Dmlt3VzQO4R0FxaYxo82eVylzliYp/zi74k2GO0kEK2i
X-Developer-Key: i=still_@mailum.com; a=ed25519;
 pk=d7bcGc+qnTDxWd1aJoR3V3NFdLQI+2CPCFcfY0+641o=
X-Endpoint-Received: by B4 Relay for still_@mailum.com/default with auth_id=2077
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Use guard(mutex) instead of manual mutex_lock() and mutex_unlock() calls
to clean up the error paths.

Signed-off-by: Joseph Morse <still_@mailum.com>
---
 drivers/iio/common/ms_sensors/ms_sensors_i2c.c | 27 +++++++++-----------------
 1 file changed, 9 insertions(+), 18 deletions(-)

diff --git a/drivers/iio/common/ms_sensors/ms_sensors_i2c.c b/drivers/iio/common/ms_sensors/ms_sensors_i2c.c
index 1960a2ce82a8ba4895738a6cda67a6950077d272..076a8f12eb23bd0cdc66f9aec2a8f5ec9cae144b 100644
--- a/drivers/iio/common/ms_sensors/ms_sensors_i2c.c
+++ b/drivers/iio/common/ms_sensors/ms_sensors_i2c.c
@@ -5,6 +5,7 @@
  * Copyright (c) 2015 Measurement-Specialties
  */
 
+#include <linux/cleanup.h>
 #include <linux/module.h>
 #include <linux/iio/iio.h>
 #include <linux/device.h>
@@ -318,9 +319,8 @@ ssize_t ms_sensors_show_battery_low(struct ms_ht_dev *dev_data,
 	int ret;
 	u8 config_reg;
 
-	mutex_lock(&dev_data->lock);
+	guard(mutex)(&dev_data->lock);
 	ret = ms_sensors_read_config_reg(dev_data->client, &config_reg);
-	mutex_unlock(&dev_data->lock);
 	if (ret)
 		return ret;
 
@@ -345,9 +345,8 @@ ssize_t ms_sensors_show_heater(struct ms_ht_dev *dev_data,
 	u8 config_reg;
 	int ret;
 
-	mutex_lock(&dev_data->lock);
+	guard(mutex)(&dev_data->lock);
 	ret = ms_sensors_read_config_reg(dev_data->client, &config_reg);
-	mutex_unlock(&dev_data->lock);
 	if (ret)
 		return ret;
 
@@ -380,12 +379,10 @@ ssize_t ms_sensors_write_heater(struct ms_ht_dev *dev_data,
 	if (val > 1)
 		return -EINVAL;
 
-	mutex_lock(&dev_data->lock);
+	guard(mutex)(&dev_data->lock);
 	ret = ms_sensors_read_config_reg(dev_data->client, &config_reg);
-	if (ret) {
-		mutex_unlock(&dev_data->lock);
+	if (ret)
 		return ret;
-	}
 
 	config_reg &= 0xFB;
 	config_reg |= val << 2;
@@ -393,7 +390,6 @@ ssize_t ms_sensors_write_heater(struct ms_ht_dev *dev_data,
 	ret = i2c_smbus_write_byte_data(dev_data->client,
 					MS_SENSORS_CONFIG_REG_WRITE,
 					config_reg);
-	mutex_unlock(&dev_data->lock);
 	if (ret) {
 		dev_err(&dev_data->client->dev, "Unable to write config register\n");
 		return ret;
@@ -421,13 +417,12 @@ int ms_sensors_ht_read_temperature(struct ms_ht_dev *dev_data,
 	u32 adc;
 	u16 delay;
 
-	mutex_lock(&dev_data->lock);
+	guard(mutex)(&dev_data->lock);
 	delay = ms_sensors_ht_t_conversion_time[dev_data->res_index];
 	ret = ms_sensors_convert_and_read(dev_data->client,
 					  MS_SENSORS_HT_T_CONVERSION_START,
 					  MS_SENSORS_NO_READ_CMD,
 					  delay, &adc);
-	mutex_unlock(&dev_data->lock);
 	if (ret)
 		return ret;
 
@@ -462,13 +457,12 @@ int ms_sensors_ht_read_humidity(struct ms_ht_dev *dev_data,
 	u32 adc;
 	u16 delay;
 
-	mutex_lock(&dev_data->lock);
+	guard(mutex)(&dev_data->lock);
 	delay = ms_sensors_ht_h_conversion_time[dev_data->res_index];
 	ret = ms_sensors_convert_and_read(dev_data->client,
 					  MS_SENSORS_HT_H_CONVERSION_START,
 					  MS_SENSORS_NO_READ_CMD,
 					  delay, &adc);
-	mutex_unlock(&dev_data->lock);
 	if (ret)
 		return ret;
 
@@ -625,7 +619,7 @@ int ms_sensors_read_temp_and_pressure(struct ms_tp_dev *dev_data,
 	s64 off, sens, t2, off2, sens2;
 	u16 *prom = dev_data->prom, delay;
 
-	mutex_lock(&dev_data->lock);
+	guard(mutex)(&dev_data->lock);
 	delay = ms_sensors_tp_conversion_time[dev_data->res_index];
 
 	ret = ms_sensors_convert_and_read(
@@ -634,10 +628,8 @@ int ms_sensors_read_temp_and_pressure(struct ms_tp_dev *dev_data,
 						dev_data->res_index * 2,
 					MS_SENSORS_TP_ADC_READ,
 					delay, &t_adc);
-	if (ret) {
-		mutex_unlock(&dev_data->lock);
+	if (ret)
 		return ret;
-	}
 
 	ret = ms_sensors_convert_and_read(
 					dev_data->client,
@@ -645,7 +637,6 @@ int ms_sensors_read_temp_and_pressure(struct ms_tp_dev *dev_data,
 						dev_data->res_index * 2,
 					MS_SENSORS_TP_ADC_READ,
 					delay, &p_adc);
-	mutex_unlock(&dev_data->lock);
 	if (ret)
 		return ret;
 

---
base-commit: 7fb701e686ca2395cb196a473617499557d0e56c
change-id: 20270101-iio-ms-sensors-guard-9f1a015cad68

Best regards,
-- 
Joseph Morse <still_@mailum.com>

