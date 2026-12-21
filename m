From: Rodrigo Alencar <rodrigo.alencar@analog.com>
Date: Mon, 21 Dec 2026 10:16:02 +0000
Subject: [PATCH v2 07/11] iio: frequency: admv1355: add filter and gain LUT
 support
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261221-admv1355-driver-v2-7-c8e081967204@analog.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797848167; l=31420;
 i=rodrigo.alencar@analog.com; s=default; h=from:subject:message-id;
 bh=IIhvhjdTX8CpqrtPwr7UZIh74rShrbqwHFOsux95ip0=;
 b=mOTmoaMk2+0P+im2DKhAhHxKMGhkFludukfGHJZ5rtZ6eb5y/5VtOXp9LzkzHZYTV3Rsh0Em9
 L4c3ZcPmzrPDKr2BLseq4GUNSJ5Ub9RnUJCe74z9HIgV96vR5EM0YX7
X-Developer-Key: i=rodrigo.alencar@analog.com; a=ed25519;
 pk=ULeHbgU/OYh/PG/4anHDfLgldFItQHAhOktYRVLMFRo=
X-Endpoint-Received: by B4 Relay for rodrigo.alencar@analog.com/default with auth_id=561
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The device has two lookup tables (LUTs) for fast switching of its
settings, with the entry selected by the ADD_F/ADD_G balls, an SPI
pointer, or an internal state machine stepped by the ADD_F4/ADD_G5 balls,
and optionally applied on the LOAD pin edges:

- the filter LUT, with two pages of 32 entries, each one covering the
  LO filters, RF band, mixer band and sideband, LO phase and nulling
  offsets, IF fine-adjust attenuators, RF filters and GPO_F outputs.
- the gain LUT, with 67 entries covering the DSA1/DSA2 states and the
  GPO_G outputs.

Load the LUTs through the firmware upload interface, named
<iio device>:filter_lut and <iio device>:hardwaregain_lut. Each blob has
a header with a magic number, a CRC32 and a format version, followed by
the LUT configuration: the pointer source, the state machine parameters,
the LOAD pin usage and the GPO output enables. The header is followed by
all the LUT entries, both filter LUT pages included, so the blobs have a
fixed size.

Uploading only loads a LUT, and is rejected while the LUT is enabled.
Each LUT entry is a preset, selected and enabled through the filter_preset
device attribute, as the filter LUT controls settings of all the
channels, and the hardwaregain_preset attribute of the RF output:

- writing a preset selects the entry through the SPI pointer, and the
  filter LUT page for the filter presets 32 to 63, then enables the LUT.
  With another pointer source, the entry selected by the pointer is
  applied instead.
- writing a negative value disables the LUT.
- reading returns the entry being applied, from the LUT pointer
  readback, whatever the pointer source, or -1 while the LUT is
  disabled.

While a LUT is enabled, the channel attributes of the settings it
controls return the values applied by the LUT, read back from the
device, and writing them, or running the automatic LO nulling for the
filter LUT, returns -EBUSY. As temperature reads do not run the
automatic LO nulling again while the filter LUT is enabled, disabling
the filter LUT does, if it is in use.

Signed-off-by: Rodrigo Alencar <rodrigo.alencar@analog.com>
---
 drivers/iio/frequency/Kconfig    |   3 +
 drivers/iio/frequency/admv1355.c | 800 ++++++++++++++++++++++++++++++++++++++-
 2 files changed, 801 insertions(+), 2 deletions(-)

diff --git a/drivers/iio/frequency/Kconfig b/drivers/iio/frequency/Kconfig
index 6f9b79885827..fdbc5bc228d8 100644
--- a/drivers/iio/frequency/Kconfig
+++ b/drivers/iio/frequency/Kconfig
@@ -144,6 +144,9 @@ config ADMV1014
 config ADMV1355
 	tristate "Analog Devices ADMV1355 Microwave Upconverter"
 	depends on SPI && COMMON_CLK
+	select CRC32
+	select FW_LOADER
+	select FW_UPLOAD
 	select REGMAP
 	help
 	  Say yes here to build support for Analog Devices ADMV1355
diff --git a/drivers/iio/frequency/admv1355.c b/drivers/iio/frequency/admv1355.c
index cd707ce06b8e..dcfa547e9974 100644
--- a/drivers/iio/frequency/admv1355.c
+++ b/drivers/iio/frequency/admv1355.c
@@ -14,10 +14,12 @@
 #include <linux/cleanup.h>
 #include <linux/clk.h>
 #include <linux/container_of.h>
+#include <linux/crc32.h>
 #include <linux/delay.h>
 #include <linux/device.h>
 #include <linux/devm-helpers.h>
 #include <linux/err.h>
+#include <linux/firmware.h>
 #include <linux/gpio/consumer.h>
 #include <linux/kstrtox.h>
 #include <linux/limits.h>
@@ -30,6 +32,8 @@
 #include <linux/regmap.h>
 #include <linux/regulator/consumer.h>
 #include <linux/spi/spi.h>
+#include <linux/stddef.h>
+#include <linux/string.h>
 #include <linux/sysfs.h>
 #include <linux/types.h>
 #include <linux/unaligned.h>
@@ -64,10 +68,36 @@
 #define   ADMV1355_RF_HS_PD_MSK			BIT(1)
 #define   ADMV1355_CHIP_PD_MSK			BIT(0)
 
+#define ADMV1355_REG_FILTER_SM_STEP		0x200
 #define ADMV1355_REG_FILTER_LUT_EN		0x202
