From: Rodrigo Alencar <rodrigo.alencar@analog.com>
Date: Mon, 21 Dec 2026 10:16:04 +0000
Subject: [PATCH v2 09/11] iio: frequency: admv1355: add RF filter control
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261221-admv1355-driver-v2-9-c8e081967204@analog.com>
References: <20261221-admv1355-driver-v2-0-c8e081967204@analog.com>
In-Reply-To: <20261221-admv1355-driver-v2-0-c8e081967204@analog.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797848167; l=8040;
 i=rodrigo.alencar@analog.com; s=default; h=from:subject:message-id;
 bh=Jckugg11N5tgNwB8CAyo2CwBCbrefeUCNQkIYOG2C0I=;
 b=TKQkV9cYaQ6mAKmiL8LwpOesbgmoqAwfuAzvcjCfZgH6YFkrHL/+PStpF1fUDE5GGW2QWUUkU
 Gp6RaXealeYDHwxz+uHCS7SgI8MY4hPX3ORqucaW9M6BQmG2tLxOUu2
X-Developer-Key: i=rodrigo.alencar@analog.com; a=ed25519;
 pk=ULeHbgU/OYh/PG/4anHDfLgldFItQHAhOktYRVLMFRo=
X-Endpoint-Received: by B4 Relay for rodrigo.alencar@analog.com/default with auth_id=561
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The RF signal chains have tunable filters to help with sideband
rejection: a low-pass filter in both bands, with 16 settings, and a
high-pass filter in the high band, with 64 settings. The datasheet only
specifies that the cutoff frequency is inversely proportional to the
setting, with no characterization of the cutoff for each setting. The
driver kept them at the widest setting, unless set by the filter LUT.

Add the filter_low_pass_raw and filter_high_pass_raw attributes to the
RF output channel, with their available ranges, to set the filters
through the bypass registers, which have the full resolution. As the
cutoff frequencies are not known, the standard 3dB frequency attributes
cannot be used, so add unscaled variants.

Unlike the other settings controlled by the filter LUT, the RF filters
keep their bypass while the LUT is enabled: writing a filter setting
then overrides the LUT entry for that filter, until a filter preset is
written again, which takes the filters back to the LUT. Otherwise,
reading a filter setting while the LUT is enabled returns the setting
applied by the LUT, which the LUT entries hold with a lower resolution,
scaled back to the bypass register range.

Signed-off-by: Rodrigo Alencar <rodrigo.alencar@analog.com>
---
 drivers/iio/frequency/admv1355.c | 191 ++++++++++++++++++++++++++++++++++++++-
 1 file changed, 190 insertions(+), 1 deletion(-)

diff --git a/drivers/iio/frequency/admv1355.c b/drivers/iio/frequency/admv1355.c
index e7d5d9fe385d..1f1137f9c3a1 100644
--- a/drivers/iio/frequency/admv1355.c
+++ b/drivers/iio/frequency/admv1355.c
@@ -113,6 +113,7 @@
 
 #define ADMV1355_REG_RF_LPF_BYPASS		0x2A0
 #define   ADMV1355_LPF_SELECT_MSK		BIT(4)
+#define   ADMV1355_LPF_BYPASS_VALUE_MSK		GENMASK(3, 0)
 
 #define ADMV1355_REG_RF_HPF_BYPASS		0x2A1
 #define   ADMV1355_HPF_SELECT_MSK		BIT(7)
@@ -197,6 +198,17 @@
 #define   ADMV1355_DSAQ_MSK			GENMASK(7, 4)
 #define   ADMV1355_DSAI_MSK			GENMASK(3, 0)
 
+#define ADMV1355_REG_RF_FILTER			0x80B
+/*
+ * Only used through the filter LUT: the HPF value is applied multiplied by
+ * 4, and the low band LPF value, from 0 to 7, by 2.
+ */
+#define   ADMV1355_RF_HPF_MSK			GENMASK(7, 4)
+#define   ADMV1355_RF_LPF_MSK			GENMASK(3, 0)
+#define   ADMV1355_RF_LPF_LB_MSK		GENMASK(2, 0)
+#define   ADMV1355_RF_HPF_LUT_SCALE		4
+#define   ADMV1355_RF_LPF_LB_LUT_SCALE		2
+
 #define ADMV1355_REG_LO_DOUBLER_BAND		0x80C
 #define ADMV1355_REG_FILTER_LUT			0x900
 #define ADMV1355_REG_GAIN_LUT			0xE00
