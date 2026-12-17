From: Roman Vivchar <rva333@protonmail.com>
Date: Thu, 17 Dec 2026 15:31:00 +0200
Subject: [PATCH 3/4] iio: accel: kx022a: support per-chip ODR mapping and
 watermark callbacks
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261217-6768-kx022-v1-3-490d0ccd4c57@protonmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797514361; l=8893;
 i=rva333@protonmail.com; s=20260510; h=from:subject:message-id;
 bh=AwcazT6f7OS9Di/MFOkpDZ4Xf03lgstW0XeCg6+Idg0=;
 b=5LgDvLrq6PTFZNsbdwYzg2/csxTryL1eGAoCU0Z8SmxmrEON+KnuFlPBKRG/KbqR9IrzfEgcM
 tUWEblS9dhnAuI3xZMFp/g/KjM+M9jrnxz0oURE19QKTfCattWmX4Wa
X-Developer-Key: i=rva333@protonmail.com; a=ed25519;
 pk=zww/nWjBGoQ4POXCG0BV6fx2iuXK6jx77rsKPA5YK5Y=
X-Endpoint-Received: by B4 Relay for rva333@protonmail.com/20260510 with auth_id=777
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Prepare driver for supporting other accelerometers that use different
output data rate encoding, fewer G-range entries, and a bigger FIFO
watermark.

Add per-chip ODR register value mapping, FIFO watermark configuration
callback to kx022a_chip_info struct and bump stored watermark to u16.
Also, add bounds check in the kx022a_reg2scale() function.

No functional change for existing chips.

Signed-off-by: Roman Vivchar <rva333@protonmail.com>
---
 drivers/iio/accel/kionix-kx022a.c | 65 +++++++++++++++++++++++++++++----------
 drivers/iio/accel/kionix-kx022a.h |  6 ++++
 2 files changed, 55 insertions(+), 16 deletions(-)