+#define ADMV1355_REG_FILTER_LUT_MODE		0x203
+#define ADMV1355_REG_FILTER_SM_RESET		0x204
+#define ADMV1355_REG_FILTER_SM_STOP		0x206
+
+#define ADMV1355_REG_FILTER_LUT_SELECT		0x207
+#define   ADMV1355_FILTER_LUT_PAGE_MSK		BIT(0)
+
 #define ADMV1355_REG_FILTER_LOAD_EN		0x208
+#define ADMV1355_REG_FILTER_SPI_POINTER		0x209
+
+#define ADMV1355_REG_FILTER_SM_START		0x20A
+#define   ADMV1355_FILTER_SM_WRAP_MSK		BIT(5)
+#define   ADMV1355_FILTER_SM_START_MSK		GENMASK(4, 0)
+
 #define ADMV1355_REG_FILTER_READBACK		0x220
 
+#define ADMV1355_REG_FILTER_LUT_POINTER		0x240
+#define   ADMV1355_FILTER_LUT_POINTER_MSK	GENMASK(4, 0)
+
+#define ADMV1355_REG_GAIN_LOAD_EN		0x281
+#define ADMV1355_REG_GAIN_SPI_POINTER		0x282
+#define ADMV1355_REG_GAIN_SM_STEP		0x283
+#define ADMV1355_REG_GAIN_SM_OFFSET		0x284
+#define ADMV1355_REG_GAIN_LUT_EN		0x285
+#define ADMV1355_REG_GAIN_LUT_MODE		0x286
+#define ADMV1355_REG_GAIN_SM_RESET		0x287
+#define ADMV1355_REG_GAIN_SM_STOP		0x289
+
 #define ADMV1355_REG_GAIN_LUT_BYPASS		0x28A
 #define   ADMV1355_GAIN_LUT_BYPASS_EN_MSK	BIT(0)
 
@@ -77,6 +107,10 @@
 
 #define ADMV1355_REG_GAIN_READBACK		0x293
 
+#define ADMV1355_REG_GAIN_LUT_POINTER		0x298
+/* Also the field of ADMV1355_REG_GAIN_SPI_POINTER */
+#define   ADMV1355_GAIN_LUT_POINTER_MSK		GENMASK(6, 0)
+
 #define ADMV1355_REG_RF_LPF_BYPASS		0x2A0
 #define   ADMV1355_LPF_SELECT_MSK		BIT(4)
 
@@ -130,6 +164,16 @@
 #define   ADMV1355_BB_SW_MSK			GENMASK(4, 0)
 
 #define ADMV1355_REG_BB_SW_PMOS			0x703
+
+#define ADMV1355_REG_GPO_OE_L			0x780
+#define   ADMV1355_GPO_G_OE_L_MSK		GENMASK(7, 6)
+#define   ADMV1355_GPO_F_OE_MSK			GENMASK(5, 0)
+
+#define ADMV1355_REG_GPO_OE_H			0x781
+#define   ADMV1355_GPO_G_OE_H_MSK		GENMASK(2, 0)
+#define   ADMV1355_GPO_G_OE_MSK			GENMASK(4, 0)
+#define   ADMV1355_GPO_G_OE_L_BITS		2
+
 #define ADMV1355_REG_LO_X4_FILTER		0x800
 #define ADMV1355_REG_LO_X3_FILTER		0x801
 #define ADMV1355_REG_LO_X1_FILTER		0x802
@@ -154,6 +198,8 @@
 #define   ADMV1355_DSAI_MSK			GENMASK(3, 0)
 
 #define ADMV1355_REG_LO_DOUBLER_BAND		0x80C
+#define ADMV1355_REG_FILTER_LUT			0x900
+#define ADMV1355_REG_GAIN_LUT			0xE00
 
 /* SPI frame header: R/W bit, broadcast bit, chip address, register address */
 #define ADMV1355_SPI_READ		BIT(15)
@@ -175,6 +221,24 @@
 #define ADMV1355_TEMP_SCALE_NUM		5000
 #define ADMV1355_TEMP_SCALE_DEN		6
 
+/* Filter LUT: two pages of 32 entries, each mirroring 0x800 to 0x80C */
+#define ADMV1355_FILTER_LUT_ENTRIES	64
+#define ADMV1355_FILTER_LUT_PAGE_SIZE	32
+#define ADMV1355_FILTER_LUT_ENTRY_SIZE	13
+#define ADMV1355_FILTER_LUT_UNUSED	7
+#define ADMV1355_FILTER_SM_MAX		31
+
+/* Gain LUT: 67 entries with the DSA states and the GPO_G outputs */
+#define ADMV1355_GAIN_LUT_ENTRIES	67
+#define ADMV1355_GAIN_LUT_ENTRY_SIZE	2
+#define ADMV1355_GAIN_SM_STOP_MAX	0x7F
+
+#define ADMV1355_LUT_MODE_MAX		2
+
+#define ADMV1355_FILTER_LUT_FW_MAGIC	0xAD1355F0
+#define ADMV1355_GAIN_LUT_FW_MAGIC	0xAD135560
+#define ADMV1355_LUT_FW_V1		0x0001
+
 /* Baseband input common-mode voltage */
 #define ADMV1355_BB_VICM_MAX_UV		1550000
 #define ADMV1355_BB_VICM_MANUAL_MAX_UV	500000
@@ -278,6 +342,84 @@ static const struct admv1355_lo_filter_table admv1355_lo_filter_table_narrow = {
 	.band_high_mhz = 18000,
 };
 
