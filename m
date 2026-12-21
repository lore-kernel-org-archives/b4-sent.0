From: Weidong Wang <weidongw@illinois.edu>
Date: Mon, 21 Dec 2026 16:42:50 -0600
Subject: [PATCH v3 2/2] iio: temperature: mlx90635: Reject zero emissivity
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261221-kbug-l2491-v3-2-b059ea89621c@illinois.edu>
References: <20261221-kbug-l2491-v3-0-b059ea89621c@illinois.edu>
In-Reply-To: <20261221-kbug-l2491-v3-0-b059ea89621c@illinois.edu>
To: Jonathan Cameron <jic23@kernel.org>
Cc: Crt Mori <cmo@melexis.com>, David Lechner <dlechner@baylibre.com>, 
 =?utf-8?q?Nuno_S=C3=A1?= <nuno.sa@analog.com>, 
 Andy Shevchenko <andy@kernel.org>, linux-iio@vger.kernel.org, 
 Weidong Wang <weidongw@illinois.edu>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797892968; l=1942;
 i=weidongw@illinois.edu; s=20261108; h=from:subject:message-id;
 bh=KZolTonDYIxeTTN5UehSRofmsYIJnlBKKlbQuS4avc8=;
 b=6M954xm5h0DpsaYbQj3NwMckFKPnNRgeAAVu9B59jkg4ScObZ5iYjiUCsAfWwblJtzNSos7gQ
 z0Etc4W4CxgC8sRKl46lXX1EtU8dY79IoD6XJHnsFFOqN8yMzHbcvXw
X-Developer-Key: i=weidongw@illinois.edu; a=ed25519;
 pk=DR2S1xPEa5sELrWPfOpvUphJQ2VHC+MDc/wJavE/ifg=
X-Endpoint-Received: by B4 Relay for weidongw@illinois.edu/20261108 with auth_id=1449
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

mlx90635_write_raw() accepts emissivity values below 0.001, which are
stored as 0. The object temperature calculation then divides by a
value proportional to the emissivity, so the next object temperature
read triggers a divide by zero and an oops.

Reject emissivity values that would be stored as 0, and return -ERANGE
for positive out-of-range values.

Fixes: a1d1ba5e1c28 ("iio: temperature: mlx90635 MLX90635 IR Temperature sensor")
Acked-by: Crt Mori <cmo@melexis.com>
Signed-off-by: Weidong Wang <weidongw@illinois.edu>
---
 drivers/iio/temperature/mlx90635.c | 12 ++++++++----
 1 file changed, 8 insertions(+), 4 deletions(-)

diff --git a/drivers/iio/temperature/mlx90635.c b/drivers/iio/temperature/mlx90635.c
index 48c760c980f3..88aa4f6c0279 100644
--- a/drivers/iio/temperature/mlx90635.c
+++ b/drivers/iio/temperature/mlx90635.c
@@ -118,7 +118,7 @@
  *	  measurement to ensure data consistency
  * @regmap: Regmap of the device registers
  * @regmap_ee: Regmap of the device EEPROM which can be cached
- * @emissivity: Object emissivity from 0 to 1000 where 1000 = 1
+ * @emissivity: Object emissivity from 1 to 1000 where 1000 = 1
  * @regulator: Regulator of the device
  * @powerstatus: Current POWER status of the device
  * @interaction_ts: Timestamp of the last temperature read that is used
@@ -765,10 +765,14 @@ static int mlx90635_write_raw(struct iio_dev *indio_dev,
 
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
 	case IIO_CHAN_INFO_SAMP_FREQ:

-- 
2.56.1

