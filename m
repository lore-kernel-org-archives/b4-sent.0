From: Rodrigo Alencar <rodrigo.alencar@analog.com>
Date: Mon, 07 Dec 2026 20:07:15 -0600
Subject: [PATCH 03/11] iio: frequency: admv1355: add temperature sensor
 support
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261207-admv1355-driver-v1-3-4d025b50725c@analog.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796695686; l=7523;
 i=rodrigo.alencar@analog.com; s=default; h=from:subject:message-id;
 bh=0Ihpgobtr+tOYCPW4j0Dhn9YNC6Ye4R87uNw0+XmkVs=;
 b=7LM4TL39gu0cqdiC60XsGjVogzNI23/hhjUjhP42B6wd1+IqkbZdJOX/ACQGuS/+kOZBmuk4B
 iv/N480ZfD1DLGVLQqk+Lt1EbaS/ZGPBe3S08hBbtSXZSpnM7I5O5+j
X-Developer-Key: i=rodrigo.alencar@analog.com; a=ed25519;
 pk=ULeHbgU/OYh/PG/4anHDfLgldFItQHAhOktYRVLMFRo=
X-Endpoint-Received: by B4 Relay for rodrigo.alencar@analog.com/default with auth_id=561
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The device has an on-chip temperature sensor, measured by the internal
ADC, which is shared with the automatic LO nulling.

Add it as the in_temp0 channel, with a processed value in milli degrees
Celsius, T = 173 - 5/6 * ADC_CODE. Each read sets up the ADC for the
sensor, as described in the datasheet Rev. A, takes the conversion
result, disables the ADC, and restores the LO nulling and power-down
settings it changed, even if the conversion fails.

The sensor and the ADC reference are only needed for the conversions,
so keep them powered down otherwise.

Co-developed-by: George Mois <george.mois@analog.com>
Signed-off-by: George Mois <george.mois@analog.com>
Signed-off-by: Rodrigo Alencar <rodrigo.alencar@analog.com>
---
 drivers/iio/frequency/admv1355.c | 107 ++++++++++++++++++++++++++++++++++++++-
 1 file changed, 106 insertions(+), 1 deletion(-)

diff --git a/drivers/iio/frequency/admv1355.c b/drivers/iio/frequency/admv1355.c
index bd2f4ceeed0d..6ef86a72b427 100644
--- a/drivers/iio/frequency/admv1355.c
+++ b/drivers/iio/frequency/admv1355.c
@@ -52,7 +52,12 @@
 #define ADMV1355_REG_GAIN_READBACK	0x293
 #define ADMV1355_REG_RF_LPF_BYPASS	0x2A0
 #define ADMV1355_REG_RF_HPF_BYPASS	0x2A1
+#define ADMV1355_REG_ADC_MUX		0x2A7
+#define ADMV1355_REG_ADC_CTRL		0x300
+#define ADMV1355_REG_ADC_LON_CTRL	0x302
 #define ADMV1355_REG_LON_SELECT		0x305
+#define ADMV1355_REG_LON_TAP		0x306
+#define ADMV1355_REG_ADC_OUT		0x30D
 #define ADMV1355_REG_IF_ENABLE		0x602
 #define ADMV1355_REG_LO_X4_FILTER	0x800
 #define ADMV1355_REG_LO_X3_FILTER	0x801
@@ -76,6 +81,8 @@
 #define ADMV1355_NVM_REFRESH_STEP2	0x54
 
 /* ADMV1355_REG_POWER_DOWN */
+#define ADMV1355_TEMP_SENSOR_PD_MSK	BIT(7)
+#define ADMV1355_ADC_REF_PD_MSK		BIT(3)
 #define ADMV1355_RF_HS_PD_MSK		BIT(1)
 
 /* ADMV1355_REG_GAIN_LUT_BYPASS */
@@ -90,11 +97,25 @@
 #define ADMV1355_HPF_SELECT_MSK		BIT(7)
 #define ADMV1355_HPF_BYPASS_VALUE_MSK	GENMASK(5, 0)
 