+/**
+ * struct admv1355_filter_lut_fw - Filter LUT firmware format
+ * @magic:	ADMV1355_FILTER_LUT_FW_MAGIC
+ * @crc:	CRC32 of the data following this field
+ * @version:	Firmware format version
+ * @mode:	LUT pointer source: 0 for the ADD_F balls, 1 for the SPI pointer,
+ *		2 for the filter state machine
+ * @load_en:	Apply the LUT outputs on the LOAD pin rising edges
+ * @sm_step:	State machine step, in two's complement, must not be zero
+ * @sm_start:	State machine start value, from 0 to 31
+ * @sm_stop:	State machine stop value, from 0 to 31
+ * @sm_wrap:	State machine wrap setting
+ * @gpo_oe:	Output enables of GPO_F0 to GPO_F5, bits 0 to 5
+ * @reserved:	Must be zero
+ * @entries:	LUT entries, the 32 entries of page 0 followed by the 32 entries
+ *		of page 1, each one an image of Register 0x800 to Register 0x80C,
+ *		where byte 7 is unused
+ */
+struct admv1355_filter_lut_fw {
+	__be32 magic;
+	__be32 crc;
+	__be16 version;
+	u8 mode;
+	u8 load_en;
+	u8 sm_step;
+	u8 sm_start;
+	u8 sm_stop;
+	u8 sm_wrap;
+	u8 gpo_oe;
+	u8 reserved[3];
+	u8 entries[ADMV1355_FILTER_LUT_ENTRIES][ADMV1355_FILTER_LUT_ENTRY_SIZE];
+} __packed;
+
+/**
+ * struct admv1355_gain_lut_fw - Gain LUT firmware format
+ * @magic:	ADMV1355_GAIN_LUT_FW_MAGIC
+ * @crc:	CRC32 of the data following this field
+ * @version:	Firmware format version
+ * @mode:	LUT pointer source: 0 for the ADD_G balls, 1 for the SPI pointer,
+ *		2 for the gain state machine
+ * @load_en:	Apply the LUT outputs on the LOAD pin rising edges
+ * @sm_step:	State machine step, in two's complement, must not be zero
+ * @sm_offset:	State machine offset, in two's complement
+ * @sm_stop:	State machine stop value, from 0 to 127
+ * @gpo_oe:	Output enables of GPO_G0 to GPO_G4, bits 0 to 4
+ * @reserved:	Must be zero
+ * @entries:	LUT entries: DSA2 (bits 7:4) and DSA1 (bits 3:0) states,
+ *		followed by the GPO_G0 to GPO_G4 output states
+ */
+struct admv1355_gain_lut_fw {
+	__be32 magic;
+	__be32 crc;
+	__be16 version;
+	u8 mode;
+	u8 load_en;
+	u8 sm_step;
+	u8 sm_offset;
+	u8 sm_stop;
+	u8 gpo_oe;
+	u8 reserved[4];
+	u8 entries[ADMV1355_GAIN_LUT_ENTRIES][ADMV1355_GAIN_LUT_ENTRY_SIZE];
+} __packed;
+
+/* LUT configuration, applied when the LUT gets enabled */
+struct admv1355_lut_cfg {
+	u8 mode;
+	u8 load_en;
+	u8 sm_step;
+	union {
+		/* Filter state machine start and wrap, as in Register 0x20A */
+		u8 sm_start_wrap;
+		/* Gain state machine offset */
+		u8 sm_offset;
+	};
+	u8 sm_stop;
+	u8 gpo_oe;
+};
+
 struct admv1355_mixer_gate {
 	u8 gate;
 	u8 nmos;
@@ -336,9 +478,20 @@ struct admv1355_state {
 	struct mutex lock;
 	/* Mixer input (enum admv1355_input_mode), set by the devicetree */
 	u8 input_mode;
+	/* LUT configurations, applied when the LUT gets enabled */
+	struct admv1355_lut_cfg filter_lut_cfg;
+	struct admv1355_lut_cfg gain_lut_cfg;
 	/* Chip address set by the CHIP_ADD0 and CHIP_ADD1 balls */
 	u8 chip_addr;
 	bool half_duplex;
+	/* LUT state, when enabled the LUT outputs override direct settings */
+	bool filter_lut_en;
+	bool gain_lut_en;
+	/* The LUT contents and configuration are loaded */
+	bool filter_lut_loaded;
+	bool gain_lut_loaded;
+	bool filter_fwu_cancel;
+	bool gain_fwu_cancel;
 	u8 buf[3] __aligned(IIO_DMA_MINALIGN);
 };
 
@@ -453,6 +606,92 @@ static int admv1355_set_lo_filters(struct admv1355_state *st, u64 rate)
 				  rate_mhz >= table->band_high_mhz);
 }
 