diff --git a/drivers/iio/accel/kionix-kx022a.c b/drivers/iio/accel/kionix-kx022a.c
index a132af87fb5e..870729cfeef0 100644
--- a/drivers/iio/accel/kionix-kx022a.c
+++ b/drivers/iio/accel/kionix-kx022a.c
@@ -296,7 +296,7 @@ struct kx022a_data {
 	 * concurrent accesses.
 	 */
 	struct mutex mutex;
-	u8 watermark;
+	u16 watermark;
 
 	__le16 *fifo_buffer;
 
@@ -398,6 +398,10 @@ static const unsigned int kx022a_odrs[] = {
 	5 * MEGA,
 };
 
+static const u8 kx022a_odr_regvals[] = {
+	0x0, 0x1, 0x2, 0x3, 0x4, 0x5, 0x6, 0x7, 0x8,
+};
+
 /*
  * range is typically +-2G/4G/8G/16G, distributed over the amount of bits.
  * The scale table can be calculated using
@@ -451,20 +455,40 @@ static int kx022a_read_avail(struct iio_dev *indio_dev,
 
 #define KX022A_DEFAULT_PERIOD_NS (20 * NSEC_PER_MSEC)
 
-static void kx022a_reg2freq(unsigned int val,  int *val1, int *val2)
+static int kx022a_reg2freq(struct kx022a_data *data, unsigned int val,
+			   int *val1, int *val2)
 {
-	*val1 = kx022a_accel_samp_freq_table[val & KX022A_MASK_ODR][0];
-	*val2 = kx022a_accel_samp_freq_table[val & KX022A_MASK_ODR][1];
+	int i;
+
+	val &= KX022A_MASK_ODR;
+
+	for (i = 0; i < ARRAY_SIZE(kx022a_accel_samp_freq_table); i++) {
+		if (data->chip_info->odr_regvals[i] == val) {
+			*val1 = kx022a_accel_samp_freq_table[i][0];
+			*val2 = kx022a_accel_samp_freq_table[i][1];
+			return 0;
+		}
+	}
+
+	dev_err(data->dev, "Invalid ODR\n");
+	return -EINVAL;
 }
 
-static void kx022a_reg2scale(struct kx022a_data *data, unsigned int val,
-			     unsigned int *val1, unsigned int *val2)
+static int kx022a_reg2scale(struct kx022a_data *data, unsigned int val,
+			    int *val1, int *val2)
 {
 	val &= KX022A_MASK_GSEL;
 	val >>= KX022A_GSEL_SHIFT;
 
+	if (val >= data->chip_info->scale_table_size / 2) {
+		dev_err(data->dev, "Invalid GSEL\n");
+		return -EINVAL;
+	}
+
 	*val1 = data->chip_info->scale_table[val][0];
 	*val2 = data->chip_info->scale_table[val][1];
+
+	return 0;
 }
 
 static int __kx022a_turn_on_off(struct kx022a_data *data, bool on)
@@ -545,7 +569,8 @@ static int __kx022a_write_raw(struct iio_dev *idev,
 
 		ret = regmap_update_bits(data->regmap,
 					 data->chip_info->odcntl,
-					 KX022A_MASK_ODR, n);
+					 KX022A_MASK_ODR,
+					 data->chip_info->odr_regvals[n]);
 		data->odr_ns = kx022a_odrs[n];
 		kx022a_turn_on_unlock(data);
 		return ret;
@@ -651,13 +676,9 @@ static int kx022a_read_raw(struct iio_dev *idev,
 		if (ret)
 			return ret;
 
-		if ((regval & KX022A_MASK_ODR) >=
-		    ARRAY_SIZE(kx022a_accel_samp_freq_table)) {
-			dev_err(data->dev, "Invalid ODR\n");
-			return -EINVAL;
-		}
-
-		kx022a_reg2freq(regval, val, val2);
+		ret = kx022a_reg2freq(data, regval, val, val2);
+		if (ret)
+			return ret;
 
 		return IIO_VAL_INT_PLUS_MICRO;
 
@@ -666,7 +687,9 @@ static int kx022a_read_raw(struct iio_dev *idev,
 		if (ret < 0)
 			return ret;
 
-		kx022a_reg2scale(data, regval, val, val2);
+		ret = kx022a_reg2scale(data, regval, val, val2);
+		if (ret)
+			return ret;
 
 		return IIO_VAL_INT_PLUS_NANO;
 	}
@@ -986,7 +1009,7 @@ static int kx022a_fifo_enable(struct kx022a_data *data)
 		goto err_free_out;
 
 	/* Update watermark to HW */
-	ret = kx022a_fifo_set_wmi(data);
+	ret = data->chip_info->fifo_set_wmi(data);
 	if (ret)
 		goto err_turn_on_out;
 
@@ -1194,6 +1217,7 @@ const struct kx022a_chip_info kx022a_chip_info = {
 	.scale_table			= kx022a_scale_table,
 	.scale_table_size		= ARRAY_SIZE(kx022a_scale_table) *
 					  ARRAY_SIZE(kx022a_scale_table[0]),
+	.odr_regvals			= kx022a_odr_regvals,
 	.fifo_length			= KX022A_FIFO_LENGTH,
 	.who				= KX022A_REG_WHO,
 	.id				= KX022A_ID,
@@ -1211,6 +1235,7 @@ const struct kx022a_chip_info kx022a_chip_info = {
 	.inc6				= KX022A_REG_INC6,
 	.xout_l				= KX022A_REG_XOUT_L,
 	.get_fifo_bytes_available	= kx022a_get_fifo_bytes_available,
+	.fifo_set_wmi			= kx022a_fifo_set_wmi,
 };
 EXPORT_SYMBOL_NS_GPL(kx022a_chip_info, "IIO_KX022A");
 
@@ -1222,6 +1247,7 @@ const struct kx022a_chip_info kx132_chip_info = {
 	.scale_table			= kx022a_scale_table,
 	.scale_table_size		= ARRAY_SIZE(kx022a_scale_table) *
 					  ARRAY_SIZE(kx022a_scale_table[0]),
+	.odr_regvals		  = kx022a_odr_regvals,
 	.fifo_length		  = KX132_FIFO_LENGTH,
 	.who			  = KX132_REG_WHO,
 	.id			  = KX132_ID,
@@ -1240,6 +1266,7 @@ const struct kx022a_chip_info kx132_chip_info = {
 	.inc6			  = KX132_REG_INC6,
 	.xout_l			  = KX132_REG_XOUT_L,
 	.get_fifo_bytes_available = kx132_get_fifo_bytes_available,
+	.fifo_set_wmi		  = kx022a_fifo_set_wmi,
 };
 EXPORT_SYMBOL_NS_GPL(kx132_chip_info, "IIO_KX022A");
 
@@ -1251,6 +1278,7 @@ const struct kx022a_chip_info kx134_chip_info = {
 	.scale_table			= kx134acr_lbz_scale_table,
 	.scale_table_size		= ARRAY_SIZE(kx134acr_lbz_scale_table) *
 					  ARRAY_SIZE(kx134acr_lbz_scale_table[0]),
+	.odr_regvals		  = kx022a_odr_regvals,
 	.fifo_length		  = KX132_FIFO_LENGTH,
 	.who			  = KX132_REG_WHO,
 	.id			  = KX134_1211_ID,
@@ -1269,6 +1297,7 @@ const struct kx022a_chip_info kx134_chip_info = {
 	.inc6			  = KX132_REG_INC6,
 	.xout_l			  = KX132_REG_XOUT_L,
 	.get_fifo_bytes_available = kx132_get_fifo_bytes_available,
+	.fifo_set_wmi		  = kx022a_fifo_set_wmi,
 };
 EXPORT_SYMBOL_NS_GPL(kx134_chip_info, "IIO_KX022A");
 
@@ -1287,6 +1316,7 @@ const struct kx022a_chip_info kx132acr_chip_info = {
 	.scale_table			= kx022a_scale_table,
 	.scale_table_size		= ARRAY_SIZE(kx022a_scale_table) *
 					  ARRAY_SIZE(kx022a_scale_table[0]),
+	.odr_regvals			= kx022a_odr_regvals,
 	.fifo_length			= KX022A_FIFO_LENGTH,
 	.who				= KX022A_REG_WHO,
 	.id				= KX132ACR_LBZ_ID,
@@ -1304,6 +1334,7 @@ const struct kx022a_chip_info kx132acr_chip_info = {
 	.inc6				= KX022A_REG_INC6,
 	.xout_l				= KX022A_REG_XOUT_L,
 	.get_fifo_bytes_available	= kx022a_get_fifo_bytes_available,
+	.fifo_set_wmi			= kx022a_fifo_set_wmi,
 };
 EXPORT_SYMBOL_NS_GPL(kx132acr_chip_info, "IIO_KX022A");
 
@@ -1315,6 +1346,7 @@ const struct kx022a_chip_info kx134acr_chip_info = {
 	.scale_table			= kx134acr_lbz_scale_table,
 	.scale_table_size		= ARRAY_SIZE(kx134acr_lbz_scale_table) *
 					  ARRAY_SIZE(kx134acr_lbz_scale_table[0]),
+	.odr_regvals			= kx022a_odr_regvals,
 	.fifo_length			= KX022A_FIFO_LENGTH,
 	.who				= KX022A_REG_WHO,
 	.id				= KX134ACR_LBZ_ID,
@@ -1332,6 +1364,7 @@ const struct kx022a_chip_info kx134acr_chip_info = {
 	.inc6				= KX022A_REG_INC6,
 	.xout_l				= KX022A_REG_XOUT_L,
 	.get_fifo_bytes_available	= kx022a_get_fifo_bytes_available,
+	.fifo_set_wmi			= kx022a_fifo_set_wmi,
 };
 EXPORT_SYMBOL_NS_GPL(kx134acr_chip_info, "IIO_KX022A");
 
diff --git a/drivers/iio/accel/kionix-kx022a.h b/drivers/iio/accel/kionix-kx022a.h
index a2d122c1e234..3d1149fcdd4c 100644
--- a/drivers/iio/accel/kionix-kx022a.h
+++ b/drivers/iio/accel/kionix-kx022a.h
@@ -145,6 +145,8 @@ struct kx022a_data;
  *				the second value is the	fractional part as
  *				parts per billion.
  * @scale_table_size:		Amount of values in tables.
+ * @odr_regvals:		register values corresponding to the supported
+ *				output data rates
  * @channels:			pointer to iio_chan_spec array
  * @num_channels:		number of iio_chan_spec channels
  * @fifo_length:		number of 16-bit samples in a full buffer
@@ -167,12 +169,15 @@ struct kx022a_data;
  * @get_fifo_bytes_available:	function pointer to get amount of acceleration
  *				data bytes currently stored in the sensor's FIFO
  *				buffer
+ * @fifo_set_wmi:		function pointer to configure the FIFO
+ *				watermark threshold
  */
 struct kx022a_chip_info {
 	const char *name;
 	const struct regmap_config *regmap_config;
 	const int (*scale_table)[2];
 	const int scale_table_size;
+	const u8 *odr_regvals;
 	const struct iio_chan_spec *channels;
 	unsigned int num_channels;
 	unsigned int fifo_length;
@@ -193,6 +198,7 @@ struct kx022a_chip_info {
 	u8 inc6;
 	u8 xout_l;
 	int (*get_fifo_bytes_available)(struct kx022a_data *);
+	int (*fifo_set_wmi)(struct kx022a_data *data);
 };
 
 int kx022a_probe_internal(struct device *dev, const struct kx022a_chip_info *chip_info);

-- 
2.56.1