+/* ADMV1355_REG_ADC_MUX */
+#define ADMV1355_ADC_MUX_TEMP		0x01
+
+/* ADMV1355_REG_ADC_CTRL */
+#define ADMV1355_ADC_EN_MSK		BIT(3)
+#define ADMV1355_ADC_CLK_EN_MSK		BIT(0)
+
+/* ADMV1355_REG_ADC_LON_CTRL */
+#define ADMV1355_LON_AUTO_EN_MSK	BIT(2)
+#define ADMV1355_ADC_RESET_MSK		BIT(1)
+
 /* ADMV1355_REG_LON_SELECT */
 #define ADMV1355_LON_EN_MSK		BIT(5)
 #define ADMV1355_LON_Q_SELECT_MSK	BIT(1)
 #define ADMV1355_LON_I_SELECT_MSK	BIT(0)
 
+/* ADMV1355_REG_LON_TAP */
+#define ADMV1355_LON_RESET_MSK		BIT(1)
+
 /* ADMV1355_REG_IF_ENABLE */
 #define ADMV1355_IF_HYBRID_EN_MSK	BIT(3)
 #define ADMV1355_IF_HIGH_FREQ_EN_MSK	BIT(2)
@@ -133,6 +154,11 @@
 /* IF DSAI/DSAQ: 0 dB to -1.5 dB in 0.1 dB steps */
 #define ADMV1355_IF_DSA_STEP_UDB	(MICRO / 10)
 
+/* Temperature in milli degrees Celsius: 173000 - 5000 / 6 * ADC_CODE */
+#define ADMV1355_TEMP_OFFSET_MDEG	173000
+#define ADMV1355_TEMP_SCALE_NUM		5000
+#define ADMV1355_TEMP_SCALE_DEN		6
+
 #define ADMV1355_LO_FREQ_MIN_HZ		(8850ULL * HZ_PER_MHZ)
 #define ADMV1355_LO_FREQ_MAX_HZ		(27500ULL * HZ_PER_MHZ)
 
