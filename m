From: Rodrigo Alencar <rodrigo.alencar@analog.com>
Date: Mon, 07 Dec 2026 20:07:20 -0600
Subject: [PATCH 08/11] iio: frequency: admv1355: add wideband LO filter
 settings
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261207-admv1355-driver-v1-8-4d025b50725c@analog.com>
References: <20261207-admv1355-driver-v1-0-4d025b50725c@analog.com>
In-Reply-To: <20261207-admv1355-driver-v1-0-4d025b50725c@analog.com>
To: George Mois <george.mois@analog.com>, linux-iio@vger.kernel.org, 
 linux@analog.com, devicetree@vger.kernel.org, linux-kernel@vger.kernel.org, 
 linux-doc@vger.kernel.org
Cc: =?utf-8?q?Nuno_S=C3=A1?= <nuno.sa@analog.com>, 
 Michael Hennerich <Michael.Hennerich@analog.com>, 
 Jonathan Cameron <jic23@kernel.org>, David Lechner <dlechner@baylibre.com>, 
 Andy Shevchenko <andy@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Jonathan Corbet <corbet@lwn.net>, 
 Shuah Khan <skhan@linuxfoundation.org>, 
 Randy Dunlap <rdunlap@infradead.org>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796695686; l=4954;
 i=rodrigo.alencar@analog.com; s=default; h=from:subject:message-id;
 bh=+y59v1DiCJD1umzJLgK1Ps4fFV8S+pR1VagM0Prg3hY=;
 b=yv09tQv5zriqs/rgDLe2R+GpMiFfXsCn5rjjUADBd4OQfmqAr6MdQpAgl6+rj9mQpfZyOs11y
 s0w0N+Cv5NkBGMA+XN4OaCozrigf1rAkK9mZyyWWDsCIYmtnB7N8zf+
X-Developer-Key: i=rodrigo.alencar@analog.com; a=ed25519;
 pk=ULeHbgU/OYh/PG/4anHDfLgldFItQHAhOktYRVLMFRo=
X-Endpoint-Received: by B4 Relay for rodrigo.alencar@analog.com/default with auth_id=561
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The LO tunable filters can be set for narrow-band operation, tuned for
each LO frequency range to minimize the spurious mixer products, or for
wideband operation, which keeps a healthy LO drive while the LO
frequency changes continuously, at the expense of spurious products.
The driver only supported the narrow-band settings.

Add the wideband settings from the datasheet Rev. A Table 18, with their
own LO band threshold, selected through the filter_type attribute of the
LO channel, with the "narrowband" and "wideband" values. The narrow-band
settings remain the default.

While the filter LUT is enabled, reading or writing the filter type
returns -EBUSY, as the LUT entries hold raw LO filter settings, which
do not map back to a filter type.

Signed-off-by: Rodrigo Alencar <rodrigo.alencar@analog.com>
---
 drivers/iio/frequency/admv1355.c | 77 +++++++++++++++++++++++++++++++++++++++-
 1 file changed, 76 insertions(+), 1 deletion(-)

diff --git a/drivers/iio/frequency/admv1355.c b/drivers/iio/frequency/admv1355.c
index ff9f805a6a68..af95f8a8ed54 100644
--- a/drivers/iio/frequency/admv1355.c
+++ b/drivers/iio/frequency/admv1355.c
@@ -346,6 +346,21 @@ static const struct admv1355_lo_filter_table admv1355_lo_filter_table_narrow = {
 	.band_high_mhz = 18000,
 };
 
+/*
+ * Wideband LO tunable filter settings, for a continuously changing LO, at
+ * the expense of spurious products. See datasheet Rev. A Table 18.
+ */
+static const struct admv1355_lo_filter admv1355_lo_filters_wide[] = {
+	{ 13000, 0x318, 0x05, 0x00, 0x1F, 0x08 },
+	{ U32_MAX, 0x1A7, 0x05, 0x00, 0x1F, 0x80 },
+};
+
+static const struct admv1355_lo_filter_table admv1355_lo_filter_table_wide = {
+	.filters = admv1355_lo_filters_wide,
+	.num_filters = ARRAY_SIZE(admv1355_lo_filters_wide),
+	.band_high_mhz = 13000,
+};
+
 /**
  * struct admv1355_filter_lut_fw - Filter LUT firmware format
  * @magic:	ADMV1355_FILTER_LUT_FW_MAGIC
@@ -477,6 +492,8 @@ struct admv1355_state {
 	bool half_duplex;
 	/* The LO input frequency follows the rate of the LO input clock */
 	bool lo_clk;
