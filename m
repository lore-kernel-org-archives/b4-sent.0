From: Karp Arabachyan <karpacho8@gmail.com>
Date: Thu, 17 Dec 2026 14:53:22 +0300
Subject: [PATCH v2 1/2] iio: accel: st_accel: Fix register reads over SPI
 on the LIS2DS12
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261217-st-accel-lis2ds12-v2-1-ec9e5383b73c@gmail.com>
References: <20261217-st-accel-lis2ds12-v2-0-ec9e5383b73c@gmail.com>
In-Reply-To: <20261217-st-accel-lis2ds12-v2-0-ec9e5383b73c@gmail.com>
To: Jonathan Cameron <jic23@kernel.org>, 
 David Lechner <dlechner@baylibre.com>, 
 =?utf-8?q?Nuno_S=C3=A1?= <nuno.sa@analog.com>, 
 Andy Shevchenko <andy@kernel.org>
Cc: Kaustabh Chakraborty <kauschluss@disroot.org>, 
 Joshua Crofts <crofts@kernel.org>, linux-iio@vger.kernel.org, 
 stable@vger.kernel.org, Karp Arabachyan <karpacho8@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797508402; l=1600;
 i=karpacho8@gmail.com; s=20261214; h=from:subject:message-id;
 bh=aHDGHMTs7/GgHJn6DIoKIsgRKEqjOAs0A9JOi2l5J78=;
 b=G0HdyswLaYJMi57BxLpJyIf3BKGyGWpC+eoVEvTQRssRwvi6rjmv09touOv+rMToEybc+hy9Y
 dFJGXPLcuKHA9Mqm3hATTYjMNjaEAxGgCamqaP3+UIbi188nYE9svAf
X-Developer-Key: i=karpacho8@gmail.com; a=ed25519;
 pk=isAeDsLzAggQuxLMx36bYb1MGG32Hqe0nigmU/noZRY=
X-Endpoint-Received: by B4 Relay for karpacho8@gmail.com/20261214 with auth_id=1881
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The LIS2DS12 entry sets multi_read_bit, so st_sensors_spi sets bits 7
and 6 in every SPI read command. The LIS2DS12 command byte is the R/W
bit followed by a 7-bit register address, with no auto-increment bit,
so bit 6 selects another register: a read of WHO_AM_I (0x0f) reads
0x4f, which does not exist, the chip does not drive SDO and the driver
reads 0xff. Probe warns "WhoAmI mismatch (0xff)" and every channel
reads -1.

Clear multi_read_bit. Multi-byte reads still auto-increment, through
CTRL2.IF_ADD_INC, which is set at reset (CTRL2 reads 0x04).

In 3-wire mode, st_sensors_spi writes sim.value to CTRL2, which
replaces the whole register and so cleared IF_ADD_INC: keep it set
there too.

Fixes: f168a6db111b ("iio: accel: st_accel: add support for LIS2DS12")
Cc: stable@vger.kernel.org
Signed-off-by: Karp Arabachyan <karpacho8@gmail.com>
---
 drivers/iio/accel/st_accel_core.c | 6 ++++--
 1 file changed, 4 insertions(+), 2 deletions(-)

diff --git a/drivers/iio/accel/st_accel_core.c b/drivers/iio/accel/st_accel_core.c
index 1a9447c81..30e88db11 100644
--- a/drivers/iio/accel/st_accel_core.c
+++ b/drivers/iio/accel/st_accel_core.c
@@ -1071,9 +1071,11 @@ static const struct st_sensor_settings st_accel_sensors_settings[] = {
 		},
 		.sim = {
 			.addr = 0x21,
-			.value = BIT(0),
+			/* SIM, keeping IF_ADD_INC set: the write replaces CTRL2 */
+			.value = BIT(2) | BIT(0),
 		},
-		.multi_read_bit = true,
+		/* Address auto-increment is CTRL2.IF_ADD_INC, set at reset */
+		.multi_read_bit = false,
 		.bootime = 2,
 	},
 	{

-- 
2.53.0

