From: Weidong Wang <weidongw@illinois.edu>
Date: Mon, 07 Dec 2026 15:15:50 -0600
Subject: [PATCH v2 2/2] iio: pressure: hp206c: Use a fixed name for the IIO
 device
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261207-kbug-l2432-v2-2-bc28f39879f9@illinois.edu>
References: <20261207-kbug-l2432-v2-0-bc28f39879f9@illinois.edu>
In-Reply-To: <20261207-kbug-l2432-v2-0-bc28f39879f9@illinois.edu>
To: Jonathan Cameron <jic23@kernel.org>
Cc: David Lechner <dlechner@baylibre.com>, 
 =?utf-8?q?Nuno_S=C3=A1?= <nuno.sa@analog.com>, 
 Andy Shevchenko <andy@kernel.org>, Joshua Crofts <crofts@kernel.org>, 
 Leonard Crestez <cdleonard@gmail.com>, linux-iio@vger.kernel.org, 
 Weidong Wang <weidongw@illinois.edu>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796678148; l=1288;
 i=weidongw@illinois.edu; s=20261108; h=from:subject:message-id;
 bh=TZo/XOHS7Sc7jmZCFAxgLL1Qy+hy9XLPe68VMQwBEVo=;
 b=4vEXw3wGijFz4zYKPCJfXXFuB4DLzHRSDOc5USUkzYj8mwOuU15D93SU+hx9cZk0CjU+AwGU+
 ijE0QMEHUbMBnvY0vj+ELnZfcPAtKZdu69u1xJ92b9dYkPfi+yG9krn
X-Developer-Key: i=weidongw@illinois.edu; a=ed25519;
 pk=DR2S1xPEa5sELrWPfOpvUphJQ2VHC+MDc/wJavE/ifg=
X-Endpoint-Received: by B4 Relay for weidongw@illinois.edu/20261108 with auth_id=1449
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

hp206c_probe() takes the IIO device name from the I2C id table entry
returned by i2c_client_get_device_id(). The driver supports a single
chip, so use the fixed name "hp206c" instead and drop the lookup, which
would return NULL for a client that matches no table entry.

Reviewed-by: Joshua Crofts <crofts@kernel.org>
Signed-off-by: Weidong Wang <weidongw@illinois.edu>
---
 drivers/iio/pressure/hp206c.c | 3 +--
 1 file changed, 1 insertion(+), 2 deletions(-)

diff --git a/drivers/iio/pressure/hp206c.c b/drivers/iio/pressure/hp206c.c
index e8e4ccaef859..1f306d271df9 100644
--- a/drivers/iio/pressure/hp206c.c
+++ b/drivers/iio/pressure/hp206c.c
@@ -353,7 +353,6 @@ static const struct iio_info hp206c_info = {
 
 static int hp206c_probe(struct i2c_client *client)
 {
-	const struct i2c_device_id *id = i2c_client_get_device_id(client);
 	struct iio_dev *indio_dev;
 	struct hp206c_data *data;
 	int ret;
@@ -376,7 +375,7 @@ static int hp206c_probe(struct i2c_client *client)
 	mutex_init(&data->mutex);
 
 	indio_dev->info = &hp206c_info;
-	indio_dev->name = id->name;
+	indio_dev->name = "hp206c";
 	indio_dev->modes = INDIO_DIRECT_MODE;
 	indio_dev->channels = hp206c_channels;
 	indio_dev->num_channels = ARRAY_SIZE(hp206c_channels);

-- 
2.54.0

