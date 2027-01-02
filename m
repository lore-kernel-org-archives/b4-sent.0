From: Joseph Morse <still_@mailum.com>
Date: Sat, 02 Jan 2027 12:25:50 -0500
Subject: [PATCH 2/3] iio: proximity: srf08: use guard(mutex) and
 scoped_guard() for locking
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270102-iio-guard-mutex-series-v1-2-53fb28228eef@mailum.com>
References: <20270102-iio-guard-mutex-series-v1-0-53fb28228eef@mailum.com>
In-Reply-To: <20270102-iio-guard-mutex-series-v1-0-53fb28228eef@mailum.com>
To: =?utf-8?q?Nuno_S=C3=A1?= <nuno.sa@analog.com>, 
 Michael Hennerich <Michael.Hennerich@analog.com>, 
 Jonathan Cameron <jic23@kernel.org>, David Lechner <dlechner@baylibre.com>, 
 Andy Shevchenko <andy@kernel.org>, Andreas Klinger <ak@it-klinger.de>
Cc: linux@analog.com, linux-iio@vger.kernel.org, 
 Joseph Morse <still_@mailum.com>
X-Mailer: b4 0.14.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798910767; l=3864;
 i=still_@mailum.com; h=from:subject:message-id;
 bh=NhioDNetfhV5AfJszJtryIi+BW0WXlBIXtrHu+dY854=;
 b=1r2qCOTcpjBeBr1d0FMzF+TGWdAsCHPUFhKa06DwfZWTX3q2GaNQIz0uDBghqUWdkY+/e7C95
 JsLpTiz4VT3DxBgb/UyRStGhyDMKoO5cFfkY/EQZOAu1kbyzjt20S2j
X-Developer-Key: i=still_@mailum.com; a=ed25519;
 pk=d7bcGc+qnTDxWd1aJoR3V3NFdLQI+2CPCFcfY0+641o=
X-Endpoint-Received: by B4 Relay for still_@mailum.com/default with auth_id=2077
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Replace manual mutex_lock() and mutex_unlock() calls in srf08 with
guard(mutex) and scoped_guard(mutex). Right now, functions like
srf08_read_ranging(), srf08_write_range_mm(), and
srf08_write_sensitivity() have to repeat mutex_unlock() before every
single error return. Switching to guard(mutex) lets the compiler drop the
lock automatically as soon as each function exits, while scoped_guard()
keeps the buffer push in srf08_trigger_handler() neatly wrapped without
jumping over a goto label. This trims repetitive unlock boilerplate and
ensures future edits cannot accidentally return with data->lock still
held. Include linux/cleanup.h and linux/mutex.h explicitly.

Signed-off-by: Joseph Morse <still_@mailum.com>
---
 drivers/iio/proximity/srf08.c | 27 +++++++++------------------
 1 file changed, 9 insertions(+), 18 deletions(-)

diff --git a/drivers/iio/proximity/srf08.c b/drivers/iio/proximity/srf08.c
index 35eb3fd7e700c42043b55abbf7ff55dd58112111..1fb02f2f2946e7b4acc120d4790862a14d070273 100644
--- a/drivers/iio/proximity/srf08.c
+++ b/drivers/iio/proximity/srf08.c
@@ -12,10 +12,12 @@
  * https://www.robot-electronics.co.uk/htm/srf02tech.htm
  */
 
+#include <linux/cleanup.h>
 #include <linux/err.h>
 #include <linux/i2c.h>
 #include <linux/delay.h>
 #include <linux/module.h>
+#include <linux/mutex.h>
 #include <linux/bitops.h>
 #include <linux/iio/iio.h>
 #include <linux/iio/sysfs.h>
@@ -120,13 +122,12 @@ static int srf08_read_ranging(struct srf08_data *data)
 	int ret, i;
 	int waittime;
 
-	mutex_lock(&data->lock);
+	guard(mutex)(&data->lock);
 
 	ret = i2c_smbus_write_byte_data(data->client,
 			SRF08_WRITE_COMMAND, SRF08_CMD_RANGING_CM);
 	if (ret < 0) {
 		dev_err(&client->dev, "write command - err: %d\n", ret);
-		mutex_unlock(&data->lock);
 		return ret;
 	}
 
@@ -154,7 +155,6 @@ static int srf08_read_ranging(struct srf08_data *data)
 
 	if (ret >= 255 || ret <= 0) {
 		dev_err(&client->dev, "device not ready\n");
-		mutex_unlock(&data->lock);
 		return -EIO;
 	}
 
@@ -162,13 +162,10 @@ static int srf08_read_ranging(struct srf08_data *data)
 						SRF08_READ_ECHO_1_HIGH);
 	if (ret < 0) {
 		dev_err(&client->dev, "cannot read distance: ret=%d\n", ret);
-		mutex_unlock(&data->lock);
 		return ret;
 	}
 
-	mutex_unlock(&data->lock);
-
-	return ret;
+		return ret;
 }
 
 static irqreturn_t srf08_trigger_handler(int irq, void *p)
@@ -185,7 +182,7 @@ static irqreturn_t srf08_trigger_handler(int irq, void *p)
 	if (scan.chan < 0)
 		goto err;
 
-	mutex_lock(&data->lock);
+	guard(mutex)(&data->lock);
 
 	iio_push_to_buffers_with_ts(indio_dev, &scan, sizeof(scan),
 				    pf->timestamp);
@@ -268,20 +265,17 @@ static ssize_t srf08_write_range_mm(struct srf08_data *data, unsigned int val)
 
 	regval = ret;
 
-	mutex_lock(&data->lock);
+	guard(mutex)(&data->lock);
 
 	ret = i2c_smbus_write_byte_data(client, SRF08_WRITE_RANGE, regval);
 	if (ret < 0) {
 		dev_err(&client->dev, "write_range - err: %d\n", ret);
-		mutex_unlock(&data->lock);
 		return ret;
 	}
 
 	data->range_mm = val;
 
-	mutex_unlock(&data->lock);
-
-	return 0;
+		return 0;
 }
 
 static ssize_t srf08_store_range_mm(struct device *dev,
@@ -355,20 +349,17 @@ static ssize_t srf08_write_sensitivity(struct srf08_data *data,
 	if (i >= data->chip_info->num_sensitivity_avail)
 		return -EINVAL;
 
-	mutex_lock(&data->lock);
+	guard(mutex)(&data->lock);
 
 	ret = i2c_smbus_write_byte_data(client, SRF08_WRITE_MAX_GAIN, regval);
 	if (ret < 0) {
 		dev_err(&client->dev, "write_sensitivity - err: %d\n", ret);
-		mutex_unlock(&data->lock);
 		return ret;
 	}
 
 	data->sensitivity = val;
 
-	mutex_unlock(&data->lock);
-
-	return 0;
+		return 0;
 }
 
 static ssize_t srf08_store_sensitivity(struct device *dev,

-- 
2.47.3

