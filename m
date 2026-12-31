From: Bruce Tsao <bruce.tsao@analog.com>
Date: Thu, 31 Dec 2026 22:45:43 +0800
Subject: [PATCH v3 7/9] iio: dac: ad5758: add CRC support for the SPI
 frames
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261231-ad5413-upstream-v3-7-cdb880ce3280@analog.com>
References: <20261231-ad5413-upstream-v3-0-cdb880ce3280@analog.com>
In-Reply-To: <20261231-ad5413-upstream-v3-0-cdb880ce3280@analog.com>
To: =?utf-8?q?Nuno_S=C3=A1?= <nuno.sa@analog.com>, 
 Michael Hennerich <Michael.Hennerich@analog.com>, 
 Jonathan Cameron <jic23@kernel.org>, David Lechner <dlechner@baylibre.com>, 
 Andy Shevchenko <andy@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Philipp Zabel <p.zabel@pengutronix.de>
Cc: linux@analog.com, linux-iio@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Bruce Tsao <bruce.tsao@analog.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798728353; l=4025;
 i=bruce.tsao@analog.com; s=20261017; h=from:subject:message-id;
 bh=sUbhc7WNMnU3PC4CknaBoUVFd0NKFrE2j4Kfnqhs2gA=;
 b=mccSQFO5bcT5aVskU8xWTu/ns7pzNzqR4SxexlXve4JtMpHyiMhe/vzb3sD5rvV3OvNI3uNx6
 O1DB1u5pHqGAU08R5HXZ70qMFqAcKOBBtEqB3ZFEJ8X3ZFZn76iw1Jg
X-Developer-Key: i=bruce.tsao@analog.com; a=ed25519;
 pk=dT7qI1i91oYvnYmY2ljmdZ0ZQoCZIzrQ8hnsyjuBedg=
X-Endpoint-Received: by B4 Relay for bruce.tsao@analog.com/20261017 with auth_id=1215
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A device that keeps the SPI CRC enabled needs a CRC-8 over the first
three bytes of each frame, in the last byte. Compute it in
ad5758_spi_fill_frame() when the chip_info says that the device uses
the CRC. The AD5758 keeps the CRC disabled, so nothing changes for it.

The CRC of a readback frame is not checked, because it covers the live
status of the FAULT pin.

The CRC table is shared by all instances of the driver. Populate it
only once.

Signed-off-by: Bruce Tsao <bruce.tsao@analog.com>
---
 drivers/iio/dac/Kconfig  |  1 +
 drivers/iio/dac/ad5758.c | 24 +++++++++++++++++-------
 2 files changed, 18 insertions(+), 7 deletions(-)

diff --git a/drivers/iio/dac/Kconfig b/drivers/iio/dac/Kconfig
index e373885e7c7a..6352300db71f 100644
--- a/drivers/iio/dac/Kconfig
+++ b/drivers/iio/dac/Kconfig
@@ -320,6 +320,7 @@ config AD5755
 config AD5758
 	tristate "Analog Devices AD5758 DAC driver"
 	depends on SPI_MASTER
+	select CRC8
 	help
 	  Say yes here to build support for Analog Devices AD5758 single channel
 	  Digital to Analog Converter.
diff --git a/drivers/iio/dac/ad5758.c b/drivers/iio/dac/ad5758.c
index 3658552ec800..de74335e6b29 100644
--- a/drivers/iio/dac/ad5758.c
+++ b/drivers/iio/dac/ad5758.c
@@ -4,13 +4,15 @@
  *
  * Copyright 2018 Analog Devices Inc.
  *
- * TODO: Currently CRC is not supported in this driver
+ * TODO: Currently CRC is not supported for the AD5758
  */
 #include <linux/bsearch.h>
+#include <linux/crc8.h>
 #include <linux/delay.h>
 #include <linux/kernel.h>
 #include <linux/math64.h>
 #include <linux/module.h>
+#include <linux/once.h>
 #include <linux/property.h>
 #include <linux/regulator/consumer.h>
 #include <linux/spi/spi.h>
@@ -201,11 +203,15 @@ static const int ad5758_dc_dc_ilim[6] = {
 	150000, 200000, 250000, 300000, 350000, 400000
 };
 
-static void ad5758_spi_fill_frame(u8 *frame, unsigned int addr, u16 val)
+DECLARE_CRC8_TABLE(ad5758_crc8_table);
+
+/* The CRC covers the first three bytes of the 32-bit frame */
+static void ad5758_spi_fill_frame(struct ad5758_state *st, u8 *frame,
+				  unsigned int addr, u16 val)
 {
 	frame[0] = AD5758_WR_FLAG_MSK(addr);
 	put_unaligned_be16(val, &frame[1]);
-	frame[3] = 0;
+	frame[3] = st->chip->has_crc ? crc8(ad5758_crc8_table, frame, 3, 0) : 0;
 }
 
 static int ad5758_spi_reg_read(struct ad5758_state *st, unsigned int addr)
@@ -223,8 +229,8 @@ static int ad5758_spi_reg_read(struct ad5758_state *st, unsigned int addr)
 	};
 	int ret;
 
-	ad5758_spi_fill_frame(st->d8[0], AD5758_TWO_STAGE_READBACK_SELECT, addr);
-	ad5758_spi_fill_frame(st->d8[1], AD5758_NOP, 0);
+	ad5758_spi_fill_frame(st, st->d8[0], AD5758_TWO_STAGE_READBACK_SELECT, addr);
+	ad5758_spi_fill_frame(st, st->d8[1], AD5758_NOP, 0);
 
 	ret = spi_sync_transfer(st->spi, t, ARRAY_SIZE(t));
 	if (ret < 0)
@@ -237,7 +243,7 @@ static int ad5758_spi_reg_write(struct ad5758_state *st,
 				unsigned int addr,
 				unsigned int val)
 {
-	ad5758_spi_fill_frame(st->d8[0], addr, val);
+	ad5758_spi_fill_frame(st, st->d8[0], addr, val);
 
 	return spi_write(st->spi, st->d8[0], sizeof(st->d8[0]));
 }
@@ -690,7 +696,7 @@ static bool ad5758_is_valid_mode(enum ad5758_dc_dc_mode mode)
 static int ad5758_crc_disable(struct ad5758_state *st)
 {
 	/* Clear SPI_CRC_EN; 0x3A is the CRC-8 of the first three bytes */
-	ad5758_spi_fill_frame(st->d8[0], AD5758_DIGITAL_DIAG_CONFIG, 0x005C);
+	ad5758_spi_fill_frame(st, st->d8[0], AD5758_DIGITAL_DIAG_CONFIG, 0x005C);
 	st->d8[0][3] = 0x3A;
 
 	return spi_write(st->spi, st->d8[0], sizeof(st->d8[0]));
@@ -922,6 +928,10 @@ static int ad5758_probe(struct spi_device *spi)
 		return dev_err_probe(&spi->dev, ret,
 				     "Failed to enable the AVSS supply\n");
 
+	/* CRC-8, polynomial x^8 + x^2 + x + 1 */
+	if (st->chip->has_crc)
+		DO_ONCE_SLEEPABLE(crc8_populate_msb, ad5758_crc8_table, 0x07);
+
 	ret = ad5758_init(st);
 	if (ret < 0) {
 		dev_err(&spi->dev, "AD5758 init failed\n");

-- 
2.53.0

