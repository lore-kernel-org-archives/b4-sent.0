From: Roman Vivchar <rva333@protonmail.com>
Date: Thu, 17 Dec 2026 15:31:01 +0200
Subject: [PATCH 4/4] iio: accel: kx022a: add KX120-1089 support
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261217-6768-kx022-v1-4-490d0ccd4c57@protonmail.com>
References: <20261217-6768-kx022-v1-0-490d0ccd4c57@protonmail.com>
In-Reply-To: <20261217-6768-kx022-v1-0-490d0ccd4c57@protonmail.com>
To: Jonathan Cameron <jic23@kernel.org>, 
 David Lechner <dlechner@baylibre.com>, 
 =?utf-8?q?Nuno_S=C3=A1?= <nuno.sa@analog.com>, 
 Andy Shevchenko <andy@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Matti Vaittinen <mazziesaccount@gmail.com>
Cc: linux-iio@vger.kernel.org, devicetree@vger.kernel.org, 
 Roman Vivchar <rva333@protonmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797514361; l=9649;
 i=rva333@protonmail.com; s=20260510; h=from:subject:message-id;
 bh=NrVsrhgiALvh/mLQIFx4pI639Ffz/Iob9nBRDjwx+oA=;
 b=8rNpo/axrmSpiw7J12qtioHOpTyyMCt6kye//RCNFXBYnZ/PdWyTnCzirrmJg6kXXHfVmP6wM
 DCjmi4gWMoTCmGjdP78zmLbezSkfo7ppRJeHyCgF95ZzXj4nc2zZ+jm
X-Developer-Key: i=rva333@protonmail.com; a=ed25519;
 pk=zww/nWjBGoQ4POXCG0BV6fx2iuXK6jx77rsKPA5YK5Y=
X-Endpoint-Received: by B4 Relay for rva333@protonmail.com/20260510 with auth_id=777
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The KX120-1089 is a 3-axis accelerometer found in smartphones such as
Realme C3. It has chip ID 0x49, supports +/- 2G, 4G and 8G ranges, uses
different ODR register encoding, and features a 2048 byte FIFO with an
11-bit sample level in BUF_STATUS_1/2 and 10-bit watermark split in
BUF_CNTL{1,2} registers.

Add support for this chip.

Signed-off-by: Roman Vivchar <rva333@protonmail.com>
---
 drivers/iio/accel/Kconfig             |  4 +-
 drivers/iio/accel/kionix-kx022a-i2c.c |  2 +
 drivers/iio/accel/kionix-kx022a-spi.c |  2 +
 drivers/iio/accel/kionix-kx022a.c     | 88 +++++++++++++++++++++++++++++++++++
 drivers/iio/accel/kionix-kx022a.h     |  4 ++
 5 files changed, 98 insertions(+), 2 deletions(-)

diff --git a/drivers/iio/accel/Kconfig b/drivers/iio/accel/Kconfig
index c6fce69ac470..e7c4d857ea4c 100644
--- a/drivers/iio/accel/Kconfig
+++ b/drivers/iio/accel/Kconfig
@@ -480,7 +480,7 @@ config IIO_KX022A_SPI
 	help
 	  Enable support for the Kionix digital tri-axis accelerometers
 	  connected to SPI interface. Supported devices are:
-	    KX022A, KX132-1211, KX132ACR-LBZ
+	    KX022A, KX120-1089, KX132-1211, KX132ACR-LBZ
 
 config IIO_KX022A_I2C
 	tristate "Kionix KX022A tri-axis digital accelerometer I2C interface"
@@ -490,7 +490,7 @@ config IIO_KX022A_I2C
 	help
 	  Enable support for the Kionix digital tri-axis accelerometers
 	  connected to I2C interface. Supported devices are:
-	    KX022A, KX132-1211, KX132ACR-LBZ
+	    KX022A, KX120-1089, KX132-1211, KX132ACR-LBZ
 
 config KXSD9
 	tristate "Kionix KXSD9 Accelerometer Driver"
