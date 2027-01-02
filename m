From: Joseph Morse <still_@mailum.com>
Date: Sat, 02 Jan 2027 12:25:51 -0500
Subject: [PATCH 3/3] iio: amplifiers: hmc425a: use guard(mutex) and
 scoped_guard() for locking
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270102-iio-guard-mutex-series-v1-3-53fb28228eef@mailum.com>
References: <20270102-iio-guard-mutex-series-v1-0-53fb28228eef@mailum.com>
In-Reply-To: <20270102-iio-guard-mutex-series-v1-0-53fb28228eef@mailum.com>
To: =?utf-8?q?Nuno_S=C3=A1?= <nuno.sa@analog.com>, 
 Michael Hennerich <Michael.Hennerich@analog.com>, 
 Jonathan Cameron <jic23@kernel.org>, David Lechner <dlechner@baylibre.com>, 
 Andy Shevchenko <andy@kernel.org>, Andreas Klinger <ak@it-klinger.de>
Cc: linux@analog.com, linux-iio@vger.kernel.org, 
 Joseph Morse <still_@mailum.com>
X-Mailer: b4 0.14.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798910767; l=2968;
 i=still_@mailum.com; h=from:subject:message-id;
 bh=OWg8J7peCaZLyq8bn6mGyeKKPB4ruF/g5skkoCxRu5Q=;
 b=nRr0OU8Z2+0jjCGtDqz9TK88h6QRSpsXYXKtaPQZTGCWeonAzqgBK83FhBjhYb4vkMXaBbcu2
 Nzs5FPlcw1uDWaChHEpTAHvqpAdSEzqpM2xweL0oYPsrrGg60gdBzTb
X-Developer-Key: i=still_@mailum.com; a=ed25519;
 pk=d7bcGc+qnTDxWd1aJoR3V3NFdLQI+2CPCFcfY0+641o=
X-Endpoint-Received: by B4 Relay for still_@mailum.com/default with auth_id=2077
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Replace manual mutex_lock() and mutex_unlock() calls with guard(mutex)
and scoped_guard(mutex) in the read, write, and powerdown callbacks.
This lets each branch return directly instead of breaking out to a
shared unlock dance at the bottom of the function. As a bonus, nobody
can accidentally add a new early return later and leave the mutex
locked forever.

Signed-off-by: Joseph Morse <still_@mailum.com>
---
 drivers/iio/amplifiers/hmc425a.c | 42 +++++++++++++++++++---------------------
 1 file changed, 20 insertions(+), 22 deletions(-)

diff --git a/drivers/iio/amplifiers/hmc425a.c b/drivers/iio/amplifiers/hmc425a.c
index 85bfc8dcc5fb00b0b0753ceee5bfae90b7dd171a..094ee64a70f22b9b51f4dfabbb430ad37c242d54 100644
--- a/drivers/iio/amplifiers/hmc425a.c
+++ b/drivers/iio/amplifiers/hmc425a.c
@@ -6,6 +6,7 @@
  */
 
 #include <linux/bits.h>
+#include <linux/cleanup.h>
 #include <linux/bitops.h>
 #include <linux/device.h>
 #include <linux/err.h>
@@ -15,6 +16,7 @@
 #include <linux/kernel.h>
 #include <linux/math.h>
 #include <linux/module.h>
+#include <linux/mutex.h>
 #include <linux/platform_device.h>
 #include <linux/property.h>
 #include <linux/slab.h>
@@ -171,20 +173,18 @@ static int hmc425a_read_raw(struct iio_dev *indio_dev,
 	struct hmc425a_state *st = iio_priv(indio_dev);
 	int ret;
 
-	mutex_lock(&st->lock);
+	guard(mutex)(&st->lock);
+
 	switch (m) {
 	case IIO_CHAN_INFO_HARDWAREGAIN:
 		ret = code_to_gain_dB(st, val, val2);
 		if (ret)
-			break;
-		ret = IIO_VAL_INT_PLUS_MICRO_DB;
-		break;
+			return ret;
+
+		return IIO_VAL_INT_PLUS_MICRO_DB;
 	default:
-		ret = -EINVAL;
+		return -EINVAL;
 	}
-	mutex_unlock(&st->lock);
-
-	return ret;
 };
 
 static int hmc425a_write_raw(struct iio_dev *indio_dev,
@@ -194,22 +194,19 @@ static int hmc425a_write_raw(struct iio_dev *indio_dev,
 	struct hmc425a_state *st = iio_priv(indio_dev);
 	int code = 0, ret;
 
-	mutex_lock(&st->lock);
+	guard(mutex)(&st->lock);
+
 	switch (mask) {
 	case IIO_CHAN_INFO_HARDWAREGAIN:
 		ret = gain_dB_to_code(st, val, val2, &code);
 		if (ret)
-			break;
-		st->gain = code;
+			return ret;
 
-		ret = hmc425a_write(indio_dev, st->gain);
-		break;
+		st->gain = code;
+		return hmc425a_write(indio_dev, st->gain);
 	default:
-		ret = -EINVAL;
+		return -EINVAL;
 	}
-	mutex_unlock(&st->lock);
-
-	return ret;
 }
 
 static int hmc425a_write_raw_get_fmt(struct iio_dev *indio_dev,
@@ -254,11 +251,12 @@ static ssize_t ltc6373_write_powerdown(struct iio_dev *indio_dev,
 	if (ret)
 		return ret;
 
-	mutex_lock(&st->lock);
-	st->powerdown = powerdown;
-	code = (powerdown) ? LTC6373_SHUTDOWN : st->gain;
-	hmc425a_write(indio_dev, code);
-	mutex_unlock(&st->lock);
+	scoped_guard(mutex, &st->lock) {
+		st->powerdown = powerdown;
+		code = (powerdown) ? LTC6373_SHUTDOWN : st->gain;
+		hmc425a_write(indio_dev, code);
+	}
+
 	return len;
 }
 

-- 
2.47.3