@@ -166,6 +192,7 @@ enum admv1355_chan_idx {
 	ADMV1355_CHAN_LO,
 	ADMV1355_CHAN_LO_I,
 	ADMV1355_CHAN_LO_Q,
+	ADMV1355_CHAN_TEMP,
 	ADMV1355_CHAN_IF_COMPLEX,
 	ADMV1355_CHAN_IF_I,
 	ADMV1355_CHAN_IF_Q,
@@ -176,6 +203,7 @@ static const char * const admv1355_chan_labels[] = {
 	[ADMV1355_CHAN_LO] = "lo",
 	[ADMV1355_CHAN_LO_I] = "lo_i",
 	[ADMV1355_CHAN_LO_Q] = "lo_q",
+	[ADMV1355_CHAN_TEMP] = "temp",
 	[ADMV1355_CHAN_IF_COMPLEX] = "if_complex",
 	[ADMV1355_CHAN_IF_I] = "if_i",
 	[ADMV1355_CHAN_IF_Q] = "if_q",
@@ -640,6 +668,13 @@ static const struct iio_chan_spec admv1355_channels[] = {
 	},
 	[ADMV1355_CHAN_LO_I] = ADMV1355_LO_IQ_CHAN(ADMV1355_CHAN_LO_I, IIO_MOD_I),
 	[ADMV1355_CHAN_LO_Q] = ADMV1355_LO_IQ_CHAN(ADMV1355_CHAN_LO_Q, IIO_MOD_Q),
+	[ADMV1355_CHAN_TEMP] = {
+		.type = IIO_TEMP,
+		.indexed = 1,
+		.channel = 0,
+		.address = ADMV1355_CHAN_TEMP,
+		.info_mask_separate = BIT(IIO_CHAN_INFO_PROCESSED),
+	},
 	[ADMV1355_CHAN_IF_COMPLEX] = {
 		.type = IIO_ALTVOLTAGE,
 		.indexed = 1,
@@ -791,6 +826,71 @@ static int admv1355_read_calibbias(struct admv1355_state *st,
 	return admv1355_filter_readback(st, reg, val);
 }
 
+/* ADC configuration for the temperature sensor, see datasheet Rev. A p. 76 */
+static const struct reg_sequence admv1355_temp_start_seq[] = {
+	{ ADMV1355_REG_ADC_LON_CTRL, ADMV1355_ADC_RESET_MSK },
+	{ ADMV1355_REG_ADC_CTRL, ADMV1355_ADC_EN_MSK | ADMV1355_ADC_CLK_EN_MSK },
+	{ ADMV1355_REG_LON_TAP, ADMV1355_LON_RESET_MSK },
+	{ ADMV1355_REG_POWER_DOWN, 0x00 },
+	{ ADMV1355_REG_ADC_MUX, ADMV1355_ADC_MUX_TEMP },
+	{ ADMV1355_REG_ADC_LON_CTRL,
+	  ADMV1355_LON_AUTO_EN_MSK | ADMV1355_ADC_RESET_MSK, 1000 },
+};
+
+static const struct reg_sequence admv1355_temp_stop_seq[] = {
+	{ ADMV1355_REG_ADC_LON_CTRL, ADMV1355_ADC_RESET_MSK },
+	{ ADMV1355_REG_ADC_CTRL, 0x00 },
+};
+
+static const unsigned int admv1355_temp_saved_regs[] = {
+	ADMV1355_REG_ADC_LON_CTRL,
+	ADMV1355_REG_LON_TAP,
+	ADMV1355_REG_POWER_DOWN,
+	ADMV1355_REG_ADC_MUX,
+};
+
+static int admv1355_read_temp(struct admv1355_state *st, int *val)
+{
+	unsigned int saved[ARRAY_SIZE(admv1355_temp_saved_regs)];
+	unsigned int code, i;
+	int ret, ret2;
+
+	guard(mutex)(&st->lock);
+
+	for (i = 0; i < ARRAY_SIZE(admv1355_temp_saved_regs); i++) {
+		ret = regmap_read(st->regmap, admv1355_temp_saved_regs[i],
+				  &saved[i]);
+		if (ret)
+			return ret;
+	}
+
+	ret = regmap_multi_reg_write(st->regmap, admv1355_temp_start_seq,
+				     ARRAY_SIZE(admv1355_temp_start_seq));
+	if (!ret)
+		ret = regmap_read(st->regmap, ADMV1355_REG_ADC_OUT, &code);
+
+	/*
+	 * Disable the ADC and restore the previous state, which also powers
+	 * down the sensor and the ADC reference, even if the conversion failed.
+	 */
+	ret2 = regmap_multi_reg_write(st->regmap, admv1355_temp_stop_seq,
+				      ARRAY_SIZE(admv1355_temp_stop_seq));
+	for (i = 0; i < ARRAY_SIZE(admv1355_temp_saved_regs) && !ret2; i++)
+		ret2 = regmap_write(st->regmap, admv1355_temp_saved_regs[i],
+				    saved[i]);
+	if (ret)
+		return ret;
+	if (ret2)
+		return ret2;
+
+	/* T = 173 - 5/6 * ADC_CODE, in degrees Celsius */
+	*val = ADMV1355_TEMP_OFFSET_MDEG -
+	       (int)DIV_ROUND_CLOSEST(code * ADMV1355_TEMP_SCALE_NUM,
+				      ADMV1355_TEMP_SCALE_DEN);
+
+	return IIO_VAL_INT;
+}
+
 static int admv1355_read_raw(struct iio_dev *indio_dev,
 			     const struct iio_chan_spec *chan,
 			     int *val, int *val2, long mask)
@@ -801,6 +901,8 @@ static int admv1355_read_raw(struct iio_dev *indio_dev,
 	int ret;
 
 	switch (mask) {
+	case IIO_CHAN_INFO_PROCESSED:
+		return admv1355_read_temp(st, val);
 	case IIO_CHAN_INFO_HARDWAREGAIN:
 		if (chan->address == ADMV1355_CHAN_RF)
 			return admv1355_read_rf_gain(st, val, val2);
@@ -1089,7 +1191,10 @@ static int admv1355_nvm_init(struct admv1355_state *st)
 
 /* Minimum settings from datasheet Rev. A Tables 20 and 21 */
 static const struct reg_sequence admv1355_init_seq[] = {
-	{ ADMV1355_REG_POWER_DOWN, ADMV1355_RF_HS_PD_MSK },
+	/* The temperature sensor and the ADC are only powered for conversions */
+	{ ADMV1355_REG_POWER_DOWN, ADMV1355_TEMP_SENSOR_PD_MSK |
+				   ADMV1355_ADC_REF_PD_MSK |
+				   ADMV1355_RF_HS_PD_MSK },
 	{ ADMV1355_REG_FILTER_LUT_EN, 0x00 },
 	{ ADMV1355_REG_FILTER_LOAD_EN, 0x00 },
 	{ ADMV1355_REG_RF_LPF_BYPASS, ADMV1355_LPF_SELECT_MSK },

-- 
2.43.0

