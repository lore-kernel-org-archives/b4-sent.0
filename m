From: Pablo Gonzalez <pablogs@pablogs.dev>
Date: Wed, 30 Dec 2026 19:20:41 +0100
Subject: [PATCH] iio: imu: bmi270: export SPI device ID table for module
 autoloading
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261230-bmi270-spi-modtable-v1-1-ccce15a4af91@pablogs.dev>
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/x3MWwqDMBAF0K0M99uBZJSK2Urph4mjDvgiKUUQ9
 y70LOBcKJpNCwJdyPqzYvuGQL4ipLnfJmUbEAji5OWldhxXk9ZxOYzXffj2cVFu2nr0yUmXmoi
 KcGQd7fyv7899P0T8nt1lAAAA
X-Change-ID: 20261230-bmi270-spi-modtable-473f1c029c4b
To: Alex Lanzano <lanzano.alex@gmail.com>, 
 Jonathan Cameron <jic23@kernel.org>, David Lechner <dlechner@baylibre.com>, 
 =?utf-8?q?Nuno_S=C3=A1?= <nuno.sa@analog.com>, 
 Andy Shevchenko <andy@kernel.org>
Cc: linux-iio@vger.kernel.org, Jonathan Cameron <jic23@kernel.org>, 
 stable@vger.kernel.org, Pablo Gonzalez <pablogs@pablogs.dev>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798654846; l=1902;
 i=pablogs@pablogs.dev; s=20261223; h=from:subject:message-id;
 bh=d9XtMam6sdsldKNO29sZ8WgHA77ZHmG3NVr+aUm3dS0=;
 b=fmnrLwd8RQknl10yJIEFdetQyX6xwiWNRgWsZXYqTc4sajdTit1MhgkF/9Q/DS1KdiNnVHM/9
 /ERSw3cFRIMAQQyCzm+Ewmvb3zrdyUoQxxh2S+QCQC7uNVdCyOsjqvF
X-Developer-Key: i=pablogs@pablogs.dev; a=ed25519;
 pk=o5jCUNo3TDaOu/G/S0risOpKT1Uj1yZM+Vzjj61TPVY=
X-Endpoint-Received: by B4 Relay for pablogs@pablogs.dev/20261223 with auth_id=1971
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The SPI core reports devices to user space with a "spi:" modalias, even
when they are described in devicetree: spi_uevent() emits
MODALIAS=spi:bmi270 for a "bosch,bmi270" node. The driver only exports
its OF match table, so the module has no "spi:" alias and is not loaded
automatically when the device is registered.

Export the SPI device ID table with MODULE_DEVICE_TABLE() so that the
"spi:bmi260" and "spi:bmi270" aliases are generated.

The issue was found with Claude, an AI assistant, which also helped to
draft this changelog. The code change was written by hand. The new
aliases were checked with modinfo, and modprobe -R resolves them to
bmi270_spi. Not tested on hardware.

Fixes: 92cc50a00574 ("iio: imu: bmi270: Add spi driver for bmi270 imu")
Cc: stable@vger.kernel.org
Signed-off-by: Pablo Gonzalez <pablogs@pablogs.dev>
---
Commit 87359c88846f ("iio: imu: bmi270: add missing
MODULE_DEVICE_TABLE()") exported the OF match table of this driver. That
is not enough for module autoloading, even with devicetree, because
spi_uevent() never emits an "of:" modalias.
---
 drivers/iio/imu/bmi270/bmi270_spi.c | 1 +
 1 file changed, 1 insertion(+)

diff --git a/drivers/iio/imu/bmi270/bmi270_spi.c b/drivers/iio/imu/bmi270/bmi270_spi.c
index 759b56b59e54..194c41bbbe0f 100644
--- a/drivers/iio/imu/bmi270/bmi270_spi.c
+++ b/drivers/iio/imu/bmi270/bmi270_spi.c
@@ -69,6 +69,7 @@ static const struct spi_device_id bmi270_spi_id[] = {
 	{ .name = "bmi270", .driver_data = (kernel_ulong_t)&bmi270_chip_info },
 	{ }
 };
+MODULE_DEVICE_TABLE(spi, bmi270_spi_id);
 
 static const struct of_device_id bmi270_of_match[] = {
 	{ .compatible = "bosch,bmi260", .data = &bmi260_chip_info },

---
base-commit: d0ac0ed03397698072d7b3b146b75cef734b70f9
change-id: 20261230-bmi270-spi-modtable-473f1c029c4b

Best regards,
-- 
Pablo Gonzalez <pablogs@pablogs.dev>

