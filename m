From: Bruce Tsao <bruce.tsao@analog.com>
Date: Sun, 20 Dec 2026 01:20:07 +0800
Subject: [PATCH v2 3/4] iio: dac: ad5758: build SPI frames in a byte buffer
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261220-ad5413-upstream-v2-3-d4ec64d1431c@analog.com>
References: <20261220-ad5413-upstream-v2-0-d4ec64d1431c@analog.com>
In-Reply-To: <20261220-ad5413-upstream-v2-0-d4ec64d1431c@analog.com>
To: Jonathan Cameron <jic23@kernel.org>, 
 Michael Hennerich <Michael.Hennerich@analog.com>, 
 Philipp Zabel <p.zabel@pengutronix.de>
Cc: linux-iio@vger.kernel.org, David Lechner <dlechner@baylibre.com>, 
 =?utf-8?q?Nuno_S=C3=A1?= <nuno.sa@analog.com>, 
 Andy Shevchenko <andy@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux@analog.com, 
 Bruce Tsao <bruce.tsao@analog.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797700872; l=3930;
 i=bruce.tsao@analog.com; s=20261017; h=from:subject:message-id;
 bh=mKSmP6mVy1pNc7PFaFkTNDSfcUk1TTO/0Fp/O+m1ItY=;
 b=m6gsf+7Ds5EfoET5HeYR5yE4oAyCQ453S0Yd4xlb/N4eYpb6nTQZTwHq5FokXNdhLaBB0gnIx
 GiJBNK87z4oCFdRlnFEec7uNarfTalME6npE06Ij5S/19Rm5cUU68he
X-Developer-Key: i=bruce.tsao@analog.com; a=ed25519;
 pk=dT7qI1i91oYvnYmY2ljmdZ0ZQoCZIzrQ8hnsyjuBedg=
X-Endpoint-Received: by B4 Relay for bruce.tsao@analog.com/20261017 with auth_id=1215
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The SPI frames are built as a native integer and converted with
cpu_to_be32() into a __be32 buffer. Build them in a u8 buffer instead:
the address byte, the 16-bit value with put_unaligned_be16() and the
last byte, which is 0 as long as the CRC is not used. Read the value
back with get_unaligned_be16().

This prepares for devices that need a CRC over the first three bytes
of each frame.

The bytes sent to the AD5758 are unchanged. The only difference is for
a register read through debugfs with an address above 0xFFFF: the
excess bits used to be ORed into the command byte and are now dropped.

Signed-off-by: Bruce Tsao <bruce.tsao@analog.com>
---
 drivers/iio/dac/ad5758.c | 41 ++++++++++++++++++++++++-----------------
 1 file changed, 24 insertions(+), 17 deletions(-)

diff --git a/drivers/iio/dac/ad5758.c b/drivers/iio/dac/ad5758.c
index 73e39e3529a3..b88e1b1e528c 100644
--- a/drivers/iio/dac/ad5758.c
+++ b/drivers/iio/dac/ad5758.c
@@ -13,6 +13,7 @@
 #include <linux/module.h>
 #include <linux/property.h>
 #include <linux/spi/spi.h>
+#include <linux/unaligned.h>
 #include <linux/gpio/consumer.h>
 
 #include <linux/iio/iio.h>
@@ -116,7 +117,7 @@ struct ad5758_range {
  * @dc_dc_ilim:	variable which stores the dc-to-dc converter current limit
  * @slew_time:	variable which stores the target slew time
  * @pwr_down:	variable which contains whether a channel is powered down or not
- * @d32:	spi transfer buffers
+ * @d8:	spi transfer buffers
  */
 struct ad5758_state {
 	struct spi_device *spi;
@@ -128,7 +129,7 @@ struct ad5758_state {
 	unsigned int dc_dc_ilim;
 	unsigned int slew_time;
 	bool pwr_down;
-	__be32 d32[3] __aligned(IIO_DMA_MINALIGN);
+	u8 d8[3][4] __aligned(IIO_DMA_MINALIGN);
 };
 
 /*
@@ -193,41 +194,47 @@ static const int ad5758_dc_dc_ilim[6] = {
 	150000, 200000, 250000, 300000, 350000, 400000
 };
 
+static void ad5758_spi_fill_frame(u8 *frame, unsigned int addr,
+				  unsigned int val)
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
+	ad5758_spi_fill_frame(st->d8[0], AD5758_TWO_STAGE_READBACK_SELECT,
+			      addr);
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
@@ -680,9 +687,9 @@ static int ad5758_crc_disable(struct ad5758_state *st)
 	unsigned int mask;
 
 	mask = (AD5758_WR_FLAG_MSK(AD5758_DIGITAL_DIAG_CONFIG) << 24) | 0x5C3A;
-	st->d32[0] = cpu_to_be32(mask);
+	put_unaligned_be32(mask, st->d8[0]);
 
-	return spi_write(st->spi, &st->d32[0], 4);
+	return spi_write(st->spi, st->d8[0], sizeof(st->d8[0]));
 }
 
 static int ad5758_find_out_range(struct ad5758_state *st,

-- 
2.53.0

