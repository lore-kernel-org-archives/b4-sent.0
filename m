From: Joseph Morse <still_@mailum.com>
Date: Sat, 02 Jan 2027 12:25:49 -0500
Subject: [PATCH 1/3] iio: resolver: ad2s90: use guard(mutex) for locking
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270102-iio-guard-mutex-series-v1-1-53fb28228eef@mailum.com>
References: <20270102-iio-guard-mutex-series-v1-0-53fb28228eef@mailum.com>
In-Reply-To: <20270102-iio-guard-mutex-series-v1-0-53fb28228eef@mailum.com>
To: =?utf-8?q?Nuno_S=C3=A1?= <nuno.sa@analog.com>, 
 Michael Hennerich <Michael.Hennerich@analog.com>, 
 Jonathan Cameron <jic23@kernel.org>, David Lechner <dlechner@baylibre.com>, 
 Andy Shevchenko <andy@kernel.org>, Andreas Klinger <ak@it-klinger.de>
Cc: linux@analog.com, linux-iio@vger.kernel.org, 
 Joseph Morse <still_@mailum.com>
X-Mailer: b4 0.14.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798910767; l=1926;
 i=still_@mailum.com; h=from:subject:message-id;
 bh=qvn7ledfw3BU6+5Fn/CnYse3qhZ8tM3KeHKk+Xcqw4Y=;
 b=kR768Wn4xJ4enW8QX+nL0cbp9eeZ0DhT3XNP3LRpD980js2td0JFxWWYKiZQzuQOjB/AhH9UM
 S54HNtcYRI6DoaCvd8V75V8gfhxzMdkH4i826/9zGftsuCWSqgE44dk
X-Developer-Key: i=still_@mailum.com; a=ed25519;
 pk=d7bcGc+qnTDxWd1aJoR3V3NFdLQI+2CPCFcfY0+641o=
X-Endpoint-Received: by B4 Relay for still_@mailum.com/default with auth_id=2077
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Replace the manual mutex_lock() and mutex_unlock() calls in
ad2s90_read_raw() with guard(mutex). Right now, the IIO_CHAN_INFO_RAW
case has to remember to unlock st->lock in two separate places: once if
spi_read() fails and again after unpacking the angle value. With
guard(mutex), the compiler handles unlocking automatically as soon as
execution leaves the scope. That lets the error path return directly
without repeating cleanup boilerplate. It also keeps the lock lifetime
obvious when reading the switch statement from top to bottom. Best of
all, nobody editing this function later can accidentally add a new early
return and leave the mutex locked until the next reboot. Include
linux/cleanup.h so guard() is available.

Signed-off-by: Joseph Morse <still_@mailum.com>
---
 drivers/iio/resolver/ad2s90.c | 12 +++++-------
 1 file changed, 5 insertions(+), 7 deletions(-)

diff --git a/drivers/iio/resolver/ad2s90.c b/drivers/iio/resolver/ad2s90.c
index b7a2dcc42871157141d870556c6a5c51ee036154..98c8e3fdbe6ed9fa32be5e85b83b71a16499514a 100644
--- a/drivers/iio/resolver/ad2s90.c
+++ b/drivers/iio/resolver/ad2s90.c
@@ -5,6 +5,7 @@
  * Copyright (c) 2010-2010 Analog Devices Inc.
  */
 #include <linux/types.h>
+#include <linux/cleanup.h>
 #include <linux/mutex.h>
 #include <linux/device.h>
 #include <linux/spi/spi.h>
@@ -46,16 +47,13 @@ static int ad2s90_read_raw(struct iio_dev *indio_dev,
 		*val2 = 12;
 		return IIO_VAL_FRACTIONAL_LOG2;
 	case IIO_CHAN_INFO_RAW:
-		mutex_lock(&st->lock);
+		guard(mutex)(&st->lock);
+
 		ret = spi_read(st->sdev, st->rx, 2);
-		if (ret < 0) {
-			mutex_unlock(&st->lock);
+		if (ret < 0)
 			return ret;
-		}
-		*val = (((u16)(st->rx[0])) << 4) | ((st->rx[1] & 0xF0) >> 4);
-
-		mutex_unlock(&st->lock);
 
+		*val = (((u16)(st->rx[0])) << 4) | ((st->rx[1] & 0xF0) >> 4);
 		return IIO_VAL_INT;
 	default:
 		break;

-- 
2.47.3