+static const struct reg_sequence admv1355_filter_lut_off_seq[] = {
+	{ ADMV1355_REG_FILTER_LUT_EN, 0x00 },
+	{ ADMV1355_REG_FILTER_LOAD_EN, 0x00 },
+};
+
+/*
+ * Take the RF LPF and HPF settings from the bypass registers (direct), or
+ * from the filter LUT, keeping the direct settings in place.
+ */
+static int admv1355_rf_filters_direct(struct admv1355_state *st, bool direct)
+{
+	int ret;
+
+	ret = regmap_assign_bits(st->regmap, ADMV1355_REG_RF_LPF_BYPASS,
+				 ADMV1355_LPF_SELECT_MSK, direct);
+	if (ret)
+		return ret;
+
+	return regmap_assign_bits(st->regmap, ADMV1355_REG_RF_HPF_BYPASS,
+				  ADMV1355_HPF_SELECT_MSK, direct);
+}
+
+static int admv1355_filter_lut_on(struct admv1355_state *st)
+{
+	const struct admv1355_lut_cfg *cfg = &st->filter_lut_cfg;
+	const struct reg_sequence seq[] = {
+		{ ADMV1355_REG_FILTER_SM_STEP, cfg->sm_step },
+		{ ADMV1355_REG_FILTER_SM_START, cfg->sm_start_wrap },
+		{ ADMV1355_REG_FILTER_SM_STOP, cfg->sm_stop },
+		{ ADMV1355_REG_FILTER_LUT_MODE, cfg->mode },
+		/* Restart the state machine from zero */
+		{ ADMV1355_REG_FILTER_SM_RESET, 0x00 },
+		{ ADMV1355_REG_FILTER_SM_RESET, 0x01 },
+		{ ADMV1355_REG_FILTER_LOAD_EN, cfg->load_en },
+		{ ADMV1355_REG_FILTER_LUT_EN, 0x01 },
+	};
+	int ret;
+
+	ret = regmap_update_bits(st->regmap, ADMV1355_REG_GPO_OE_L,
+				 ADMV1355_GPO_F_OE_MSK, cfg->gpo_oe);
+	if (ret)
+		return ret;
+
+	ret = admv1355_rf_filters_direct(st, false);
+	if (ret)
+		return ret;
+
+	ret = regmap_multi_reg_write(st->regmap, seq, ARRAY_SIZE(seq));
+	if (ret)
+		return ret;
+
+	st->filter_lut_en = true;
+
+	return 0;
+}
+
+/*
+ * Disable the filter LUT, so that the settings it controls follow their
+ * direct settings again.
+ */
+static int admv1355_filter_lut_off(struct admv1355_state *st)
+{
+	int ret;
+
+	if (!st->filter_lut_en)
+		return 0;
+
+	ret = regmap_multi_reg_write(st->regmap, admv1355_filter_lut_off_seq,
+				     ARRAY_SIZE(admv1355_filter_lut_off_seq));
+	if (ret)
+		return ret;
+
+	ret = admv1355_rf_filters_direct(st, true);
+	if (ret)
+		return ret;
+
+	ret = regmap_clear_bits(st->regmap, ADMV1355_REG_GPO_OE_L,
+				ADMV1355_GPO_F_OE_MSK);
+	if (ret)
+		return ret;
+
+	st->filter_lut_en = false;
+
+	return 0;
+}
+
 /*
  * The settings of Register 0x800 to Register 0x80C are read back from the
  * values applied by the device.
@@ -493,6 +732,9 @@ static int admv1355_set_rf_band(struct iio_dev *indio_dev,
 
 	guard(mutex)(&st->lock);
 
+	if (st->filter_lut_en)
+		return -EBUSY;
+
 	/* The mixer band must follow the selected RF signal chain */
 	ret = regmap_assign_bits(st->regmap, ADMV1355_REG_RF_BAND_PHASE_Q,
 				 ADMV1355_RF_BAND_SELECT_MSK, band);
@@ -579,6 +821,9 @@ static int admv1355_set_sideband(struct iio_dev *indio_dev,
 
 	guard(mutex)(&st->lock);
 
+	if (st->filter_lut_en)
+		return -EBUSY;
+
 	return regmap_assign_bits(st->regmap, ADMV1355_REG_LO_BAND_PHASE_I,
 				  ADMV1355_LO_SIDEBAND_MSK, sideband);
 }
