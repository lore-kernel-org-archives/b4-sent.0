From: Karp Arabachyan <karpacho8@gmail.com>
Date: Tue, 15 Dec 2026 01:50:59 +0300
Subject: [PATCH 1/2] iio: accel: st_accel: Fix register reads over SPI on
 the LIS2DS12
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261215-st-accel-lis2ds12-v1-1-103b50e633f1@gmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797288666; l=1313;
 i=karpacho8@gmail.com; s=20261214; h=from:subject:message-id;
 bh=SyHYYD7eBrNKq34eJkDh4hlIM/NmNDW3pamBeQfGUww=;
 b=+p/50RS9ckkbAIfmwi4TAavmz0Ni/SynNUUXP8gHCeTa3Lo1qa8RLIL6Zpa5cAiCiejWzx5kE
 DOO3+Q6pa3GDwuRA22avO26MuSbwzsxIJFOPnZI4dWDqG20UCIrb2OM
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
CTRL2.IF_ADD_INC, which is set at reset.

Fixes: f168a6db111b ("iio: accel: st_accel: add support for LIS2DS12")
Cc: stable@vger.kernel.org
Signed-off-by: Karp Arabachyan <karpacho8@gmail.com>
---
 drivers/iio/accel/st_accel_core.c | 3 ++-
 1 file changed, 2 insertions(+), 1 deletion(-)

diff --git a/drivers/iio/accel/st_accel_core.c b/drivers/iio/accel/st_accel_core.c
index 1a9447c81..2d9809b7c 100644
--- a/drivers/iio/accel/st_accel_core.c
+++ b/drivers/iio/accel/st_accel_core.c
@@ -1073,7 +1073,8 @@ static const struct st_sensor_settings st_accel_sensors_settings[] = {
 			.addr = 0x21,
 			.value = BIT(0),
 		},
-		.multi_read_bit = true,
+		/* Address auto-increment is CTRL2.IF_ADD_INC, set at reset */
+		.multi_read_bit = false,
 		.bootime = 2,
 	},
 	{

-- 
2.53.0

