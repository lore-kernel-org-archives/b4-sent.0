From: Rodrigo Alencar <rodrigo.alencar@analog.com>
Date: Mon, 07 Dec 2026 20:07:16 -0600
Subject: [PATCH 04/11] iio: frequency: admv1355: support low baseband
 common-mode voltages
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261207-admv1355-driver-v1-4-4d025b50725c@analog.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796695686; l=6173;
 i=rodrigo.alencar@analog.com; s=default; h=from:subject:message-id;
 bh=ANeYW7EjScBekQ63syGuP6cELwsnBVvS5SWIpFGSgYc=;
 b=5m/8045me946IfyxkaXmn6bTRQky1tFD5Pl7VN3TcVdrOIeKxiuBY4tvSNGg2KLQ+dEElKTWD
 Ih2l19mgF2ECJNC3Yhw7h66IUQVo3vJsAOc/3IHCrr6SckoVoy5+Jbi
X-Developer-Key: i=rodrigo.alencar@analog.com; a=ed25519;
 pk=ULeHbgU/OYh/PG/4anHDfLgldFItQHAhOktYRVLMFRo=
X-Endpoint-Received: by B4 Relay for rodrigo.alencar@analog.com/default with auth_id=561
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When the baseband I/Q inputs are driven with a common-mode voltage of
0.5 V or less, the mixer gate bias and the baseband switches must be
configured manually, following the datasheet Table 19. Above 0.5 V the
device adjusts the bias automatically.

Read the baseband common-mode voltage from the adi,baseband-vicm-microvolt
property and, when it is 0.5 V or less, apply the manual settings for the
nearest 50 mV step. The mixer gate bias is shared by all inputs, so the
property only applies when adi,input-mode selects the baseband input.

Signed-off-by: Rodrigo Alencar <rodrigo.alencar@analog.com>
---
 drivers/iio/frequency/admv1355.c | 103 ++++++++++++++++++++++++++++++++++++++-
 1 file changed, 101 insertions(+), 2 deletions(-)

diff --git a/drivers/iio/frequency/admv1355.c b/drivers/iio/frequency/admv1355.c
index 6ef86a72b427..4e579077a428 100644
--- a/drivers/iio/frequency/admv1355.c
+++ b/drivers/iio/frequency/admv1355.c
@@ -59,6 +59,9 @@
 #define ADMV1355_REG_LON_TAP		0x306
 #define ADMV1355_REG_ADC_OUT		0x30D
 #define ADMV1355_REG_IF_ENABLE		0x602
+#define ADMV1355_REG_MIXER_GATE		0x700
+#define ADMV1355_REG_BB_SW_NMOS		0x702
+#define ADMV1355_REG_BB_SW_PMOS		0x703
 #define ADMV1355_REG_LO_X4_FILTER	0x800
 #define ADMV1355_REG_LO_X3_FILTER	0x801
 #define ADMV1355_REG_LO_X1_FILTER	0x802
@@ -124,6 +127,14 @@
 #define ADMV1355_IF_COMPLEX_EN_MSK	(ADMV1355_IF_HIGH_FREQ_EN_MSK | \
 					 ADMV1355_IF_LOW_FREQ_EN_MSK)
 
+/* ADMV1355_REG_MIXER_GATE */
+#define ADMV1355_MIXER_GATE_SELECT_MSK	BIT(5)
+#define ADMV1355_MIXER_GATE_MSK		GENMASK(4, 0)
+
+/* ADMV1355_REG_BB_SW_NMOS / ADMV1355_REG_BB_SW_PMOS */
+#define ADMV1355_BB_SW_SELECT_MSK	BIT(5)
+#define ADMV1355_BB_SW_MSK		GENMASK(4, 0)
+
 /* ADMV1355_REG_RF_BAND_PHASE_Q */
 #define ADMV1355_RF_BAND_SELECT_MSK	BIT(7)
 #define ADMV1355_LO_PHASE_Q_MSK		GENMASK(6, 2)
@@ -159,6 +170,11 @@
 #define ADMV1355_TEMP_SCALE_NUM		5000
 #define ADMV1355_TEMP_SCALE_DEN		6
 
+/* Baseband input common-mode voltage */
+#define ADMV1355_BB_VICM_MAX_UV		1550000
+#define ADMV1355_BB_VICM_MANUAL_MAX_UV	500000
+#define ADMV1355_BB_VICM_STEP_UV	50000
+
 #define ADMV1355_LO_FREQ_MIN_HZ		(8850ULL * HZ_PER_MHZ)
 #define ADMV1355_LO_FREQ_MAX_HZ		(27500ULL * HZ_PER_MHZ)
 
@@ -254,6 +270,31 @@ static const struct admv1355_lo_filter_table admv1355_lo_filter_table_narrow = {
 	.band_high_mhz = 18000,
 };
 
