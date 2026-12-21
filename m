From: Jiang Tianyou <jiangtianyou189@gmail.com>
Date: Mon, 21 Dec 2026 13:27:28 +0000
Subject: [PATCH v4 2/2] ASoC: codecs: Add Maxim MAX98505 speaker amplifier
 support
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261221-asoc-max98505-v4-2-3acdd3927c97@gmail.com>
References: <20261221-asoc-max98505-v4-0-3acdd3927c97@gmail.com>
In-Reply-To: <20261221-asoc-max98505-v4-0-3acdd3927c97@gmail.com>
To: lgirdwood@gmail.com, krzk+dt@kernel.org, broonie@kernel.org, 
 robh@kernel.org, conor+dt@kernel.org
Cc: perex@perex.cz, tiwai@suse.com, linux-sound@vger.kernel.org, 
 linux-kernel@vger.kernel.org, devicetree@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797859646; l=24429;
 i=jiangtianyou189@gmail.com; s=default; h=from:subject:message-id;
 bh=Kr7JsLK86R68bNPVYjUg7xsjUFcQUYMpLa01YvnTKBo=;
 b=Zg+IBEIvUPhRnWhsouRVgw3vQe5fb1t5tOlbTpV/Pt/RNLaUdWw1Rli0GGUD7cSsc3hqPc6EI
 cAq5f48EaEYDQBzXkb1V7ybCA8smhSRRjdnqtwjZ8GEXTg7sCpPv4Mz
X-Developer-Key: i=jiangtianyou189@gmail.com; a=ed25519;
 pk=4uLehdKTyYvyZDq7e33C2k5cY7Jo95krjI//yU5NOKo=
X-Endpoint-Received: by B4 Relay for jiangtianyou189@gmail.com/default with auth_id=1914
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Support I2S playback with the amplifier as clock consumer. Derive the
default frame length from the physical slot width and accept an explicit
BCLK ratio for packed slots. Reject unsupported formats, rates and
reference clocks. Serialize volume changes with DAPM and attempt to shut
down the amplifier even if muting fails.

Enable the four supplies before reading the revision. Use BCLK by
default on boards without MCLK. Hold the optional external MCLK
until DAPM has muted and disabled the output.

Quiesce the amplifier before entering cache-only mode. Keep the DAPM
request and gain separate from the hardware state so a failed sync
or power-up can be retried without a new DAPM event. Force writes
when retrying a register whose cached value may already have been
updated by a failed bus transfer.

The MAX98505 shares some revision codes and clock registers with
MAX98925. Match the explicitly enumerated device and use its own
revision list, boost setup and mono speaker path. No current or voltage
feedback stream is exposed.

Signed-off-by: Jiang Tianyou <jiangtianyou189@gmail.com>
---
 sound/soc/codecs/Kconfig    |  12 +
 sound/soc/codecs/Makefile   |   2 +
 sound/soc/codecs/max98505.c | 722 ++++++++++++++++++++++++++++++++++++++++++++
 3 files changed, 736 insertions(+)

diff --git a/sound/soc/codecs/Kconfig b/sound/soc/codecs/Kconfig
index ba59dab..797dd07 100644
--- a/sound/soc/codecs/Kconfig
+++ b/sound/soc/codecs/Kconfig
@@ -149,6 +149,7 @@ config SND_SOC_ALL_CODECS
 	imply SND_SOC_MAX98357A
 	imply SND_SOC_MAX98371
 	imply SND_SOC_MAX98504
+	imply SND_SOC_MAX98505
 	imply SND_SOC_MAX98520
 	imply SND_SOC_MAX9867
 	imply SND_SOC_MAX98925
@@ -1460,6 +1461,17 @@ config SND_SOC_MAX98504
 	tristate "Maxim MAX98504 speaker amplifier"
 	depends on I2C
 
+config SND_SOC_MAX98505
+	tristate "Maxim MAX98505 speaker amplifier"
+	depends on I2C
+	select REGMAP_I2C
+	help
+	  Say Y or M here to enable support for the Maxim Integrated MAX98505
+	  Class-D mono speaker amplifier with an integrated boost converter
+	  and I2S playback. The control interface uses I2C.
+
+	  If built as a module, it will be called snd-soc-max98505.
+
 config SND_SOC_MAX9867
 	tristate "Maxim MAX9867 CODEC"
 	depends on I2C