+	/* LO tunable filter settings for a wideband LO */
+	bool lo_filter_wideband;
 	/* LUT state, when enabled the LUT outputs override direct settings */
 	bool filter_lut_en;
 	bool gain_lut_en;
@@ -568,7 +585,8 @@ admv1355_find_lo_filter(const struct admv1355_lo_filter_table *table,
 
 static int admv1355_set_lo_filters(struct admv1355_state *st, u64 rate)
 {
-	const struct admv1355_lo_filter_table *table = &admv1355_lo_filter_table_narrow;
+	const struct admv1355_lo_filter_table *table = st->lo_filter_wideband ?
+		&admv1355_lo_filter_table_wide : &admv1355_lo_filter_table_narrow;
 	u32 rate_mhz = div_u64(rate, HZ_PER_MHZ);
 	const struct admv1355_lo_filter *f = admv1355_find_lo_filter(table, rate_mhz);
 	const struct reg_sequence seq[] = {
@@ -1331,6 +1349,60 @@ static const struct iio_chan_spec_ext_info admv1355_if_complex_ext_info[] = {
 	{ }
 };
 
+enum admv1355_lo_filter_type {
+	ADMV1355_LO_FILTER_NARROWBAND,
+	ADMV1355_LO_FILTER_WIDEBAND,
+};
+
+static const char * const admv1355_lo_filter_types[] = {
+	[ADMV1355_LO_FILTER_NARROWBAND] = "narrowband",
+	[ADMV1355_LO_FILTER_WIDEBAND] = "wideband",
+};
+
+static int admv1355_get_lo_filter_type(struct iio_dev *indio_dev,
+				       const struct iio_chan_spec *chan)
+{
+	struct admv1355_state *st = iio_priv(indio_dev);
+
+	guard(mutex)(&st->lock);
+
+	/* The LUT entries hold raw LO filter settings, not the type */
+	if (st->filter_lut_en)
+		return -EBUSY;
+
+	return st->lo_filter_wideband;
+}
+
+static int admv1355_set_lo_filter_type(struct iio_dev *indio_dev,
+				       const struct iio_chan_spec *chan,
+				       unsigned int type)
+{
+	struct admv1355_state *st = iio_priv(indio_dev);
+	bool prev;
+	int ret;
+
+	guard(mutex)(&st->lock);
+
+	if (st->filter_lut_en)
+		return -EBUSY;
+
+	prev = st->lo_filter_wideband;
+	st->lo_filter_wideband = type == ADMV1355_LO_FILTER_WIDEBAND;
+
+	ret = admv1355_set_lo_filters(st, st->lo_rate);
+	if (ret)
+		st->lo_filter_wideband = prev;
+
+	return ret;
+}
+
+static const struct iio_enum admv1355_lo_filter_type_enum = {
+	.items = admv1355_lo_filter_types,
+	.num_items = ARRAY_SIZE(admv1355_lo_filter_types),
+	.get = admv1355_get_lo_filter_type,
+	.set = admv1355_set_lo_filter_type,
+};
+
 static const struct iio_chan_spec_ext_info admv1355_lo_ext_info[] = {
 	{
 		.name = "calibbias_calibration",
@@ -1339,6 +1411,9 @@ static const struct iio_chan_spec_ext_info admv1355_lo_ext_info[] = {
 	},
 	IIO_ENUM("sideband", IIO_SEPARATE, &admv1355_sideband_enum),
 	IIO_ENUM_AVAILABLE("sideband", IIO_SEPARATE, &admv1355_sideband_enum),
+	IIO_ENUM("filter_type", IIO_SEPARATE, &admv1355_lo_filter_type_enum),
+	IIO_ENUM_AVAILABLE("filter_type", IIO_SEPARATE,
+			   &admv1355_lo_filter_type_enum),
 	{ }
 };
 

-- 
2.43.0