+struct admv1355_mixer_gate {
+	u8 gate;
+	u8 nmos;
+	u8 pmos;
+};
+
+/*
+ * Manual mixer gate bias for the baseband input, needed for a common-mode
+ * voltage of 0.5 V or less, indexed by VICM in 50 mV steps. See datasheet
+ * Rev. A Table 19.
+ */
+static const struct admv1355_mixer_gate admv1355_bb_mixer_gates[] = {
+	{ 0x02, 0x0A, 0x00 },	/* 0 V */
+	{ 0x03, 0x0B, 0x00 },	/* 0.05 V */
+	{ 0x04, 0x0B, 0x00 },	/* 0.1 V */
+	{ 0x05, 0x0C, 0x00 },	/* 0.15 V */
+	{ 0x06, 0x0C, 0x00 },	/* 0.2 V */
+	{ 0x07, 0x0D, 0x00 },	/* 0.25 V */
+	{ 0x08, 0x0D, 0x00 },	/* 0.3 V */
+	{ 0x09, 0x0E, 0x00 },	/* 0.35 V */
+	{ 0x0A, 0x0E, 0x00 },	/* 0.4 V */
+	{ 0x0B, 0x0F, 0x00 },	/* 0.45 V */
+	{ 0x0C, 0x0F, 0x00 },	/* 0.5 V */
+};
+
 struct admv1355_state {
 	struct spi_device *spi;
 	struct regmap *regmap;
@@ -267,6 +308,8 @@ struct admv1355_state {
 	u64 lo_rate;
 	struct gpio_desc *reset_gpio;
 	struct gpio_desc *enable_gpio;
+	/* Manual mixer gate bias for the baseband input, NULL if automatic */
+	const struct admv1355_mixer_gate *bb_mixer_gate;
 	struct notifier_block nb;
 	/* Serializes multi-register sequences and read-modify-write cycles */
 	struct mutex lock;
@@ -1205,6 +1248,20 @@ static const struct reg_sequence admv1355_init_seq[] = {
 	{ ADMV1355_REG_IF_DSA, 0x00 },
 };
 
+static int admv1355_set_mixer_gate(struct admv1355_state *st,
+				   const struct admv1355_mixer_gate *mg)
+{
+	const struct reg_sequence seq[] = {
+		{ ADMV1355_REG_MIXER_GATE, ADMV1355_MIXER_GATE_SELECT_MSK |
+		  FIELD_PREP(ADMV1355_MIXER_GATE_MSK, mg->gate) },
+		{ ADMV1355_REG_BB_SW_NMOS, ADMV1355_BB_SW_SELECT_MSK |
+		  FIELD_PREP(ADMV1355_BB_SW_MSK, mg->nmos) },
+		{ ADMV1355_REG_BB_SW_PMOS, FIELD_PREP(ADMV1355_BB_SW_MSK, mg->pmos) },
+	};
+
+	return regmap_multi_reg_write(st->regmap, seq, ARRAY_SIZE(seq));
+}
+
 static int admv1355_setup(struct admv1355_state *st)
 {
 	unsigned int id_l, id_h;
@@ -1252,8 +1309,15 @@ static int admv1355_setup(struct admv1355_state *st)
 	if (ret)
 		return ret;
 
-	return regmap_write(st->regmap, ADMV1355_REG_IF_ENABLE,
-			    admv1355_input_en[st->input_mode]);
+	ret = regmap_write(st->regmap, ADMV1355_REG_IF_ENABLE,
+			   admv1355_input_en[st->input_mode]);
+	if (ret)
+		return ret;
+
+	if (!st->bb_mixer_gate)
+		return 0;
+
+	return admv1355_set_mixer_gate(st, st->bb_mixer_gate);
 }
 
 static int admv1355_get_chip_addr(struct admv1355_state *st)
@@ -1295,6 +1359,37 @@ static int admv1355_get_input_mode(struct admv1355_state *st)
 	return 0;
 }
 
+static int admv1355_get_bb_vicm(struct admv1355_state *st)
+{
+	struct device *dev = &st->spi->dev;
+	u32 vicm;
+	int ret;
+
+	if (st->input_mode != ADMV1355_INPUT_BASEBAND)
+		return 0;
+
+	ret = device_property_read_u32(dev, "adi,baseband-vicm-microvolt", &vicm);
+	if (ret == -EINVAL)
+		return 0;
+	if (ret)
+		return dev_err_probe(dev, ret,
+				     "failed to read adi,baseband-vicm-microvolt\n");
+
+	if (vicm > ADMV1355_BB_VICM_MAX_UV)
+		return dev_err_probe(dev, -EINVAL,
+				     "baseband VICM %u uV out of range\n", vicm);
+
+	/* The mixer gate bias is set automatically above 0.5 V */
+	if (vicm > ADMV1355_BB_VICM_MANUAL_MAX_UV)
+		return 0;
+
+	st->bb_mixer_gate =
+		&admv1355_bb_mixer_gates[DIV_ROUND_CLOSEST(vicm,
+							   ADMV1355_BB_VICM_STEP_UV)];
+
+	return 0;
+}
+
 static void admv1355_power_off(void *data)
 {
 	struct admv1355_state *st = data;
@@ -1331,6 +1426,10 @@ static int admv1355_probe(struct spi_device *spi)
 	if (ret)
 		return ret;
 
+	ret = admv1355_get_bb_vicm(st);
+	if (ret)
+		return ret;
+
 	ret = devm_mutex_init(dev, &st->lock);
 	if (ret)
 		return ret;

-- 
2.43.0