diff --git a/sound/soc/codecs/Makefile b/sound/soc/codecs/Makefile
index 3826f9e..c4bfadb 100644
--- a/sound/soc/codecs/Makefile
+++ b/sound/soc/codecs/Makefile
@@ -437,6 +437,7 @@ snd-soc-zl38060-y := zl38060.o
 # Amp
 snd-soc-max9877-y := max9877.o
 snd-soc-max98504-y := max98504.o
+snd-soc-max98505-y := max98505.o
 snd-soc-simple-amplifier-y := simple-amplifier.o
 snd-soc-tpa6130a2-y := tpa6130a2.o
 snd-soc-tas2552-y := tas2552.o
@@ -895,6 +896,7 @@ obj-$(CONFIG_SND_SOC_ZL38060)	+= snd-soc-zl38060.o
 # Amp
 obj-$(CONFIG_SND_SOC_MAX9877)	+= snd-soc-max9877.o
 obj-$(CONFIG_SND_SOC_MAX98504)	+= snd-soc-max98504.o
+obj-$(CONFIG_SND_SOC_MAX98505)	+= snd-soc-max98505.o
 obj-$(CONFIG_SND_SOC_SIMPLE_AMPLIFIER)	+= snd-soc-simple-amplifier.o
 obj-$(CONFIG_SND_SOC_TPA6130A2)	+= snd-soc-tpa6130a2.o
 obj-$(CONFIG_SND_SOC_LPASS_MACRO_COMMON)	+= snd-soc-lpass-macro-common.o
