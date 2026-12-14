From: Weidong Wang <weidongw@illinois.edu>
Date: Sun, 13 Dec 2026 18:20:01 -0600
Subject: [PATCH v2 2/2] iio: temperature: mlx90635: Reject zero emissivity
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-kbug-l2491-v2-2-2f19634095d2@illinois.edu>
References: <20261213-kbug-l2491-v2-0-2f19634095d2@illinois.edu>
In-Reply-To: <20261213-kbug-l2491-v2-0-2f19634095d2@illinois.edu>
To: Jonathan Cameron <jic23@kernel.org>
Cc: Crt Mori <cmo@melexis.com>, David Lechner <dlechner@baylibre.com>, 
 =?utf-8?q?Nuno_S=C3=A1?= <nuno.sa@analog.com>, 
 Andy Shevchenko <andy@kernel.org>, linux-iio@vger.kernel.org, 
 Weidong Wang <weidongw@illinois.edu>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797207599; l=1259;
 i=weidongw@illinois.edu; s=20261108; h=from:subject:message-id;
 bh=WKI+7kXPqPiUNzNJn7K04A9ihsUUGQEd4ozUNgPEHvU=;
 b=BZl+6U+8fZJ7y2o5Extv89F9asa09Wxn5GJHu0Ji8QXki4NedOZoA3YVK+VqE7t0RhOIMqKuD
 dv9IO7k5c1zD0On5C+GCTUenROfGJ5JcfgnUxtc9J70HH4DXLvCpBtS
X-Developer-Key: i=weidongw@illinois.edu; a=ed25519;
 pk=DR2S1xPEa5sELrWPfOpvUphJQ2VHC+MDc/wJavE/ifg=
X-Endpoint-Received: by B4 Relay for weidongw@illinois.edu/20261108 with auth_id=1449
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

mlx90635_write_raw() accepts emissivity values below 0.001, which are
stored as 0. The object temperature calculation then divides by a value
proportional to the emissivity, so the next object temperature read
triggers a divide by zero and an oops.

Reject emissivity values that would be stored as 0.

Found by a static analysis tool.

Fixes: a1d1ba5e1c28 ("iio: temperature: mlx90635 MLX90635 IR Temperature sensor")
Signed-off-by: Weidong Wang <weidongw@illinois.edu>
---
 drivers/iio/temperature/mlx90635.c | 4 ++--
 1 file changed, 2 insertions(+), 2 deletions(-)

diff --git a/drivers/iio/temperature/mlx90635.c b/drivers/iio/temperature/mlx90635.c
index 48c760c980f3..392c144da1b5 100644
--- a/drivers/iio/temperature/mlx90635.c
+++ b/drivers/iio/temperature/mlx90635.c
@@ -765,9 +765,9 @@ static int mlx90635_write_raw(struct iio_dev *indio_dev,
 
 	switch (mask) {
 	case IIO_CHAN_INFO_CALIBEMISSIVITY:
-		/* Confirm we are within 0 and 1.0 */
+		/* Confirm we are within 0.001 and 1.0 */
 		if (val < 0 || val2 < 0 || val > 1 ||
-		    (val == 1 && val2 != 0))
+		    (val == 1 && val2 != 0) || (val == 0 && val2 < 1000))
 			return -EINVAL;
 		data->emissivity = val * 1000 + val2 / 1000;
 		return 0;

-- 
2.56.1

