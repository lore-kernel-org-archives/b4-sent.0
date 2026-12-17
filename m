From: =?utf-8?q?Jessica_H=C3=B6ck?= <thedirtypanda001@gmail.com>
Date: Thu, 17 Dec 2026 16:54:17 +0100
Subject: [PATCH] iio: humidity: htu21: use octal permissions
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
Message-Id: <20261217-b4-iio-htu21-octal-perms-v1-1-db63b0a61968@gmail.com>
X-B4-Tracking: v=1; b=H4sIAKgFJGsC/yXMQQqDMBBA0avIrDvQjGKKVyldJHHUKdVIJpaCe
 HfTdvkW/++gnIQVumqHxG9RiUuBuVQQJreMjNIXA12pNWQs+gZFIk55I4MxZPfCldOsWPuhts7
 zjRoLJV8TD/L5re+Pv3XzTw75+4PjOAEMAWTefAAAAA==
X-Change-ID: 20261217-b4-iio-htu21-octal-perms-3bf37abe8247
To: Jonathan Cameron <jic23@kernel.org>, 
 David Lechner <dlechner@baylibre.com>, 
 =?utf-8?q?Nuno_S=C3=A1?= <nuno.sa@analog.com>, 
 Andy Shevchenko <andy@kernel.org>
Cc: linux-iio@vger.kernel.org, 
 =?utf-8?q?Jessica_H=C3=B6ck?= <thedirtypanda001@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797522867; l=1201;
 i=thedirtypanda001@gmail.com; h=from:subject:message-id;
 bh=mCOsj4kH164GLTZhqbyQ07HbgXHFZ/DHWB5/CFYgFYk=;
 b=jm9uag4r4sYOC/ZBJNoc3AGOJFNkVJ0W3rgOJSVHAaM58iVP9ZFUWpPp7OrTu32H6LmNkeeg6
 G92ghoLlCPbA/4XkJNguQKu3ZpOdryutvQFXhHeBOUcrZGWCdkFmYn4
X-Developer-Key: i=thedirtypanda001@gmail.com; a=ed25519;
 pk=r3RWSQDcZ1ZPSZzOZaryoWMxxfJPBDViV6zfaRNeO6Q=
X-Endpoint-Received: by B4 Relay for thedirtypanda001@gmail.com/default with auth_id=1840
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Replace symbolic permissions (S_IRUGO and S_IRUGO | S_IWUSR) with
their octal equivalents (0444 and 0644) to follow the kernel coding
style and fix checkpatch.pl warnings.

Signed-off-by: Jessica Höck <thedirtypanda001@gmail.com>
---
 drivers/iio/humidity/htu21.c | 4 ++--
 1 file changed, 2 insertions(+), 2 deletions(-)

diff --git a/drivers/iio/humidity/htu21.c b/drivers/iio/humidity/htu21.c
index a9dbf08b4f1a..fe7192d142ec 100644
--- a/drivers/iio/humidity/htu21.c
+++ b/drivers/iio/humidity/htu21.c
@@ -154,9 +154,9 @@ static ssize_t htu21_write_heater(struct device *dev,
 }
 
 static IIO_CONST_ATTR_SAMP_FREQ_AVAIL(htu21_show_samp_freq);
-static IIO_DEVICE_ATTR(battery_low, S_IRUGO,
+static IIO_DEVICE_ATTR(battery_low, 0444,
 		       htu21_show_battery_low, NULL, 0);
-static IIO_DEVICE_ATTR(heater_enable, S_IRUGO | S_IWUSR,
+static IIO_DEVICE_ATTR(heater_enable, 0644,
 		       htu21_show_heater, htu21_write_heater, 0);
 
 static struct attribute *htu21_attributes[] = {

---
base-commit: d0ac0ed03397698072d7b3b146b75cef734b70f9
change-id: 20261217-b4-iio-htu21-octal-perms-3bf37abe8247

Best regards,
--  
Jessica Höck <thedirtypanda001@gmail.com>

