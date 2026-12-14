From: Karp Arabachyan <karpacho8@gmail.com>
Date: Tue, 15 Dec 2026 01:51:00 +0300
Subject: [PATCH 2/2] iio: accel: st_accel: Don't write axis enable bits on
 the LIS2DS12
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261215-st-accel-lis2ds12-v1-2-103b50e633f1@gmail.com>
References: <20261215-st-accel-lis2ds12-v1-0-103b50e633f1@gmail.com>
In-Reply-To: <20261215-st-accel-lis2ds12-v1-0-103b50e633f1@gmail.com>
To: Jonathan Cameron <jic23@kernel.org>, 
 David Lechner <dlechner@baylibre.com>, 
 =?utf-8?q?Nuno_S=C3=A1?= <nuno.sa@analog.com>, 
 Andy Shevchenko <andy@kernel.org>
Cc: Kaustabh Chakraborty <kauschluss@disroot.org>, 
 linux-iio@vger.kernel.org, stable@vger.kernel.org, 
 Karp Arabachyan <karpacho8@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797288666; l=1518;
 i=karpacho8@gmail.com; s=20261214; h=from:subject:message-id;
 bh=bEdslgDLj1skINgzj4Ut6uS6vaZhBv34CiV9WE5YkFw=;
 b=xME86YVcUOecb4WBEpNcvQz//Dl29BDGfRd9ULQUG2N6et3S2PRJ6OBdIXp/C806S3yHPu9au
 6r0NlEkU0xjB+T3HJHtYDl2PWUjy6YIMhiWdY02qasNaRvTcn8QX4M6
X-Developer-Key: i=karpacho8@gmail.com; a=ed25519;
 pk=isAeDsLzAggQuxLMx36bYb1MGG32Hqe0nigmU/noZRY=
X-Endpoint-Received: by B4 Relay for karpacho8@gmail.com/20261214 with auth_id=1881
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The LIS2DS12 entry uses the default axis enable field, bits 2:0 of
register 0x20. Older ST accelerometers have their X, Y and Z enable
bits there, but on the LIS2DS12 these bits of CTRL1 are FS0, HF_ODR
and BDU. st_sensors_init_sensor() sets all three after it has set the
full scale, which turns the +-2 g range into +-16 g while the driver
keeps reporting the +-2 g scale: readings are eight times too small,
1 g reads about 1.2 m/s^2. Buffer enable and disable write the scan
mask and the full mask there again.

The LIS2DS12 has no axis enable bits. Leave enable_axis unset, so
st_sensors_set_axis_enable() skips the write.

Fixes: f168a6db111b ("iio: accel: st_accel: add support for LIS2DS12")
Cc: stable@vger.kernel.org
Signed-off-by: Karp Arabachyan <karpacho8@gmail.com>
---
 drivers/iio/accel/st_accel_core.c | 5 +----
 1 file changed, 1 insertion(+), 4 deletions(-)

diff --git a/drivers/iio/accel/st_accel_core.c b/drivers/iio/accel/st_accel_core.c
index 2d9809b7c..2b5adcd15 100644
--- a/drivers/iio/accel/st_accel_core.c
+++ b/drivers/iio/accel/st_accel_core.c
@@ -1019,10 +1019,7 @@ static const struct st_sensor_settings st_accel_sensors_settings[] = {
 			.mask = 0xf0,
 			.value_off = ST_SENSORS_DEFAULT_POWER_OFF_VALUE,
 		},
-		.enable_axis = {
-			.addr = ST_SENSORS_DEFAULT_AXIS_ADDR,
-			.mask = ST_SENSORS_DEFAULT_AXIS_MASK,
-		},
+		/* No axis enable bits: CTRL1[2:0] are FS0, HF_ODR and BDU */
 		.fs = {
 			.addr = 0x20,
 			.mask = 0x0c,

-- 
2.53.0

