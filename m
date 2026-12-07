From: Weidong Wang <weidongw@illinois.edu>
Date: Sun, 06 Dec 2026 19:03:47 -0600
Subject: [PATCH] iio: pressure: hp206c: Fix NULL dereference in probe for
 ACPI devices
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261206-kbug-l2432-v1-1-03fb470bb687@illinois.edu>
X-B4-Tracking: v=1; b=H4sIAPIFFmsC/yXMTQ5AMBBA4avIrDWp8ReuIhYtUwZBWkQi7q5Yf
 ov3LnBkmRyUwQWWDna8zB5RGEDTq7kjwa03oMQsQpmJUe+dmDCJUeSFio0upElSBT5YLRk+v1l
 V/3a7HqjZ3gPc9wMG4Un5bgAAAA==
X-Change-ID: 20261206-kbug-l2432-79a3fb90f45a
To: Jonathan Cameron <jic23@kernel.org>
Cc: David Lechner <dlechner@baylibre.com>, 
 =?utf-8?q?Nuno_S=C3=A1?= <nuno.sa@analog.com>, 
 Andy Shevchenko <andy@kernel.org>, Leonard Crestez <cdleonard@gmail.com>, 
 linux-iio@vger.kernel.org, Weidong Wang <weidongw@illinois.edu>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796605427; l=1826;
 i=weidongw@illinois.edu; s=20261108; h=from:subject:message-id;
 bh=/i/VhTXK/2LRkAwiRJ6sj6ToLXqMimX9Yyp+ylS2DFA=;
 b=mIV7tkaFDVl+oYI9PR1F6mjLSoxJwLxZbIdPvQ11KU0DJKTZr+SOq7/3fha4A3oZfBy9eRK2M
 X8UDO3K4xsWCBaJCldgTvnPwZfjj1OUEkXhfVAfOrA/rOjw81FW5eE5
X-Developer-Key: i=weidongw@illinois.edu; a=ed25519;
 pk=DR2S1xPEa5sELrWPfOpvUphJQ2VHC+MDc/wJavE/ifg=
X-Endpoint-Received: by B4 Relay for weidongw@illinois.edu/20261108 with auth_id=1449
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

hp206c_probe() takes the IIO device name from the I2C id table entry
returned by i2c_client_get_device_id(). An ACPI-enumerated client is
named after the ACPI device, which matches no table entry, so the
lookup returns NULL and probe oopses. Use the fixed name "hp206c"
instead.

Found by a static analysis tool.

Fixes: fa4c9c93e93f ("hp206c: Initial support for reading sensor values")
Signed-off-by: Weidong Wang <weidongw@illinois.edu>
---
The fix and the changelog were drafted with AI assistance (Claude Code,
with a second review by OpenAI Codex), then reviewed by the submitter.

Testing:
- Compile-tested on x86_64 (allmodconfig, W=1):
  drivers/iio/pressure/hp206c.o; no new warnings.
- checkpatch.pl --strict: no errors or warnings.
---
 drivers/iio/pressure/hp206c.c | 3 +--
 1 file changed, 1 insertion(+), 2 deletions(-)

diff --git a/drivers/iio/pressure/hp206c.c b/drivers/iio/pressure/hp206c.c
index ee34c8908b74..401aebba5abb 100644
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

---
base-commit: 23c47e17ad8c18057f17be2a5beeccde9b5ca112
change-id: 20261206-kbug-l2432-79a3fb90f45a

Best regards,
--  
Weidong Wang <weidongw@illinois.edu>