diff --git a/sound/soc/codecs/max98505.c b/sound/soc/codecs/max98505.c
new file mode 100644
index 0000000..d1578ca
--- /dev/null
+++ b/sound/soc/codecs/max98505.c
@@ -0,0 +1,722 @@
+// SPDX-License-Identifier: GPL-2.0-only
+/*
+ * ALSA SoC driver for the Maxim MAX98505 Class-D speaker amplifier.
+ */
+
+#include <linux/bits.h>
+#include <linux/clk.h>
+#include <linux/delay.h>
+#include <linux/i2c.h>
+#include <linux/module.h>
+#include <linux/mutex.h>
+#include <linux/pm.h>
+#include <linux/regmap.h>
+#include <linux/regulator/consumer.h>
+#include <sound/pcm.h>
+#include <sound/pcm_params.h>
+#include <sound/soc.h>
+#include <sound/tlv.h>
+
+#define MAX98505_R000_VBAT_DATA			0x00
+#define MAX98505_R00A_FLAG2			0x0a
+#define MAX98505_R00E_IRQ_CLEAR0		0x0e
+#define MAX98505_R00F_IRQ_CLEAR1		0x0f
+#define MAX98505_R010_IRQ_CLEAR2		0x10
+#define MAX98505_R01A_DAI_CLK_MODE1		0x1a
+#define MAX98505_R01B_DAI_CLK_MODE2		0x1b
+#define MAX98505_R01C_DAI_CLK_DIV_M_MSBS	0x1c
+#define MAX98505_R01D_DAI_CLK_DIV_M_LSBS	0x1d
+#define MAX98505_R01E_DAI_CLK_DIV_N_MSBS	0x1e
+#define MAX98505_R01F_DAI_CLK_DIV_N_LSBS	0x1f
+#define MAX98505_R020_FORMAT			0x20
+#define MAX98505_R021_TDM_SLOT_SELECT		0x21
+#define MAX98505_R027_DOUT_HIZ_CFG1		0x27
+#define MAX98505_R028_DOUT_HIZ_CFG2		0x28
+#define MAX98505_R029_DOUT_HIZ_CFG3		0x29
+#define MAX98505_R02A_DOUT_HIZ_CFG4		0x2a
+#define MAX98505_R02C_FILTERS			0x2c
+#define MAX98505_R02D_GAIN			0x2d
+#define MAX98505_R033_ALC_HOLD_RLS		0x33
+#define MAX98505_R034_ALC_CONFIGURATION		0x34
+#define MAX98505_R036_BLOCK_ENABLE		0x36
+#define MAX98505_R037_CONFIGURATION		0x37
+#define MAX98505_R038_GLOBAL_ENABLE		0x38
+#define MAX98505_R03A_BOOST_LIMITER		0x3a
+#define MAX98505_R0FF_VERSION			0xff
+
+#define MAX98505_DAI_CLK_SOURCE_MASK		BIT(6)
+#define MAX98505_MDLL_MULT_MASK			GENMASK(3, 0)
+#define MAX98505_MDLL_MULT_MCLKX8		6
+#define MAX98505_MDLL_MULT_MCLKX16		8
+
+#define MAX98505_DAI_SR_MASK			GENMASK(7, 4)
+#define MAX98505_DAI_SR_SHIFT			4
+#define MAX98505_DAI_MAS_MASK			BIT(3)
+#define MAX98505_DAI_BSEL_MASK			GENMASK(2, 0)
+#define MAX98505_DAI_BSEL_32			0
+#define MAX98505_DAI_BSEL_48			1
+#define MAX98505_DAI_BSEL_64			2
+
+#define MAX98505_DAI_CHANSZ_MASK		GENMASK(7, 6)
+#define MAX98505_DAI_CHANSZ_16			BIT(6)
+#define MAX98505_DAI_CHANSZ_24			(2 << 6)
+#define MAX98505_DAI_CHANSZ_32			(3 << 6)
+#define MAX98505_DAI_WCI_MASK			BIT(3)
+#define MAX98505_DAI_BCI_MASK			BIT(2)
+#define MAX98505_DAI_DLY_MASK			BIT(1)
+
+#define MAX98505_DAC_IN_SEL_MASK		GENMASK(6, 5)
+#define MAX98505_DAC_IN_SEL_DIV2_SUMMED_DAI	(3 << 5)
+#define MAX98505_SPK_GAIN_MASK			GENMASK(4, 0)
+
+#define MAX98505_BST_EN_MASK			BIT(7)
+#define MAX98505_SPK_EN_MASK			BIT(4)
+#define MAX98505_EN_MASK			BIT(7)
+
+struct max98505_priv {
+	struct regmap *regmap;
+	struct device *dev;
+	struct clk *mclk;
+	unsigned int sysclk;
+	bool use_bclk;
+	/* Serialize DAPM, volume and system sleep transitions. */
+	struct mutex lock;
+	unsigned int bclk_ratio;
+	unsigned int volume;
+	bool dapm_on;
+	bool suspended;
+	bool active;
+	bool mclk_on;
+};
+
+static const struct {
+	u32 rate;
+	u8 sr;
+	u16 divisors[3][2]; /* [clock_idx][0=n, 1=m] */
+} max98505_rate_table[] = {
+	{  8000, 0, { {   1,   375 }, { 5, 1764 }, {   1,   384 } } },
+	{ 11025, 1, { { 147, 40000 }, { 1,  256 }, { 147, 40960 } } },
+	{ 16000, 3, { {   2,   375 }, { 5,  882 }, {   1,   192 } } },
+	{ 22050, 4, { { 147, 20000 }, { 1,  128 }, { 147, 20480 } } },
+	{ 32000, 6, { {   4,   375 }, { 5,  441 }, {   1,    96 } } },
+	{ 44100, 7, { { 147, 10000 }, { 1,   64 }, { 147, 10240 } } },
+	{ 48000, 8, { {   2,   125 }, { 5,  294 }, {   1,    64 } } },
+};
+
+static bool max98505_volatile_reg(struct device *dev, unsigned int reg)
+{
+	switch (reg) {
+	case MAX98505_R000_VBAT_DATA ... MAX98505_R00A_FLAG2:
+	case MAX98505_R00E_IRQ_CLEAR0 ... MAX98505_R010_IRQ_CLEAR2:
+	case MAX98505_R038_GLOBAL_ENABLE:
+	case MAX98505_R0FF_VERSION:
+		return true;
+	default:
+		return false;
+	}
+}
+
+static bool max98505_readable_reg(struct device *dev, unsigned int reg)
+{
+	switch (reg) {
+	case MAX98505_R00E_IRQ_CLEAR0 ... MAX98505_R010_IRQ_CLEAR2:
+	case MAX98505_R033_ALC_HOLD_RLS:
+		return false;
+	default:
+		return reg <= MAX98505_R03A_BOOST_LIMITER ||
+		       reg == MAX98505_R0FF_VERSION;
+	}
+}
+
+static const struct regmap_config max98505_regmap = {
+	.use_single_write = true,
+	.reg_bits	= 8,
+	.val_bits	= 8,
+	.max_register	= MAX98505_R0FF_VERSION,
+	.volatile_reg	= max98505_volatile_reg,
+	.readable_reg	= max98505_readable_reg,
+	.cache_type	= REGCACHE_MAPLE,
+};
+
+/* Code 0 mutes the amplifier. Codes 1 to 31 span -6 to +24 dB. */
+static const DECLARE_TLV_DB_SCALE(max98505_spk_tlv, -700, 100, 1);
+
+static int max98505_spk_vol_get(struct snd_kcontrol *kcontrol,
+				struct snd_ctl_elem_value *ucontrol)
+{
+	struct snd_soc_component *comp = snd_kcontrol_chip(kcontrol);
+	struct max98505_priv *max98505 = snd_soc_component_get_drvdata(comp);
+
+	guard(mutex)(&max98505->lock);
+	ucontrol->value.integer.value[0] = max98505->volume;
+	return 0;
+}
+
+static int max98505_spk_vol_put(struct snd_kcontrol *kcontrol,
+				struct snd_ctl_elem_value *ucontrol)
+{
+	struct snd_soc_component *comp = snd_kcontrol_chip(kcontrol);
+	struct max98505_priv *max98505 = snd_soc_component_get_drvdata(comp);
+	long sel = ucontrol->value.integer.value[0];
+	int ret;
+
+	if (sel < 0 || sel > 31)
+		return -EINVAL;
+
+	guard(mutex)(&max98505->lock);
+	if (max98505->volume == sel)
+		return 0;
+
+	if (max98505->active) {
+		ret = regmap_write_bits(max98505->regmap, MAX98505_R02D_GAIN,
+					MAX98505_SPK_GAIN_MASK, sel);
+		if (ret)
+			return ret;
+	}
+
+	max98505->volume = sel;
+	return 1;
+}
+
+static const struct snd_kcontrol_new max98505_snd_controls[] = {
+	SOC_SINGLE_EXT_TLV("Speaker Volume", MAX98505_R02D_GAIN,
+			   0, 31, 0,
+			   max98505_spk_vol_get, max98505_spk_vol_put,
+			   max98505_spk_tlv),
+};
+
+static int max98505_amp_disable(struct max98505_priv *max98505)
+{
+	int ret, err;
+
+	ret = regmap_write_bits(max98505->regmap, MAX98505_R02D_GAIN,
+				MAX98505_SPK_GAIN_MASK, 0);
+	usleep_range(5000, 6000);
+
+	err = regmap_write(max98505->regmap, MAX98505_R038_GLOBAL_ENABLE, 0);
+	ret = ret ?: err;
+
+	err = regmap_write_bits(max98505->regmap, MAX98505_R036_BLOCK_ENABLE,
+				MAX98505_BST_EN_MASK | MAX98505_SPK_EN_MASK, 0);
+	/* Keep the reference clock running until mute and power-down. */
+	if (max98505->mclk_on) {
+		clk_disable_unprepare(max98505->mclk);
+		max98505->mclk_on = false;
+	}
+	max98505->active = false;
+
+	return ret ?: err;
+}
+
+static int max98505_amp_enable(struct max98505_priv *max98505)
+{
+	unsigned int mask = MAX98505_BST_EN_MASK | MAX98505_SPK_EN_MASK;
+	int ret;
+
+	if (max98505->active)
+		return 0;
+
+	if (!max98505->use_bclk && max98505->mclk) {
+		ret = clk_prepare_enable(max98505->mclk);
+		if (ret)
+			return ret;
+		max98505->mclk_on = true;
+	}
+
+	/* A failed shutdown may have left the volatile enable bit set. */
+	ret = regmap_write(max98505->regmap, MAX98505_R038_GLOBAL_ENABLE, 0);
+	if (ret)
+		goto rollback;
+
+	ret = regcache_sync(max98505->regmap);
+	if (ret)
+		goto rollback;
+
+	ret = regmap_write_bits(max98505->regmap, MAX98505_R02D_GAIN,
+				MAX98505_SPK_GAIN_MASK, max98505->volume);
+	if (ret)
+		goto rollback;
+
+	ret = regmap_write_bits(max98505->regmap, MAX98505_R036_BLOCK_ENABLE,
+				mask, mask);
+	if (ret)
+		goto rollback;
+
+	ret = regmap_write(max98505->regmap, MAX98505_R038_GLOBAL_ENABLE,
+			   MAX98505_EN_MASK);
+	if (ret)
+		goto rollback;
+
+	max98505->active = true;
+	return 0;
+
+rollback:
+	if (max98505_amp_disable(max98505))
+		dev_err(max98505->dev, "Failed to shut down amplifier\n");
+	regcache_mark_dirty(max98505->regmap);
+	return ret;
+}
+
+/* DAPM may change the requested state while the I2C device is asleep. */
+static int max98505_set_power(struct max98505_priv *max98505, bool on)
+{
+	max98505->dapm_on = on;
+	if (max98505->suspended)
+		return 0;
+
+	if (on)
+		return max98505_amp_enable(max98505);
+
+	return max98505_amp_disable(max98505);
+}
+
+static int max98505_amp_event(struct snd_soc_dapm_widget *w,
+			      struct snd_kcontrol *kcontrol, int event)
+{
+	struct snd_soc_component *comp = snd_soc_dapm_to_component(w->dapm);
+	struct max98505_priv *max98505 = snd_soc_component_get_drvdata(comp);
+
+	guard(mutex)(&max98505->lock);
+	return max98505_set_power(max98505, event == SND_SOC_DAPM_POST_PMU);
+}
+
+static const struct snd_soc_dapm_widget max98505_dapm_widgets[] = {
+	SND_SOC_DAPM_DAC_E("Speaker Amp", "HiFi Playback", SND_SOC_NOPM, 0, 0,
+			   max98505_amp_event,
+			   SND_SOC_DAPM_POST_PMU | SND_SOC_DAPM_PRE_PMD),
+	SND_SOC_DAPM_OUTPUT("SPKOUT"),
+};
+
+static const struct snd_soc_dapm_route max98505_dapm_routes[] = {
+	{ "SPKOUT", NULL, "Speaker Amp" },
+};
+
+static int max98505_set_clock(struct max98505_priv *max98505,
+			      unsigned int rate, unsigned int ratio)
+{
+	unsigned long freq = max98505->sysclk;
+	unsigned int clock, mdll, i;
+	u16 n = 0, m = 0;
+	u8 dai_sr = 8;
+	bool found = false;
+	int ret;
+
+	if (max98505->use_bclk) {
+		if (freq && freq != rate * ratio)
+			return -EINVAL;
+
+		/* Use the vendor divider table's 12.288 MHz column for BCLK. */
+		freq = 12288000;
+	} else if (max98505->mclk) {
+		unsigned long actual = clk_get_rate(max98505->mclk);
+
+		if (freq && freq != actual)
+			return -EINVAL;
+		freq = actual;
+	}
+
+	switch (freq) {
+	case 6000000:
+		clock = 0;
+		mdll = MAX98505_MDLL_MULT_MCLKX16;
+		break;
+	case 11289600:
+		clock = 1;
+		mdll = MAX98505_MDLL_MULT_MCLKX8;
+		break;
+	case 12000000:
+		clock = 0;
+		mdll = MAX98505_MDLL_MULT_MCLKX8;
+		break;
+	case 12288000:
+		clock = 2;
+		mdll = MAX98505_MDLL_MULT_MCLKX8;
+		break;
+	default:
+		return -EINVAL;
+	}
+
+	for (i = 0; i < ARRAY_SIZE(max98505_rate_table); i++) {
+		if (max98505_rate_table[i].rate == rate) {
+			dai_sr = max98505_rate_table[i].sr;
+			n = max98505_rate_table[i].divisors[clock][0];
+			m = max98505_rate_table[i].divisors[clock][1];
+			found = true;
+			break;
+		}
+	}
+	if (!found)
+		return -EINVAL;
+
+	ret = regmap_update_bits(max98505->regmap, MAX98505_R01B_DAI_CLK_MODE2,
+				 MAX98505_DAI_SR_MASK,
+				 dai_sr << MAX98505_DAI_SR_SHIFT);
+	if (ret)
+		return ret;
+	ret = regmap_write(max98505->regmap, MAX98505_R01C_DAI_CLK_DIV_M_MSBS,
+			   m >> 8);
+	if (ret)
+		return ret;
+	ret = regmap_write(max98505->regmap, MAX98505_R01D_DAI_CLK_DIV_M_LSBS,
+			   m & 0xff);
+	if (ret)
+		return ret;
+	ret = regmap_write(max98505->regmap, MAX98505_R01E_DAI_CLK_DIV_N_MSBS,
+			   n >> 8);
+	if (ret)
+		return ret;
+	ret = regmap_write(max98505->regmap, MAX98505_R01F_DAI_CLK_DIV_N_LSBS,
+			   n & 0xff);
+	if (ret)
+		return ret;
+
+	if (max98505->use_bclk)
+		mdll |= MAX98505_DAI_CLK_SOURCE_MASK;
+
+	return regmap_update_bits(max98505->regmap, MAX98505_R01A_DAI_CLK_MODE1,
+				  MAX98505_DAI_CLK_SOURCE_MASK | MAX98505_MDLL_MULT_MASK,
+				  mdll);
+}
+
+static int max98505_dai_set_fmt(struct snd_soc_dai *dai, unsigned int fmt)
+{
+	struct max98505_priv *max98505 =
+		snd_soc_component_get_drvdata(dai->component);
+	unsigned int invert = 0;
+	int ret;
+
+	if ((fmt & SND_SOC_DAIFMT_FORMAT_MASK) != SND_SOC_DAIFMT_I2S ||
+	    (fmt & SND_SOC_DAIFMT_CLOCK_PROVIDER_MASK) != SND_SOC_DAIFMT_CBC_CFC)
+		return -EINVAL;
+
+	switch (fmt & SND_SOC_DAIFMT_INV_MASK) {
+	case SND_SOC_DAIFMT_NB_NF:
+		break;
+	case SND_SOC_DAIFMT_NB_IF:
+		invert = MAX98505_DAI_WCI_MASK;
+		break;
+	case SND_SOC_DAIFMT_IB_NF:
+		invert = MAX98505_DAI_BCI_MASK;
+		break;
+	case SND_SOC_DAIFMT_IB_IF:
+		invert = MAX98505_DAI_BCI_MASK | MAX98505_DAI_WCI_MASK;
+		break;
+	default:
+		return -EINVAL;
+	}
+
+	ret = regmap_update_bits(max98505->regmap, MAX98505_R01B_DAI_CLK_MODE2,
+				 MAX98505_DAI_MAS_MASK, 0);
+	if (ret)
+		return ret;
+
+	return regmap_update_bits(max98505->regmap, MAX98505_R020_FORMAT,
+				  MAX98505_DAI_BCI_MASK | MAX98505_DAI_WCI_MASK,
+				  invert);
+}
+
+static int max98505_dai_hw_params(struct snd_pcm_substream *substream,
+				  struct snd_pcm_hw_params *params,
+				  struct snd_soc_dai *dai)
+{
+	struct max98505_priv *max98505 =
+		snd_soc_component_get_drvdata(dai->component);
+	unsigned int ratio = max98505->bclk_ratio;
+	unsigned int width = params_width(params);
+	unsigned int chansz, bsel;
+	int ret;
+
+	switch (width) {
+	case 16:
+		chansz = MAX98505_DAI_CHANSZ_16;
+		break;
+	case 24:
+		chansz = MAX98505_DAI_CHANSZ_24;
+		break;
+	case 32:
+		chansz = MAX98505_DAI_CHANSZ_32;
+		break;
+	default:
+		return -EINVAL;
+	}
+
+	/* I2S has two slots, including for a mono PCM stream. */
+	if (!ratio)
+		ratio = 2 * params_physical_width(params);
+	if (ratio < 2 * width)
+		return -EINVAL;
+
+	switch (ratio) {
+	case 32:
+		bsel = MAX98505_DAI_BSEL_32;
+		break;
+	case 48:
+		bsel = MAX98505_DAI_BSEL_48;
+		break;
+	case 64:
+		bsel = MAX98505_DAI_BSEL_64;
+		break;
+	default:
+		return -EINVAL;
+	}
+
+	ret = max98505_set_clock(max98505, params_rate(params), ratio);
+	if (ret)
+		return ret;
+
+	ret = regmap_update_bits(max98505->regmap, MAX98505_R020_FORMAT,
+				 MAX98505_DAI_CHANSZ_MASK, chansz);
+	if (ret)
+		return ret;
+	return regmap_update_bits(max98505->regmap, MAX98505_R01B_DAI_CLK_MODE2,
+				  MAX98505_DAI_BSEL_MASK, bsel);
+}
+
+static int max98505_dai_set_bclk_ratio(struct snd_soc_dai *dai, unsigned int ratio)
+{
+	struct max98505_priv *max98505 = snd_soc_component_get_drvdata(dai->component);
+
+	if (ratio && ratio != 32 && ratio != 48 && ratio != 64)
+		return -EINVAL;
+
+	max98505->bclk_ratio = ratio;
+	return 0;
+}
+
+static int max98505_dai_set_sysclk(struct snd_soc_dai *dai, int clk_id,
+				   unsigned int freq, int dir)
+{
+	struct max98505_priv *max98505 =
+		snd_soc_component_get_drvdata(dai->component);
+
+	if (dir != SND_SOC_CLOCK_IN || (clk_id != 0 && clk_id != 1))
+		return -EINVAL;
+
+	guard(mutex)(&max98505->lock);
+	/* A zero rate releases the machine driver's clock selection. */
+	if (!freq) {
+		max98505->use_bclk = !max98505->mclk;
+		max98505->sysclk = 0;
+		return 0;
+	}
+
+	/* ID 0 selects MCLK and ID 1 selects the serial bit clock. */
+	if (!clk_id && freq != 6000000 && freq != 11289600 &&
+	    freq != 12000000 && freq != 12288000)
+		return -EINVAL;
+
+	max98505->use_bclk = clk_id == 1;
+	max98505->sysclk = freq;
+	return 0;
+}
+
+static const struct snd_soc_dai_ops max98505_dai_ops = {
+	.set_bclk_ratio = max98505_dai_set_bclk_ratio,
+	.set_sysclk	= max98505_dai_set_sysclk,
+	.set_fmt	= max98505_dai_set_fmt,
+	.hw_params	= max98505_dai_hw_params,
+};
+
+#define MAX98505_RATES		SNDRV_PCM_RATE_8000_48000
+#define MAX98505_FORMATS	(SNDRV_PCM_FMTBIT_S16_LE | \
+				 SNDRV_PCM_FMTBIT_S24_LE | \
+				 SNDRV_PCM_FMTBIT_S32_LE)
+
+static struct snd_soc_dai_driver max98505_dai[] = {
+	{
+		.name = "max98505-aif1",
+		.playback = {
+			.stream_name	= "HiFi Playback",
+			.channels_min	= 1,
+			.channels_max	= 2,
+			.rates		= MAX98505_RATES,
+			.formats	= MAX98505_FORMATS,
+		},
+		.ops = &max98505_dai_ops,
+	},
+};
+
+static const struct reg_sequence max98505_init_regs[] = {
+	{ MAX98505_R038_GLOBAL_ENABLE, 0x00 },
+	{ MAX98505_R020_FORMAT, MAX98505_DAI_CHANSZ_16 | MAX98505_DAI_DLY_MASK },
+	{ MAX98505_R021_TDM_SLOT_SELECT, 0xc8 },
+	{ MAX98505_R027_DOUT_HIZ_CFG1, 0xff },
+	{ MAX98505_R028_DOUT_HIZ_CFG2, 0xff },
+	{ MAX98505_R029_DOUT_HIZ_CFG3, 0xff },
+	{ MAX98505_R02A_DOUT_HIZ_CFG4, 0xf0 },
+	{ MAX98505_R02C_FILTERS, 0xd9 },
+	{ MAX98505_R034_ALC_CONFIGURATION, 0x12 },
+	{ MAX98505_R037_CONFIGURATION, 0x00 },
+	{ MAX98505_R03A_BOOST_LIMITER, 0xf8 },
+	{ MAX98505_R02D_GAIN, MAX98505_DAC_IN_SEL_DIV2_SUMMED_DAI },
+};
+
+static int max98505_component_probe(struct snd_soc_component *comp)
+{
+	struct max98505_priv *max98505 = snd_soc_component_get_drvdata(comp);
+	int ret;
+
+	ret = regmap_multi_reg_write(max98505->regmap, max98505_init_regs,
+				     ARRAY_SIZE(max98505_init_regs));
+	if (ret)
+		return ret;
+
+	ret = regmap_update_bits(max98505->regmap, MAX98505_R01B_DAI_CLK_MODE2,
+				 MAX98505_DAI_MAS_MASK | MAX98505_DAI_BSEL_MASK,
+				 MAX98505_DAI_BSEL_32);
+	if (ret)
+		return ret;
+
+	return regmap_write(max98505->regmap, MAX98505_R036_BLOCK_ENABLE, 0);
+}
+
+static const struct snd_soc_component_driver max98505_component_driver = {
+	.probe			= max98505_component_probe,
+	.controls		= max98505_snd_controls,
+	.num_controls		= ARRAY_SIZE(max98505_snd_controls),
+	.dapm_widgets		= max98505_dapm_widgets,
+	.num_dapm_widgets	= ARRAY_SIZE(max98505_dapm_widgets),
+	.dapm_routes		= max98505_dapm_routes,
+	.num_dapm_routes	= ARRAY_SIZE(max98505_dapm_routes),
+	.endianness		= 1,
+};
+
+static int max98505_suspend(struct device *dev)
+{
+	struct max98505_priv *max98505 = dev_get_drvdata(dev);
+	int ret;
+
+	guard(mutex)(&max98505->lock);
+	if (max98505->active) {
+		ret = max98505_amp_disable(max98505);
+		if (ret) {
+			/* PM will not resume the device that failed suspend. */
+			if (max98505_amp_enable(max98505))
+				dev_err(dev, "Failed to restore amplifier\n");
+			return ret;
+		}
+	}
+
+	max98505->suspended = true;
+	regcache_cache_only(max98505->regmap, true);
+	regcache_mark_dirty(max98505->regmap);
+	return 0;
+}
+
+static int max98505_resume(struct device *dev)
+{
+	struct max98505_priv *max98505 = dev_get_drvdata(dev);
+	int ret;
+
+	guard(mutex)(&max98505->lock);
+	regcache_cache_only(max98505->regmap, false);
+	max98505->suspended = false;
+
+	/*
+	 * Rebuild gain and block enables from the requested state, even
+	 * when a previous failed resume left the cache muted.
+	 */
+	if (max98505->dapm_on)
+		return max98505_amp_enable(max98505);
+
+	ret = regcache_sync(max98505->regmap);
+	if (ret)
+		regcache_mark_dirty(max98505->regmap);
+
+	return ret;
+}
+
+static DEFINE_SIMPLE_DEV_PM_OPS(max98505_pm_ops, max98505_suspend, max98505_resume);
+
+static void max98505_i2c_shutdown(struct i2c_client *client)
+{
+	struct max98505_priv *max98505 = i2c_get_clientdata(client);
+
+	guard(mutex)(&max98505->lock);
+	if (max98505_set_power(max98505, false))
+		dev_err(&client->dev, "Failed to shut down amplifier\n");
+}
+
+static int max98505_i2c_probe(struct i2c_client *client)
+{
+	static const char * const supplies[] = { "vbat", "dvdd", "pvdd", "vioc" };
+	struct device *dev = &client->dev;
+	struct max98505_priv *max98505;
+	unsigned int rev = 0;
+	int ret;
+
+	max98505 = devm_kzalloc_obj(dev, *max98505);
+	if (!max98505)
+		return -ENOMEM;
+
+	mutex_init(&max98505->lock);
+	max98505->dev = dev;
+	max98505->volume = 0x14;
+
+	ret = devm_regulator_bulk_get_enable(dev, ARRAY_SIZE(supplies), supplies);
+	if (ret)
+		return dev_err_probe(dev, ret, "Failed to enable supplies\n");
+
+	max98505->mclk = devm_clk_get_optional(dev, NULL);
+	if (IS_ERR(max98505->mclk))
+		return dev_err_probe(dev, PTR_ERR(max98505->mclk),
+				     "Failed to get MCLK\n");
+	max98505->use_bclk = !max98505->mclk;
+
+	max98505->regmap = devm_regmap_init_i2c(client, &max98505_regmap);
+	if (IS_ERR(max98505->regmap))
+		return dev_err_probe(dev, PTR_ERR(max98505->regmap),
+				     "failed to allocate regmap\n");
+
+	ret = regmap_read(max98505->regmap, MAX98505_R0FF_VERSION, &rev);
+	if (ret)
+		return dev_err_probe(dev, ret, "failed to read version\n");
+
+	switch (rev) {
+	case 0x51:
+	case 0x80:
+	case 0x8a:
+	case 0x8b:
+		dev_dbg(dev, "MAX98505 revision %#02x\n", rev);
+		break;
+	default:
+		return dev_err_probe(dev, -ENODEV,
+				     "unexpected MAX98505 version %#02x\n",
+				     rev);
+	}
+
+	i2c_set_clientdata(client, max98505);
+
+	return devm_snd_soc_register_component(dev, &max98505_component_driver,
+					       max98505_dai,
+					       ARRAY_SIZE(max98505_dai));
+}
+
+static const struct of_device_id max98505_of_match[] = {
+	{ .compatible = "maxim,max98505" },
+	{ }
+};
+MODULE_DEVICE_TABLE(of, max98505_of_match);
+
+static const struct i2c_device_id max98505_i2c_id[] = {
+	{ .name = "max98505" },
+	{ }
+};
+MODULE_DEVICE_TABLE(i2c, max98505_i2c_id);
+
+static struct i2c_driver max98505_i2c_driver = {
+	.driver = {
+		.name		= "max98505",
+		.of_match_table	= max98505_of_match,
+		.pm		= pm_sleep_ptr(&max98505_pm_ops),
+	},
+	.probe		= max98505_i2c_probe,
+	.remove		= max98505_i2c_shutdown,
+	.shutdown	= max98505_i2c_shutdown,
+	.id_table	= max98505_i2c_id,
+};
+module_i2c_driver(max98505_i2c_driver);
+
+MODULE_AUTHOR("Jiang Tianyou <jiangtianyou189@gmail.com>");
+MODULE_DESCRIPTION("ASoC Maxim MAX98505 speaker amplifier driver");
+MODULE_LICENSE("GPL");

-- 
2.56.1

