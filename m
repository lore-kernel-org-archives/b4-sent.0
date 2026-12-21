From: Weidong Wang <weidongw@illinois.edu>
Date: Mon, 21 Dec 2026 16:42:49 -0600
Subject: [PATCH v3 1/2] iio: temperature: mlx90632: Reject zero emissivity
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261221-kbug-l2491-v3-1-b059ea89621c@illinois.edu>
References: <20261221-kbug-l2491-v3-0-b059ea89621c@illinois.edu>
In-Reply-To: <20261221-kbug-l2491-v3-0-b059ea89621c@illinois.edu>
To: Jonathan Cameron <jic23@kernel.org>
Cc: Crt Mori <cmo@melexis.com>, David Lechner <dlechner@baylibre.com>, 
 =?utf-8?q?Nuno_S=C3=A1?= <nuno.sa@analog.com>, 
 Andy Shevchenko <andy@kernel.org>, linux-iio@vger.kernel.org, 
 Weidong Wang <weidongw@illinois.edu>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797892968; l=1939;
 i=weidongw@illinois.edu; s=20261108; h=from:subject:message-id;
 bh=nyXRpo9EizP2xpcZB0Toz3taqoKe27puxOfXBPvbCrw=;
 b=zpkBvI+14RPm5SgSDALGc0Ukj3qVZD8DQN9+iOKdiWE0J2pd4+1bAjEVwRSNuNM0BiA7ZATvm
 JJSsbbULMQHB1YJJD5R/l+YBsdjnvtwJxiUQyKlKK/RuJ2Lr7MGPNGI
X-Developer-Key: i=weidongw@illinois.edu; a=ed25519;
 pk=DR2S1xPEa5sELrWPfOpvUphJQ2VHC+MDc/wJavE/ifg=
X-Endpoint-Received: by B4 Relay for weidongw@illinois.edu/20261108 with auth_id=1449
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

mlx90632_write_raw() accepts emissivity values below 0.001, which are
stored as 0. The object temperature calculation then divides by a
value proportional to the emissivity, so the next object temperature
read triggers a divide by zero and an oops.

Reject emissivity values that would be stored as 0, and return -ERANGE
for positive out-of-range values.

Fixes: c87742abfc80 ("iio: temperature: Adding support for MLX90632")
Acked-by: Crt Mori <cmo@melexis.com>
Signed-off-by: Weidong Wang <weidongw@illinois.edu>
---
 drivers/iio/temperature/mlx90632.c | 12 ++++++++----
 1 file changed, 8 insertions(+), 4 deletions(-)

diff --git a/drivers/iio/temperature/mlx90632.c b/drivers/iio/temperature/mlx90632.c
index 74ae36f74e8b..670cccde723a 100644
--- a/drivers/iio/temperature/mlx90632.c
+++ b/drivers/iio/temperature/mlx90632.c
@@ -143,7 +143,7 @@
  * @client: I2C client of the device
  * @lock: Internal mutex for multiple reads for single measurement
  * @regmap: Regmap of the device
- * @emissivity: Object emissivity from 0 to 1000 where 1000 = 1.
+ * @emissivity: Object emissivity from 1 to 1000 where 1000 = 1.
  * @mtyp: Measurement type physical sensor configuration for extended range
  *        calculations
  * @object_ambient_temperature: Ambient temperature at object (might differ of
@@ -1058,10 +1058,14 @@ static int mlx90632_write_raw(struct iio_dev *indio_dev,
 
 	switch (mask) {
 	case IIO_CHAN_INFO_CALIBEMISSIVITY:
-		/* Confirm we are within 0 and 1.0 */
-		if (val < 0 || val2 < 0 || val > 1 ||
-		    (val == 1 && val2 != 0))
+		/* Accept only positive values */
+		if (val < 0 || val2 < 0)
 			return -EINVAL;
+
+		/* Confirm we are within 0.001 and 1.0 */
+		if (val > 1 || (val == 1 && val2 != 0) || (val == 0 && val2 < 1000))
+			return -ERANGE;
+
 		data->emissivity = val * 1000 + val2 / 1000;
 		return 0;
 	case IIO_CHAN_INFO_CALIBAMBIENT:

-- 
2.56.1