@@ -1084,6 +1096,156 @@ static ssize_t admv1355_write_lon_calibration(struct iio_dev *indio_dev,
 	return len;
 }
 
+enum admv1355_rf_filter {
+	ADMV1355_RF_LPF,
+	ADMV1355_RF_HPF,
+};
+
+/* Read back the RF filter setting applied by the filter LUT */
+static int admv1355_read_rf_filter_lut(struct admv1355_state *st,
+				       enum admv1355_rf_filter filter,
+				       unsigned int *val)
+{
+	unsigned int band, data;
+	int ret;
+
+	ret = admv1355_filter_readback(st, ADMV1355_REG_RF_FILTER, &data);
+	if (ret)
+		return ret;
+
+	if (filter == ADMV1355_RF_HPF) {
+		*val = FIELD_GET(ADMV1355_RF_HPF_MSK, data) *
+		       ADMV1355_RF_HPF_LUT_SCALE;
+		return 0;
+	}
+
+	ret = admv1355_filter_readback(st, ADMV1355_REG_RF_BAND_PHASE_Q, &band);
+	if (ret)
+		return ret;
+
+	if (FIELD_GET(ADMV1355_RF_BAND_SELECT_MSK, band))
+		*val = FIELD_GET(ADMV1355_RF_LPF_MSK, data);
+	else
+		*val = FIELD_GET(ADMV1355_RF_LPF_LB_MSK, data) *
+		       ADMV1355_RF_LPF_LB_LUT_SCALE;
+
+	return 0;
+}
+
+/*
+ * The RF chain filters are set by an unscaled value: the higher the value,
+ * the lower the cutoff frequency. The LPF is in both RF bands, the HPF only
+ * in the high band.
+ */
+static ssize_t admv1355_read_rf_filter(struct iio_dev *indio_dev,
+				       uintptr_t private,
+				       const struct iio_chan_spec *chan,
+				       char *buf)
+{
+	struct admv1355_state *st = iio_priv(indio_dev);
+	unsigned int val;
+	bool bypass;
+	int ret;
+
+	guard(mutex)(&st->lock);
+
+	switch (private) {
+	case ADMV1355_RF_LPF:
+		ret = regmap_read(st->regmap, ADMV1355_REG_RF_LPF_BYPASS, &val);
+		if (ret)
+			return ret;
+
+		bypass = val & ADMV1355_LPF_SELECT_MSK;
+		val = FIELD_GET(ADMV1355_LPF_BYPASS_VALUE_MSK, val);
+		break;
+	case ADMV1355_RF_HPF:
+		ret = regmap_read(st->regmap, ADMV1355_REG_RF_HPF_BYPASS, &val);
+		if (ret)
+			return ret;
+
+		bypass = val & ADMV1355_HPF_SELECT_MSK;
+		val = FIELD_GET(ADMV1355_HPF_BYPASS_VALUE_MSK, val);
+		break;
+	default:
+		return -EINVAL;
+	}
+
+	/* Without the bypass, the setting comes from the filter LUT */
+	if (!bypass) {
+		ret = admv1355_read_rf_filter_lut(st, private, &val);
+		if (ret)
+			return ret;
+	}
+
+	return sysfs_emit(buf, "%u\n", val);
+}
+
+/*
+ * Set the bypass, which overrides the filter LUT setting until a filter preset
+ * gets written again.
+ */
+static ssize_t admv1355_write_rf_filter(struct iio_dev *indio_dev,
+					uintptr_t private,
+					const struct iio_chan_spec *chan,
+					const char *buf, size_t len)
+{
+	struct admv1355_state *st = iio_priv(indio_dev);
+	unsigned int val, data;
+	int ret;
+
+	ret = kstrtouint(buf, 10, &val);
+	if (ret)
+		return ret;
+
+	guard(mutex)(&st->lock);
+
+	switch (private) {
+	case ADMV1355_RF_LPF:
+		if (val > FIELD_MAX(ADMV1355_LPF_BYPASS_VALUE_MSK))
+			return -EINVAL;
+
+		data = FIELD_PREP(ADMV1355_LPF_BYPASS_VALUE_MSK, val) |
+		       ADMV1355_LPF_SELECT_MSK;
+		ret = regmap_update_bits(st->regmap, ADMV1355_REG_RF_LPF_BYPASS,
+					 ADMV1355_LPF_BYPASS_VALUE_MSK |
+					 ADMV1355_LPF_SELECT_MSK, data);
+		break;
+	case ADMV1355_RF_HPF:
+		if (val > FIELD_MAX(ADMV1355_HPF_BYPASS_VALUE_MSK))
+			return -EINVAL;
+
+		data = FIELD_PREP(ADMV1355_HPF_BYPASS_VALUE_MSK, val) |
+		       ADMV1355_HPF_SELECT_MSK;
+		ret = regmap_update_bits(st->regmap, ADMV1355_REG_RF_HPF_BYPASS,
+					 ADMV1355_HPF_BYPASS_VALUE_MSK |
+					 ADMV1355_HPF_SELECT_MSK, data);
+		break;
+	default:
+		return -EINVAL;
+	}
+	if (ret)
+		return ret;
+
+	return len;
+}
+
+static ssize_t admv1355_read_rf_filter_avail(struct iio_dev *indio_dev,
+					     uintptr_t private,
+					     const struct iio_chan_spec *chan,
+					     char *buf)
+{
+	switch (private) {
+	case ADMV1355_RF_LPF:
+		return sysfs_emit(buf, "[0 1 %lu]\n",
+				  FIELD_MAX(ADMV1355_LPF_BYPASS_VALUE_MSK));
+	case ADMV1355_RF_HPF:
+		return sysfs_emit(buf, "[0 1 %lu]\n",
+				  FIELD_MAX(ADMV1355_HPF_BYPASS_VALUE_MSK));
+	default:
+		return -EINVAL;
+	}
+}
+
 static const struct reg_sequence admv1355_gain_lut_off_seq[] = {
 	{ ADMV1355_REG_GAIN_LUT_BYPASS, ADMV1355_GAIN_LUT_BYPASS_EN_MSK },
 	{ ADMV1355_REG_GAIN_LUT_EN, 0x00 },
@@ -1232,8 +1394,9 @@ static int admv1355_set_filter_preset(struct admv1355_state *st,
 	if (ret)
 		return ret;
 
+	/* Also take the RF filters back from their bypass */
 	if (st->filter_lut_en)
-		return 0;
+		return admv1355_rf_filters_direct(st, false);
 
 	return admv1355_filter_lut_on(st);
 }
@@ -1360,6 +1523,32 @@ static const struct iio_chan_spec_ext_info admv1355_rf_ext_info[] = {
 		.read = admv1355_read_preset_avail,
 		.private = ADMV1355_FILTER_LUT_ENTRIES - 1,
 	},
+	{
+		.name = "filter_low_pass_raw",
+		.shared = IIO_SEPARATE,
+		.read = admv1355_read_rf_filter,
+		.write = admv1355_write_rf_filter,
+		.private = ADMV1355_RF_LPF,
+	},
+	{
+		.name = "filter_low_pass_raw_available",
+		.shared = IIO_SEPARATE,
+		.read = admv1355_read_rf_filter_avail,
+		.private = ADMV1355_RF_LPF,
+	},
+	{
+		.name = "filter_high_pass_raw",
+		.shared = IIO_SEPARATE,
+		.read = admv1355_read_rf_filter,
+		.write = admv1355_write_rf_filter,
+		.private = ADMV1355_RF_HPF,
+	},
+	{
+		.name = "filter_high_pass_raw_available",
+		.shared = IIO_SEPARATE,
+		.read = admv1355_read_rf_filter_avail,
+		.private = ADMV1355_RF_HPF,
+	},
 	{ }
 };
 

-- 
2.43.0

