From: Bruce Tsao <bruce.tsao@analog.com>
Date: Thu, 31 Dec 2026 22:45:40 +0800
Subject: [PATCH v3 4/9] iio: dac: ad5758: build SPI frames in a byte buffer
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261231-ad5413-upstream-v3-4-cdb880ce3280@analog.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798728353; l=4335;
 i=bruce.tsao@analog.com; s=20261017; h=from:subject:message-id;
 bh=3Qt4w9yfr3mX4eGBoSWIwdgQrZO9FPGT+Tv3OEw+nQc=;
 b=dBbuaxVDHMLb4B3S+FLXQGd2m/s8E0A66FYDRy1EijooPBvy8OyFItMCDL1j7T2hmmHOJFq1f
 v4giY4urbXuBWcFV2MocZ8Kx05TAJHovssxGPRIwg7G5LQU2Ot3AHkS
X-Developer-Key: i=bruce.tsao@analog.com; a=ed25519;
 pk=dT7qI1i91oYvnYmY2ljmdZ0ZQoCZIzrQ8hnsyjuBedg=
X-Endpoint-Received: by B4 Relay for bruce.tsao@analog.com/20261017 with auth_id=1215
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The SPI frames are built as a native integer and converted with
cpu_to_be32() into a __be32 buffer. Build them in a u8 buffer instead:
the address byte, the 16-bit value with put_unaligned_be16() and the
last byte, which is 0 as long as the CRC is not used. Read the value
back with get_unaligned_be16().

The frame that disables the CRC carries a CRC byte of its own, as the
CRC is still enabled when it is sent: 0x3A is the CRC-8 of the three
bytes before it. Give it as a separate byte instead of as part of a
32-bit constant.

This prepares for devices that need a CRC over the first three bytes
of each frame.

The bytes sent to the AD5758 are unchanged. The only difference is for
a register read through debugfs with an address above 0xFFFF: the
excess bits used to be ORed into the command byte and are now dropped.

Signed-off-by: Bruce Tsao <bruce.tsao@analog.com>
---
 drivers/iio/dac/ad5758.c | 44 ++++++++++++++++++++++++--------------------
 1 file changed, 24 insertions(+), 20 deletions(-)

diff --git a/drivers/iio/dac/ad5758.c b/drivers/iio/dac/ad5758.c
index 614f421bdb03..f75cd1f06752 100644
--- a/drivers/iio/dac/ad5758.c
+++ b/drivers/iio/dac/ad5758.c
@@ -13,6 +13,7 @@
 #include <linux/module.h>
 #include <linux/property.h>
 #include <linux/spi/spi.h>
+#include <linux/unaligned.h>
 #include <linux/gpio/consumer.h>
 
 #include <linux/iio/iio.h>
@@ -118,7 +119,7 @@ struct ad5758_range {
  * @dc_dc_ilim:	variable which stores the dc-to-dc converter current limit
  * @slew_time:	variable which stores the target slew time
  * @pwr_down:	variable which contains whether a channel is powered down or not
- * @d32:	spi transfer buffers
+ * @d8:	spi transfer buffers
  */
 struct ad5758_state {
 	struct spi_device *spi;
@@ -130,7 +131,7 @@ struct ad5758_state {
 	unsigned int dc_dc_ilim;
 	unsigned int slew_time;
 	bool pwr_down;
-	__be32 d32[3] __aligned(IIO_DMA_MINALIGN);
+	u8 d8[3][4] __aligned(IIO_DMA_MINALIGN);
 };
 
 /*
@@ -195,41 +196,45 @@ static const int ad5758_dc_dc_ilim[6] = {
 	150000, 200000, 250000, 300000, 350000, 400000
 };
 
+static void ad5758_spi_fill_frame(u8 *frame, unsigned int addr, u16 val)
+{
+	frame[0] = AD5758_WR_FLAG_MSK(addr);
+	put_unaligned_be16(val, &frame[1]);
+	frame[3] = 0;
+}
+
 static int ad5758_spi_reg_read(struct ad5758_state *st, unsigned int addr)
 {
 	struct spi_transfer t[] = {
 		{
-			.tx_buf = &st->d32[0],
-			.len = 4,
+			.tx_buf = st->d8[0],
+			.len = sizeof(st->d8[0]),
 			.cs_change = 1,
 		}, {
-			.tx_buf = &st->d32[1],
-			.rx_buf = &st->d32[2],
-			.len = 4,
+			.tx_buf = st->d8[1],
+			.rx_buf = st->d8[2],
+			.len = sizeof(st->d8[1]),
 		},
 	};
 	int ret;
 
-	st->d32[0] = cpu_to_be32(
-		(AD5758_WR_FLAG_MSK(AD5758_TWO_STAGE_READBACK_SELECT) << 24) |
-		(addr << 8));
-	st->d32[1] = cpu_to_be32(AD5758_WR_FLAG_MSK(AD5758_NOP) << 24);
+	ad5758_spi_fill_frame(st->d8[0], AD5758_TWO_STAGE_READBACK_SELECT, addr);
+	ad5758_spi_fill_frame(st->d8[1], AD5758_NOP, 0);
 
 	ret = spi_sync_transfer(st->spi, t, ARRAY_SIZE(t));
 	if (ret < 0)
 		return ret;
 
-	return (be32_to_cpu(st->d32[2]) >> 8) & 0xFFFF;
+	return get_unaligned_be16(&st->d8[2][1]);
 }
 
 static int ad5758_spi_reg_write(struct ad5758_state *st,
 				unsigned int addr,
 				unsigned int val)
 {
-	st->d32[0] = cpu_to_be32((AD5758_WR_FLAG_MSK(addr) << 24) |
-				 ((val & 0xFFFF) << 8));
+	ad5758_spi_fill_frame(st->d8[0], addr, val);
 
-	return spi_write(st->spi, &st->d32[0], sizeof(st->d32[0]));
+	return spi_write(st->spi, st->d8[0], sizeof(st->d8[0]));
 }
 
 static int ad5758_spi_write_mask(struct ad5758_state *st,
@@ -679,12 +684,11 @@ static bool ad5758_is_valid_mode(enum ad5758_dc_dc_mode mode)
 
 static int ad5758_crc_disable(struct ad5758_state *st)
 {
-	unsigned int mask;
-
-	mask = (AD5758_WR_FLAG_MSK(AD5758_DIGITAL_DIAG_CONFIG) << 24) | 0x5C3A;
-	st->d32[0] = cpu_to_be32(mask);
+	/* Clear SPI_CRC_EN; 0x3A is the CRC-8 of the first three bytes */
+	ad5758_spi_fill_frame(st->d8[0], AD5758_DIGITAL_DIAG_CONFIG, 0x005C);
+	st->d8[0][3] = 0x3A;
 
-	return spi_write(st->spi, &st->d32[0], 4);
+	return spi_write(st->spi, st->d8[0], sizeof(st->d8[0]));
 }
 
 static int ad5758_find_out_range(struct ad5758_state *st,

-- 
2.53.0