diff --git a/drivers/iio/accel/kionix-kx022a-i2c.c b/drivers/iio/accel/kionix-kx022a-i2c.c
index 42388636ca31..62eb6b24476a 100644
--- a/drivers/iio/accel/kionix-kx022a-i2c.c
+++ b/drivers/iio/accel/kionix-kx022a-i2c.c
@@ -37,6 +37,7 @@ static int kx022a_i2c_probe(struct i2c_client *i2c)
 
 static const struct i2c_device_id kx022a_i2c_id[] = {
 	{ .name = "kx022a", .driver_data = (kernel_ulong_t)&kx022a_chip_info },
+	{ .name = "kx120-1089", .driver_data = (kernel_ulong_t)&kx120_chip_info },
 	{ .name = "kx132-1211", .driver_data = (kernel_ulong_t)&kx132_chip_info },
 	{ .name = "kx134-1211", .driver_data = (kernel_ulong_t)&kx134_chip_info },
 	{ .name = "kx132acr-lbz", .driver_data = (kernel_ulong_t)&kx132acr_chip_info },
@@ -47,6 +48,7 @@ MODULE_DEVICE_TABLE(i2c, kx022a_i2c_id);
 
 static const struct of_device_id kx022a_of_match[] = {
 	{ .compatible = "kionix,kx022a", .data = &kx022a_chip_info },
+	{ .compatible = "kionix,kx120-1089", .data = &kx120_chip_info },
 	{ .compatible = "kionix,kx132-1211", .data = &kx132_chip_info },
 	{ .compatible = "kionix,kx134-1211", .data = &kx134_chip_info },
 	{ .compatible = "rohm,kx132acr-lbz", .data = &kx132acr_chip_info },
diff --git a/drivers/iio/accel/kionix-kx022a-spi.c b/drivers/iio/accel/kionix-kx022a-spi.c
index e30d21083dc8..f8f5836e0e75 100644
--- a/drivers/iio/accel/kionix-kx022a-spi.c
+++ b/drivers/iio/accel/kionix-kx022a-spi.c
@@ -37,6 +37,7 @@ static int kx022a_spi_probe(struct spi_device *spi)
 
 static const struct spi_device_id kx022a_id[] = {
 	{ .name = "kx022a", .driver_data = (kernel_ulong_t)&kx022a_chip_info },
+	{ .name = "kx120-1089", .driver_data = (kernel_ulong_t)&kx120_chip_info },
 	{ .name = "kx132-1211", .driver_data = (kernel_ulong_t)&kx132_chip_info },
 	{ .name = "kx134-1211", .driver_data = (kernel_ulong_t)&kx134_chip_info },
 	{ .name = "kx132acr-lbz", .driver_data = (kernel_ulong_t)&kx132acr_chip_info },
@@ -47,6 +48,7 @@ MODULE_DEVICE_TABLE(spi, kx022a_id);
 
 static const struct of_device_id kx022a_of_match[] = {
 	{ .compatible = "kionix,kx022a", .data = &kx022a_chip_info },
+	{ .compatible = "kionix,kx120-1089", .data = &kx120_chip_info },
 	{ .compatible = "kionix,kx132-1211", .data = &kx132_chip_info },
 	{ .compatible = "kionix,kx134-1211", .data = &kx134_chip_info },
 	{ .compatible = "rohm,kx132acr-lbz", .data = &kx132acr_chip_info },
diff --git a/drivers/iio/accel/kionix-kx022a.c b/drivers/iio/accel/kionix-kx022a.c
index 870729cfeef0..ee772fc244dd 100644
--- a/drivers/iio/accel/kionix-kx022a.c
+++ b/drivers/iio/accel/kionix-kx022a.c
@@ -6,6 +6,7 @@
  */
 
 #include <linux/array_size.h>
+#include <linux/bitfield.h>
 #include <linux/bitmap.h>
 #include <linux/cleanup.h>
 #include <linux/delay.h>
@@ -55,6 +56,9 @@
 #define KX022A_FIFO_MAX_BYTES					\
 	(KX022A_FIFO_LENGTH * KX022A_FIFO_SAMPLES_SIZE_BYTES)
 
+/* The KX120 has FIFO which can store 340 samples of HiRes data. */
+#define KX120_FIFO_LENGTH			340
+
 enum {
 	KX022A_STATE_SAMPLE,
 	KX022A_STATE_FIFO,
@@ -162,6 +166,33 @@ static const struct regmap_config kx022a_regmap_config = {
 	.cache_type = REGCACHE_MAPLE,
 };
 
+static const struct regmap_range kx120_write_only_ranges[] = {
+	{
+		.range_min = KX022A_REG_SELF_TEST,
+		.range_max = KX022A_REG_SELF_TEST,
+	}, {
+		.range_min = KX022A_REG_BUF_CLEAR,
+		.range_max = KX022A_REG_BUF_CLEAR,
+	},
+};
+
+static const struct regmap_access_table kx120_wo_regs = {
+	.no_ranges = &kx120_write_only_ranges[0],
+	.n_no_ranges = ARRAY_SIZE(kx120_write_only_ranges),
+};
+
+static const struct regmap_config kx120_regmap_config = {
+	.reg_bits = 8,
+	.val_bits = 8,
+	.volatile_table = &kx022a_volatile_regs,
+	.rd_table = &kx120_wo_regs,
+	.wr_table = &kx022a_ro_regs,
+	.rd_noinc_table = &kx022a_nir_regs,
+	.precious_table = &kx022a_precious_regs,
+	.max_register = KX022A_MAX_REGISTER,
+	.cache_type = REGCACHE_MAPLE,
+};
+
 /* Regmap configs kx132 */
 static const struct regmap_range kx132_volatile_ranges[] = {
 	{
@@ -402,6 +433,10 @@ static const u8 kx022a_odr_regvals[] = {
 	0x0, 0x1, 0x2, 0x3, 0x4, 0x5, 0x6, 0x7, 0x8,
 };
 
+static const u8 kx120_odr_regvals[] = {
+	0x8, 0x9, 0xa, 0xb, 0x0, 0x1, 0x2, 0x3, 0x4,
+};
+
 /*
  * range is typically +-2G/4G/8G/16G, distributed over the amount of bits.
  * The scale table can be calculated using
@@ -421,6 +456,13 @@ static const int kx022a_scale_table[][2] = {
 	{ 0, 4788403 },
 };
 
+/* KX120 ranges are (+/-) 2, 4, 8 G */
+static const int kx120_scale_table[][2] = {
+	{ 0, 598550 },
+	{ 0, 1197101 },
+	{ 0, 2394202 },
+};
+
 /* KX134ACR-LBZ ranges are (+/-) 8, 16, 32, 64 G */
 static const int kx134acr_lbz_scale_table[][2] = {
 	{ 0, 2394202 },
@@ -633,6 +675,21 @@ static int kx022a_fifo_set_wmi(struct kx022a_data *data)
 				  KX022A_MASK_WM_TH, threshold);
 }
 
+static int kx120_fifo_set_wmi(struct kx022a_data *data)
+{
+	int ret;
+
+	ret = regmap_write(data->regmap, data->chip_info->buf_cntl1,
+			   data->watermark & 0xff);
+	if (ret)
+		return ret;
+
+	return regmap_update_bits(data->regmap, data->chip_info->buf_cntl2,
+				  KX120_MASK_WM_TH_HI,
+				  FIELD_PREP(KX120_MASK_WM_TH_HI,
+					     data->watermark >> 8));
+}
+
 static int kx022a_get_axis(struct kx022a_data *data,
 			   struct iio_chan_spec const *chan,
 			   int *val)
@@ -1239,6 +1296,37 @@ const struct kx022a_chip_info kx022a_chip_info = {
 };
 EXPORT_SYMBOL_NS_GPL(kx022a_chip_info, "IIO_KX022A");
 
+const struct kx022a_chip_info kx120_chip_info = {
+	.name				= "kx120-1089",
+	.regmap_config			= &kx120_regmap_config,
+	.channels			= kx022a_channels,
+	.num_channels			= ARRAY_SIZE(kx022a_channels),
+	.scale_table			= kx120_scale_table,
+	.scale_table_size		= ARRAY_SIZE(kx120_scale_table) *
+					  ARRAY_SIZE(kx120_scale_table[0]),
+	.odr_regvals			= kx120_odr_regvals,
+	.fifo_length			= KX120_FIFO_LENGTH,
+	.who				= KX022A_REG_WHO,
+	.id				= KX120_ID,
+	.cntl				= KX022A_REG_CNTL,
+	.cntl2				= KX022A_REG_CNTL2,
+	.odcntl				= KX022A_REG_ODCNTL,
+	.buf_cntl1			= KX022A_REG_BUF_CNTL1,
+	.buf_cntl2			= KX022A_REG_BUF_CNTL2,
+	.buf_clear			= KX022A_REG_BUF_CLEAR,
+	.buf_status1			= KX022A_REG_BUF_STATUS_1,
+	.buf_smp_lvl_mask		= KX120_MASK_BUF_SMP_LVL,
+	.buf_read			= KX022A_REG_BUF_READ,
+	.inc1				= KX022A_REG_INC1,
+	.inc4				= KX022A_REG_INC4,
+	.inc5				= KX022A_REG_INC5,
+	.inc6				= KX022A_REG_INC6,
+	.xout_l				= KX022A_REG_XOUT_L,
+	.get_fifo_bytes_available	= kx132_get_fifo_bytes_available,
+	.fifo_set_wmi			= kx120_fifo_set_wmi,
+};
+EXPORT_SYMBOL_NS_GPL(kx120_chip_info, "IIO_KX022A");
+
 const struct kx022a_chip_info kx132_chip_info = {
 	.name			  = "kx132-1211",
 	.regmap_config		  = &kx132_regmap_config,
diff --git a/drivers/iio/accel/kionix-kx022a.h b/drivers/iio/accel/kionix-kx022a.h
index 3d1149fcdd4c..dc11026a2fb3 100644
--- a/drivers/iio/accel/kionix-kx022a.h
+++ b/drivers/iio/accel/kionix-kx022a.h
@@ -13,6 +13,7 @@
 
 #define KX022A_REG_WHO		0x0f
 #define KX022A_ID		0xc8
+#define KX120_ID		0x49
 #define KX132ACR_LBZ_ID		0xd8
 #define KX134ACR_LBZ_ID		0xcc
 
@@ -51,8 +52,10 @@
 #define KX022A_REG_BUF_CNTL2	0x3b
 #define KX022A_MASK_BUF_EN	BIT(7)
 #define KX022A_MASK_BRES16	BIT(6)
+#define KX120_MASK_WM_TH_HI	GENMASK(3, 2)
 #define KX022A_REG_BUF_STATUS_1	0x3c
 #define KX022A_REG_BUF_STATUS_2	0x3d
+#define KX120_MASK_BUF_SMP_LVL	GENMASK(10, 0)
 #define KX022A_REG_BUF_CLEAR	0x3e
 #define KX022A_REG_BUF_READ	0x3f
 #define KX022A_MASK_ODR		GENMASK(3, 0)
@@ -204,6 +207,7 @@ struct kx022a_chip_info {
 int kx022a_probe_internal(struct device *dev, const struct kx022a_chip_info *chip_info);
 
 extern const struct kx022a_chip_info kx022a_chip_info;
+extern const struct kx022a_chip_info kx120_chip_info;
 extern const struct kx022a_chip_info kx132_chip_info;
 extern const struct kx022a_chip_info kx134_chip_info;
 extern const struct kx022a_chip_info kx132acr_chip_info;

-- 
2.56.1