@@ -649,6 +894,9 @@ static ssize_t admv1355_write_calibphase(struct iio_dev *indio_dev,
 
 	guard(mutex)(&st->lock);
 
+	if (st->filter_lut_en)
+		return -EBUSY;
+
 	ret = regmap_update_bits(st->regmap, reg, mask, field_prep(mask, val));
 	if (ret)
 		return ret;
@@ -729,6 +977,10 @@ static int admv1355_run_lo_nulling(struct admv1355_state *st)
 	if (ret)
 		return ret;
 
+	/* The filter LUT controls the RF band and the LO nulling offsets */
+	if (st->filter_lut_en)
+		return -EBUSY;
+
 	ret = regmap_read(st->regmap, ADMV1355_REG_RF_BAND_PHASE_Q, &val);
 	if (ret)
 		return ret;
@@ -779,7 +1031,8 @@ static int admv1355_lon_restore(struct admv1355_state *st)
 
 	val &= ADMV1355_LON_EN_MSK | ADMV1355_LON_Q_SELECT_MSK |
 	       ADMV1355_LON_I_SELECT_MSK;
-	if (val != ADMV1355_LON_EN_MSK)
+	/* Not in use, or the filter LUT controls the LO nulling offsets */
+	if (val != ADMV1355_LON_EN_MSK || st->filter_lut_en)
 		return 0;
 
 	if (admv1355_lon_check(st))
@@ -813,9 +1066,282 @@ static ssize_t admv1355_write_lon_calibration(struct iio_dev *indio_dev,
 	return len;
 }
 
+static const struct reg_sequence admv1355_gain_lut_off_seq[] = {
+	{ ADMV1355_REG_GAIN_LUT_BYPASS, ADMV1355_GAIN_LUT_BYPASS_EN_MSK },
+	{ ADMV1355_REG_GAIN_LUT_EN, 0x00 },
+	{ ADMV1355_REG_GAIN_LOAD_EN, 0x00 },
+};
+
+static int admv1355_gain_lut_gpo_oe(struct admv1355_state *st, u8 oe)
+{
+	int ret;
+
+	ret = regmap_update_bits(st->regmap, ADMV1355_REG_GPO_OE_L,
+				 ADMV1355_GPO_G_OE_L_MSK,
+				 FIELD_PREP(ADMV1355_GPO_G_OE_L_MSK, oe));
+	if (ret)
+		return ret;
+
+	return regmap_update_bits(st->regmap, ADMV1355_REG_GPO_OE_H,
+				  ADMV1355_GPO_G_OE_H_MSK,
+				  oe >> ADMV1355_GPO_G_OE_L_BITS);
+}
+
+static int admv1355_gain_lut_on(struct admv1355_state *st)
+{
+	const struct admv1355_lut_cfg *cfg = &st->gain_lut_cfg;
+	const struct reg_sequence seq[] = {
+		{ ADMV1355_REG_GAIN_SM_STEP, cfg->sm_step },
+		{ ADMV1355_REG_GAIN_SM_OFFSET, cfg->sm_offset },
+		{ ADMV1355_REG_GAIN_SM_STOP, cfg->sm_stop },
+		{ ADMV1355_REG_GAIN_LUT_MODE, cfg->mode },
+		/* Restart the state machine from zero */
+		{ ADMV1355_REG_GAIN_SM_RESET, 0x00 },
+		{ ADMV1355_REG_GAIN_SM_RESET, 0x01 },
+		{ ADMV1355_REG_GAIN_LOAD_EN, cfg->load_en },
+		{ ADMV1355_REG_GAIN_LUT_EN, 0x01 },
+		{ ADMV1355_REG_GAIN_LUT_BYPASS, 0x00 },
+	};
+	int ret;
+
+	ret = admv1355_gain_lut_gpo_oe(st, cfg->gpo_oe);
+	if (ret)
+		return ret;
+
+	ret = regmap_multi_reg_write(st->regmap, seq, ARRAY_SIZE(seq));
+	if (ret)
+		return ret;
+
+	st->gain_lut_en = true;
+
+	return 0;
+}
+
+/* Disable the gain LUT, so that the RF gain follows its direct setting again */
+static int admv1355_gain_lut_off(struct admv1355_state *st)
+{
+	int ret;
+
+	if (!st->gain_lut_en)
+		return 0;
+
+	ret = regmap_multi_reg_write(st->regmap, admv1355_gain_lut_off_seq,
+				     ARRAY_SIZE(admv1355_gain_lut_off_seq));
+	if (ret)
+		return ret;
+
+	ret = admv1355_gain_lut_gpo_oe(st, 0);
+	if (ret)
+		return ret;
+
+	st->gain_lut_en = false;
+
+	return 0;
+}
+
+/*
+ * The LUT presets are the LUT entries: writing a preset selects the entry
+ * through the SPI pointer and enables the LUT, writing a negative value
+ * disables it. Reading returns the entry applied, whatever the pointer source,
+ * or -1 while disabled.
+ */
+static int admv1355_parse_preset(const char *buf, int max, int *preset)
+{
+	int ret;
+
+	ret = kstrtoint(buf, 10, preset);
+	if (ret)
+		return ret;
+
+	if (*preset > max)
+		return -EINVAL;
+
+	return 0;
+}
+
+static ssize_t admv1355_read_preset_avail(struct iio_dev *indio_dev,
+					  uintptr_t private,
+					  const struct iio_chan_spec *chan, char *buf)
+{
+	return sysfs_emit(buf, "[-1 1 %lu]\n", private);
+}
+
+static ssize_t admv1355_read_filter_preset(struct iio_dev *indio_dev,
+					   uintptr_t private,
+					   const struct iio_chan_spec *chan,
+					   char *buf)
+{
+	struct admv1355_state *st = iio_priv(indio_dev);
+	unsigned int page, ptr;
+	int ret;
+
+	guard(mutex)(&st->lock);
+
+	if (!st->filter_lut_en)
+		return sysfs_emit(buf, "-1\n");
+
+	ret = regmap_read(st->regmap, ADMV1355_REG_FILTER_LUT_SELECT, &page);
+	if (ret)
+		return ret;
+
+	/* The LUT pointer only selects an entry within the page */
+	ret = regmap_read(st->regmap, ADMV1355_REG_FILTER_LUT_POINTER, &ptr);
+	if (ret)
+		return ret;
+
+	return sysfs_emit(buf, "%lu\n",
+			  FIELD_GET(ADMV1355_FILTER_LUT_PAGE_MSK, page) *
+			  ADMV1355_FILTER_LUT_PAGE_SIZE +
+			  FIELD_GET(ADMV1355_FILTER_LUT_POINTER_MSK, ptr));
+}
+
+static int admv1355_set_filter_preset(struct admv1355_state *st,
+				      unsigned int preset)
+{
+	const struct reg_sequence seq[] = {
+		{ ADMV1355_REG_FILTER_LUT_SELECT,
+		  preset / ADMV1355_FILTER_LUT_PAGE_SIZE },
+		{ ADMV1355_REG_FILTER_SPI_POINTER,
+		  preset % ADMV1355_FILTER_LUT_PAGE_SIZE },
+	};
+	int ret;
+
+	if (!st->filter_lut_loaded)
+		return -ENODATA;
+
+	/* While the LUT is enabled, the entry switch is immediate */
+	ret = regmap_multi_reg_write(st->regmap, seq, ARRAY_SIZE(seq));
+	if (ret)
+		return ret;
+
+	if (st->filter_lut_en)
+		return 0;
+
+	return admv1355_filter_lut_on(st);
+}
+
+static ssize_t admv1355_write_filter_preset(struct iio_dev *indio_dev,
+					    uintptr_t private,
+					    const struct iio_chan_spec *chan,
+					    const char *buf, size_t len)
+{
+	struct admv1355_state *st = iio_priv(indio_dev);
+	int preset, ret;
+
+	ret = admv1355_parse_preset(buf, ADMV1355_FILTER_LUT_ENTRIES - 1,
+				    &preset);
+	if (ret)
+		return ret;
+
+	guard(mutex)(&st->lock);
+
+	if (preset >= 0) {
+		ret = admv1355_set_filter_preset(st, preset);
+	} else if (st->filter_lut_en) {
+		ret = admv1355_filter_lut_off(st);
+		/* A temperature read may have skipped it while the LUT was on */
+		if (!ret)
+			ret = admv1355_lon_restore(st);
+	}
+	if (ret)
+		return ret;
+
+	return len;
+}
+
+static ssize_t admv1355_read_gain_preset(struct iio_dev *indio_dev,
+					 uintptr_t private,
+					 const struct iio_chan_spec *chan,
+					 char *buf)
+{
+	struct admv1355_state *st = iio_priv(indio_dev);
+	unsigned int ptr;
+	int ret;
+
+	guard(mutex)(&st->lock);
+
+	if (!st->gain_lut_en)
+		return sysfs_emit(buf, "-1\n");
+
+	ret = regmap_read(st->regmap, ADMV1355_REG_GAIN_LUT_POINTER, &ptr);
+	if (ret)
+		return ret;
+
+	return sysfs_emit(buf, "%lu\n",
+			  FIELD_GET(ADMV1355_GAIN_LUT_POINTER_MSK, ptr));
+}
+
+static int admv1355_set_gain_preset(struct admv1355_state *st,
+				    unsigned int preset)
+{
+	int ret;
+
+	if (!st->gain_lut_loaded)
+		return -ENODATA;
+
+	/* While the LUT is enabled, the entry switch is immediate */
+	ret = regmap_write(st->regmap, ADMV1355_REG_GAIN_SPI_POINTER, preset);
+	if (ret)
+		return ret;
+
+	if (st->gain_lut_en)
+		return 0;
+
+	return admv1355_gain_lut_on(st);
+}
+
+static ssize_t admv1355_write_gain_preset(struct iio_dev *indio_dev,
+					  uintptr_t private,
+					  const struct iio_chan_spec *chan,
+					  const char *buf, size_t len)
+{
+	struct admv1355_state *st = iio_priv(indio_dev);
+	int preset, ret;
+
+	ret = admv1355_parse_preset(buf, ADMV1355_GAIN_LUT_ENTRIES - 1, &preset);
+	if (ret)
+		return ret;
+
+	guard(mutex)(&st->lock);
+
+	if (preset < 0)
+		ret = admv1355_gain_lut_off(st);
+	else
+		ret = admv1355_set_gain_preset(st, preset);
+	if (ret)
+		return ret;
+
+	return len;
+}
+
 static const struct iio_chan_spec_ext_info admv1355_rf_ext_info[] = {
 	IIO_ENUM("band", IIO_SEPARATE, &admv1355_rf_band_enum),
 	IIO_ENUM_AVAILABLE("band", IIO_SEPARATE, &admv1355_rf_band_enum),
+	{
+		.name = "hardwaregain_preset",
+		.shared = IIO_SEPARATE,
+		.read = admv1355_read_gain_preset,
+		.write = admv1355_write_gain_preset,
+	},
+	{
+		.name = "hardwaregain_preset_available",
+		.shared = IIO_SEPARATE,
+		.read = admv1355_read_preset_avail,
+		.private = ADMV1355_GAIN_LUT_ENTRIES - 1,
+	},
+	/* The filter LUT controls settings of all the channels */
+	{
+		.name = "filter_preset",
+		.shared = IIO_SHARED_BY_ALL,
+		.read = admv1355_read_filter_preset,
+		.write = admv1355_write_filter_preset,
+	},
+	{
+		.name = "filter_preset_available",
+		.shared = IIO_SHARED_BY_ALL,
+		.read = admv1355_read_preset_avail,
+		.private = ADMV1355_FILTER_LUT_ENTRIES - 1,
+	},
 	{ }
 };
 
@@ -987,6 +1513,9 @@ static int admv1355_write_rf_gain(struct admv1355_state *st, int val,
 
 	guard(mutex)(&st->lock);
 
+	if (st->gain_lut_en)
+		return -EBUSY;
+
 	return regmap_update_bits(st->regmap, ADMV1355_REG_DSA_BYPASS,
 				  ADMV1355_DSA1_MSK | ADMV1355_DSA2_MSK,
 				  FIELD_PREP(ADMV1355_DSA1_MSK, dsa1) |
@@ -1037,6 +1566,9 @@ static int admv1355_write_if_gain(struct admv1355_state *st,
 
 	guard(mutex)(&st->lock);
 
+	if (st->filter_lut_en)
+		return -EBUSY;
+
 	return regmap_update_bits(st->regmap, reg, mask, field_prep(mask, code));
 }
 
@@ -1137,8 +1669,13 @@ static int admv1355_read_raw(struct iio_dev *indio_dev,
 
 		return admv1355_read_if_gain(st, chan, val, val2);
 	case IIO_CHAN_INFO_FREQUENCY:
-		scoped_guard(mutex, &st->lock)
+		scoped_guard(mutex, &st->lock) {
+			/* The filter LUT entries do not give the LO frequency */
+			if (st->filter_lut_en)
+				return -EBUSY;
+
 			rate = st->lo_rate;
+		}
 
 		if (!rate)
 			return -ENODATA;
@@ -1169,6 +1706,9 @@ static int admv1355_write_calibbias(struct admv1355_state *st,
 
 	guard(mutex)(&st->lock);
 
+	if (st->filter_lut_en)
+		return -EBUSY;
+
 	ret = regmap_write(st->regmap, reg, (u8)val);
 	if (ret)
 		return ret;
@@ -1199,6 +1739,9 @@ static int admv1355_write_lo_rate(struct admv1355_state *st, s64 rate)
 	if (st->lo_clk)
 		return -EBUSY;
 
+	if (st->filter_lut_en)
+		return -EBUSY;
+
 	ret = admv1355_set_lo_filters(st, rate);
 	if (ret)
 		return ret;
@@ -1348,6 +1891,255 @@ static int admv1355_lo_clk_notifier(struct notifier_block *nb,
 	}
 }
 
+/* CRC32 covers the firmware data following the crc field */
+static bool admv1355_lut_fw_crc_ok(const u8 *data, u32 size, size_t crc_end,
+				   const __be32 *crc)
+{
+	return crc32(0, data + crc_end, size - crc_end) ==
+	       get_unaligned_be32(crc);
+}
+
+static enum fw_upload_err admv1355_filter_fwu_prepare(struct fw_upload *fwl,
+						      const u8 *data, u32 size)
+{
+	const struct admv1355_filter_lut_fw *fw = (const void *)data;
+	struct admv1355_state *st = fwl->dd_handle;
+
+	scoped_guard(mutex, &st->lock) {
+		if (st->filter_lut_en)
+			return FW_UPLOAD_ERR_BUSY;
+
+		st->filter_fwu_cancel = false;
+	}
+
+	if (size != sizeof(*fw))
+		return FW_UPLOAD_ERR_INVALID_SIZE;
+
+	if (get_unaligned_be32(&fw->magic) != ADMV1355_FILTER_LUT_FW_MAGIC ||
+	    !admv1355_lut_fw_crc_ok(data, size,
+				    offsetofend(typeof(*fw), crc), &fw->crc) ||
+	    get_unaligned_be16(&fw->version) != ADMV1355_LUT_FW_V1)
+		return FW_UPLOAD_ERR_FW_INVALID;
+
+	if (fw->mode > ADMV1355_LUT_MODE_MAX || fw->load_en > 1 ||
+	    !fw->sm_step || fw->sm_start > ADMV1355_FILTER_SM_MAX ||
+	    fw->sm_stop > ADMV1355_FILTER_SM_MAX || fw->sm_wrap > 1 ||
+	    fw->gpo_oe & ~ADMV1355_GPO_F_OE_MSK ||
+	    memchr_inv(fw->reserved, 0, sizeof(fw->reserved)))
+		return FW_UPLOAD_ERR_FW_INVALID;
+
+	return FW_UPLOAD_ERR_NONE;
+}
+
+static enum fw_upload_err admv1355_filter_fwu_write(struct fw_upload *fwl,
+						    const u8 *data, u32 offset,
+						    u32 size, u32 *written)
+{
+	const struct admv1355_filter_lut_fw *fw = (const void *)data;
+	struct admv1355_state *st = fwl->dd_handle;
+	unsigned int i, j;
+	int ret;
+
+	if (offset)
+		return FW_UPLOAD_ERR_INVALID_SIZE;
+
+	guard(mutex)(&st->lock);
+
+	if (st->filter_fwu_cancel)
+		return FW_UPLOAD_ERR_CANCELED;
+
+	/* The LUT contents are only replaced while the LUT is disabled */
+	if (st->filter_lut_en)
+		return FW_UPLOAD_ERR_BUSY;
+
+	st->filter_lut_loaded = false;
+
+	for (i = 0; i < ADMV1355_FILTER_LUT_ENTRIES; i++) {
+		for (j = 0; j < ADMV1355_FILTER_LUT_ENTRY_SIZE; j++) {
+			if (j == ADMV1355_FILTER_LUT_UNUSED)
+				continue;
+
+			ret = regmap_write(st->regmap,
+					   ADMV1355_REG_FILTER_LUT +
+					   i * ADMV1355_FILTER_LUT_ENTRY_SIZE + j,
+					   fw->entries[i][j]);
+			if (ret)
+				return FW_UPLOAD_ERR_RW_ERROR;
+		}
+	}
+
+	st->filter_lut_cfg = (struct admv1355_lut_cfg) {
+		.mode = fw->mode,
+		.load_en = fw->load_en,
+		.sm_step = fw->sm_step,
+		.sm_start_wrap = FIELD_PREP(ADMV1355_FILTER_SM_WRAP_MSK, fw->sm_wrap) |
+				 FIELD_PREP(ADMV1355_FILTER_SM_START_MSK, fw->sm_start),
+		.sm_stop = fw->sm_stop,
+		.gpo_oe = fw->gpo_oe,
+	};
+
+	st->filter_lut_loaded = true;
+
+	*written = size;
+
+	return FW_UPLOAD_ERR_NONE;
+}
+
+static void admv1355_filter_fwu_cancel(struct fw_upload *fwl)
+{
+	struct admv1355_state *st = fwl->dd_handle;
+
+	guard(mutex)(&st->lock);
+	st->filter_fwu_cancel = true;
+}
+
+static enum fw_upload_err admv1355_gain_fwu_prepare(struct fw_upload *fwl,
+						    const u8 *data, u32 size)
+{
+	const struct admv1355_gain_lut_fw *fw = (const void *)data;
+	struct admv1355_state *st = fwl->dd_handle;
+
+	scoped_guard(mutex, &st->lock) {
+		if (st->gain_lut_en)
+			return FW_UPLOAD_ERR_BUSY;
+
+		st->gain_fwu_cancel = false;
+	}
+
+	if (size != sizeof(*fw))
+		return FW_UPLOAD_ERR_INVALID_SIZE;
+
+	if (get_unaligned_be32(&fw->magic) != ADMV1355_GAIN_LUT_FW_MAGIC ||
+	    !admv1355_lut_fw_crc_ok(data, size,
+				    offsetofend(typeof(*fw), crc), &fw->crc) ||
+	    get_unaligned_be16(&fw->version) != ADMV1355_LUT_FW_V1)
+		return FW_UPLOAD_ERR_FW_INVALID;
+
+	if (fw->mode > ADMV1355_LUT_MODE_MAX || fw->load_en > 1 ||
+	    !fw->sm_step || fw->sm_stop > ADMV1355_GAIN_SM_STOP_MAX ||
+	    fw->gpo_oe & ~ADMV1355_GPO_G_OE_MSK ||
+	    memchr_inv(fw->reserved, 0, sizeof(fw->reserved)))
+		return FW_UPLOAD_ERR_FW_INVALID;
+
+	return FW_UPLOAD_ERR_NONE;
+}
+
+static enum fw_upload_err admv1355_gain_fwu_write(struct fw_upload *fwl,
+						  const u8 *data, u32 offset,
+						  u32 size, u32 *written)
+{
+	const struct admv1355_gain_lut_fw *fw = (const void *)data;
+	struct admv1355_state *st = fwl->dd_handle;
+	unsigned int i, j;
+	int ret;
+
+	if (offset)
+		return FW_UPLOAD_ERR_INVALID_SIZE;
+
+	guard(mutex)(&st->lock);
+
+	if (st->gain_fwu_cancel)
+		return FW_UPLOAD_ERR_CANCELED;
+
+	/* The LUT contents are only replaced while the LUT is disabled */
+	if (st->gain_lut_en)
+		return FW_UPLOAD_ERR_BUSY;
+
+	st->gain_lut_loaded = false;
+
+	for (i = 0; i < ADMV1355_GAIN_LUT_ENTRIES; i++) {
+		for (j = 0; j < ADMV1355_GAIN_LUT_ENTRY_SIZE; j++) {
+			ret = regmap_write(st->regmap,
+					   ADMV1355_REG_GAIN_LUT +
+					   i * ADMV1355_GAIN_LUT_ENTRY_SIZE + j,
+					   fw->entries[i][j]);
+			if (ret)
+				return FW_UPLOAD_ERR_RW_ERROR;
+		}
+	}
+
+	st->gain_lut_cfg = (struct admv1355_lut_cfg) {
+		.mode = fw->mode,
+		.load_en = fw->load_en,
+		.sm_step = fw->sm_step,
+		.sm_offset = fw->sm_offset,
+		.sm_stop = fw->sm_stop,
+		.gpo_oe = fw->gpo_oe,
+	};
+
+	st->gain_lut_loaded = true;
+
+	*written = size;
+
+	return FW_UPLOAD_ERR_NONE;
+}
+
+static void admv1355_gain_fwu_cancel(struct fw_upload *fwl)
+{
+	struct admv1355_state *st = fwl->dd_handle;
+
+	guard(mutex)(&st->lock);
+	st->gain_fwu_cancel = true;
+}
+
+static enum fw_upload_err admv1355_fwu_poll_complete(struct fw_upload *fwl)
+{
+	return FW_UPLOAD_ERR_NONE;
+}
+
+static const struct fw_upload_ops admv1355_filter_fwu_ops = {
+	.prepare = admv1355_filter_fwu_prepare,
+	.write = admv1355_filter_fwu_write,
+	.poll_complete = admv1355_fwu_poll_complete,
+	.cancel = admv1355_filter_fwu_cancel,
+};
+
+static const struct fw_upload_ops admv1355_gain_fwu_ops = {
+	.prepare = admv1355_gain_fwu_prepare,
+	.write = admv1355_gain_fwu_write,
+	.poll_complete = admv1355_fwu_poll_complete,
+	.cancel = admv1355_gain_fwu_cancel,
+};
+
+static void admv1355_fwu_unregister(void *data)
+{
+	firmware_upload_unregister(data);
+}
+
+static int admv1355_fwu_add(struct admv1355_state *st, struct iio_dev *indio_dev,
+			    const char *lut, const struct fw_upload_ops *ops)
+{
+	struct device *dev = &st->spi->dev;
+	struct fw_upload *fwl;
+	const char *name;
+
+	name = devm_kasprintf(dev, GFP_KERNEL, "%s:%s",
+			      dev_name(&indio_dev->dev), lut);
+	if (!name)
+		return -ENOMEM;
+
+	fwl = firmware_upload_register(THIS_MODULE, dev, name, ops, st);
+	if (IS_ERR(fwl))
+		return dev_err_probe(dev, PTR_ERR(fwl),
+				     "failed to register %s upload\n", lut);
+
+	return devm_add_action_or_reset(dev, admv1355_fwu_unregister, fwl);
+}
+
+static int admv1355_fwu_register(struct admv1355_state *st,
+				 struct iio_dev *indio_dev)
+{
+	int ret;
+
+	ret = admv1355_fwu_add(st, indio_dev, "filter_lut",
+			       &admv1355_filter_fwu_ops);
+	if (ret)
+		return ret;
+
+	return admv1355_fwu_add(st, indio_dev, "hardwaregain_lut",
+				&admv1355_gain_fwu_ops);
+}
+
 static int admv1355_check_spi(struct admv1355_state *st)
 {
 	struct device *dev = &st->spi->dev;
@@ -1720,6 +2512,10 @@ static int admv1355_probe(struct spi_device *spi)
 		admv1355_lo_clk_work(&st->lo_clk->work);
 	}
 
+	ret = admv1355_fwu_register(st, indio_dev);
+	if (ret)
+		return ret;
+
 	indio_dev->name = "admv1355";
 	indio_dev->info = &admv1355_info;
 	indio_dev->channels = admv1355_channels;

-- 
2.43.0

