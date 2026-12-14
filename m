From: Weidong Wang <weidongw@illinois.edu>
Date: Sun, 13 Dec 2026 18:20:00 -0600
Subject: [PATCH v2 1/2] iio: temperature: mlx90632: Reject zero emissivity
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-kbug-l2491-v2-1-2f19634095d2@illinois.edu>
References: <20261213-kbug-l2491-v2-0-2f19634095d2@illinois.edu>
In-Reply-To: <20261213-kbug-l2491-v2-0-2f19634095d2@illinois.edu>
To: Jonathan Cameron <jic23@kernel.org>
Cc: Crt Mori <cmo@melexis.com>, David Lechner <dlechner@baylibre.com>, 
 =?utf-8?q?Nuno_S=C3=A1?= <nuno.sa@analog.com>, 
 Andy Shevchenko <andy@kernel.org>, linux-iio@vger.kernel.org, 
 Weidong Wang <weidongw@illinois.edu>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797207599; l=1249;
 i=weidongw@illinois.edu; s=20261108; h=from:subject:message-id;
 bh=BCzG8+sCLC5mE8d3+8jdTaTg2qDNYDpYdjw4EC7eOi8=;
 b=iFxvIAKcugXJdrL7DQoPgYwSxqSMEzE4vbhW7p2DoXaBLp85xSDKnJ5GIxHzqfqMpUgmW979W
 yXJ8n72zSatD98AR62hp0SN8sF9StljS4zubH+GklW5VRX3nexBe2B6
X-Developer-Key: i=weidongw@illinois.edu; a=ed25519;
 pk=DR2S1xPEa5sELrWPfOpvUphJQ2VHC+MDc/wJavE/ifg=
X-Endpoint-Received: by B4 Relay for weidongw@illinois.edu/20261108 with auth_id=1449
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

mlx90632_write_raw() accepts emissivity values below 0.001, which are
stored as 0. The object temperature calculation then divides by a
value proportional to the emissivity, so the next object temperature
read triggers a divide by zero and an oops.

Reject emissivity values that would be stored as 0.

Found by a static analysis tool.

Fixes: c87742abfc80 ("iio: temperature: Adding support for MLX90632")
Signed-off-by: Weidong Wang <weidongw@illinois.edu>
---
 drivers/iio/temperature/mlx90632.c | 4 ++--
 1 file changed, 2 insertions(+), 2 deletions(-)

diff --git a/drivers/iio/temperature/mlx90632.c b/drivers/iio/temperature/mlx90632.c
index 74ae36f74e8b..6e7cbc11a8dc 100644
--- a/drivers/iio/temperature/mlx90632.c
+++ b/drivers/iio/temperature/mlx90632.c
@@ -1058,9 +1058,9 @@ static int mlx90632_write_raw(struct iio_dev *indio_dev,
 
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

