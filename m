From: Aurelie Fontaine <aurelie.fontaine@tdk.com>
Date: Mon, 07 Dec 2026 15:17:11 +0100
Subject: [PATCH 3/6] iio: magnetometer: ict1531x: :add pulsed mode and
 sampling frequency attribute
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261207-iio-mag-ict1531x-v1-3-e64942d73e49@tdk.com>
References: <20261207-iio-mag-ict1531x-v1-0-e64942d73e49@tdk.com>
In-Reply-To: <20261207-iio-mag-ict1531x-v1-0-e64942d73e49@tdk.com>
To: Jonathan Cameron <jic23@kernel.org>, 
 David Lechner <dlechner@baylibre.com>, 
 =?utf-8?q?Nuno_S=C3=A1?= <nuno.sa@analog.com>, 
 Andy Shevchenko <andy@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: linux-iio@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Aurelie Fontaine <aurelie.fontaine@tdk.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796653037; l=6015;
 i=aurelie.fontaine@tdk.com; s=20261207; h=from:subject:message-id;
 bh=BMwKDr1yCDIYxljxJAuumQIfVjMzK21TpeOyNeCUaCo=;
 b=nBnGIP40iK8VjMOkh2fQQmyrQmuA2bSEXkpW+sczk3380zrfONEsqMHqm4b7IGWi17BdBNFSy
 FMviO4oRp9RAlBo8qTDeHwN5JXIqyBAXiSKRjChVMkTxlB5S9caNbsJ
X-Developer-Key: i=aurelie.fontaine@tdk.com; a=ed25519;
 pk=pv0WyxZm5hYkO8AL1UtIgOYL7E6rg8MOBfqHD+5ItyM=
X-Endpoint-Received: by B4 Relay for aurelie.fontaine@tdk.com/20261207 with auth_id=1776
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add Pulsed mode support for ICT-1531x. It configures sampling data rate
with the available frequencies: 200Hz, 100Hz, 50Hz, 20Hz, 10Hz and 5Hz.
The sampling frequency value 0 is kept for Single-Shot measurement mode.

Signed-off-by: Aurelie Fontaine <aurelie.fontaine@tdk.com>
---
 drivers/iio/magnetometer/ict1531x.c | 136 ++++++++++++++++++++++++++++++++++--
 1 file changed, 130 insertions(+), 6 deletions(-)

diff --git a/drivers/iio/magnetometer/ict1531x.c b/drivers/iio/magnetometer/ict1531x.c
index bc7ea859998b..82379cd8135c 100644
--- a/drivers/iio/magnetometer/ict1531x.c
+++ b/drivers/iio/magnetometer/ict1531x.c
@@ -93,6 +93,7 @@ struct ict1531x_state {
 	struct regulator *vdd;
 	struct iio_mount_matrix orientation;
 	struct iio_sw_trigger *sw_trig;
+	int odr;
 	int frame_cnt;
 	struct ict1531x_data sample __aligned(IIO_DMA_MINALIGN);
 };
@@ -112,6 +113,15 @@ static int ict1531x_do_single_meas(struct ict1531x_state *st)
 	return 0;
 }
 
+static int ict1531x_start_pulsed(struct ict1531x_state *st)
+{
+	unsigned int val;
+
+	val = ICT1531X_MODE_CTRL_MODE(ICT1531X_MODE_CTRL_MODE_PULSED) |
+		      ICT1531X_MODE_CTRL_ODR(st->odr);
+	return regmap_write(st->map, ICT1531X_REG_MODE_CTRL, val);
+}
+
 static irqreturn_t ict1531x_read_data(int irq, void *handle)
 {
 	struct iio_poll_func *pf = handle;
@@ -126,11 +136,13 @@ static irqreturn_t ict1531x_read_data(int irq, void *handle)
 
 	guard(mutex)(&st->lock);
 
-	/* launch single measurement */
-	ret = ict1531x_do_single_meas(st);
-	if (ret) {
-		dev_err(regmap_get_device(st->map), "single measurement error %d\n", ret);
-		goto exit;
+	/* launch single measurement if pulsed mode off */
+	if (st->odr < 0) {
+		ret = ict1531x_do_single_meas(st);
+		if (ret) {
+			dev_err(regmap_get_device(st->map), "single measurement error %d\n", ret);
+			goto exit;
+		}
 	}
 
 	ret = regmap_bulk_read(st->map, ICT1531X_REG_FRAME_CNT, &st->sample, sizeof(st->sample));
@@ -232,8 +244,92 @@ static const struct iio_chan_spec_ext_info ict1531x_ext_info[] = {
 	{ },
 };
 
+static const unsigned int ict1531x_mode_freqs[] = {
+	[ICT1531X_MODE_CTRL_ODR_100Hz] = 100,
+	[ICT1531X_MODE_CTRL_ODR_50HZ] = 50,
+	[ICT1531X_MODE_CTRL_ODR_20HZ] = 20,
+	[ICT1531X_MODE_CTRL_ODR_10HZ] = 10,
+	[ICT1531X_MODE_CTRL_ODR_5HZ] = 5,
+	[ICT1531X_MODE_CTRL_ODR_320HZ] = 320,
+	[ICT1531X_MODE_CTRL_ODR_200HZ] = 200,
+};
+
+static ssize_t ict1531x_samp_freq_show(struct device *dev,
+				       struct device_attribute *attr, char *buf)
+{
+	struct ict1531x_state *st = iio_priv(dev_to_iio_dev(dev));
+	unsigned int freq;
+
+	scoped_guard(mutex, &st->lock) {
+		if (st->odr < 0)
+			freq = 0;
+		else
+			freq = ict1531x_mode_freqs[st->odr];
+	}
+
+	return sysfs_emit(buf, "%u\n", freq);
+}
+
+static ssize_t ict1531x_samp_freq_store(struct device *dev,
+					struct device_attribute *attr,
+					const char *buf, size_t count)
+{
+	struct iio_dev *indio_dev = dev_to_iio_dev(dev);
+	struct ict1531x_state *st = iio_priv(indio_dev);
+	unsigned int sampling_frequency;
+	int odr;
+	unsigned int i;
+	int ret;
+
+	if (kstrtouint(buf, 10, &sampling_frequency))
+		return -EINVAL;
+
+	/* set odr to -1 if sampling frequency is 0 for single shot in trigger */
+	odr = -1;
+	if (sampling_frequency == 0)
+		goto exit;
+
+	for (i = 0; i < ARRAY_SIZE(ict1531x_mode_freqs); ++i) {
+		if (ict1531x_mode_freqs[i] == sampling_frequency) {
+			odr = i;
+			break;
+		}
+	}
+	if (odr == -1)
+		return -EINVAL;
+
+exit:
+	scoped_guard(mutex, &st->lock) {
+		st->odr = odr;
+		if (iio_buffer_enabled(indio_dev) && st->odr >= 0) {
+			ret = ict1531x_start_pulsed(st);
+			if (ret)
+				return ret;
+			/* init frame count for ignoring 1st value */
+			st->frame_cnt = -1;
+		}
+	}
+
+	return count;
+}
+
+/* do not advertise 320Hz because it is not possible with single measurement */
+static IIO_CONST_ATTR_SAMP_FREQ_AVAIL("0 5 10 20 50 100 200");
+static IIO_DEV_ATTR_SAMP_FREQ(0644, ict1531x_samp_freq_show, ict1531x_samp_freq_store);
+
+static struct attribute *ict1531x_attributes[] = {
+	&iio_const_attr_sampling_frequency_available.dev_attr.attr,
+	&iio_dev_attr_sampling_frequency.dev_attr.attr,
+	NULL,
+};
+
+static const struct attribute_group ict1531x_attribute_group = {
+	.attrs = ict1531x_attributes,
+};
+
 static const struct iio_info ict1531x_info = {
 	.read_raw = &ict1531x_read_raw,
+	.attrs = &ict1531x_attribute_group,
 };
 
 #define ICT1531X_CHANNEL_TEMP(_index, _addr)				\
@@ -294,17 +390,43 @@ static const unsigned long ict1531x_scan_masks[] = {
 static int ict1531x_enable_buffer(struct iio_dev *indio_dev)
 {
 	struct ict1531x_state *st = iio_priv(indio_dev);
+	int ret;
 
 	guard(mutex)(&st->lock);
 
+	/* start pulsed mode if odr is configured */
+	ret = 0;
+	if (st->odr >= 0)
+		ret = ict1531x_start_pulsed(st);
+
 	/* init frame count for ignoring 1st value */
 	st->frame_cnt = -1;
 
-	return 0;
+	return ret;
+}
+
+static int ict1531x_disable_buffer(struct iio_dev *indio_dev)
+{
+	struct ict1531x_state *st = iio_priv(indio_dev);
+	unsigned int val;
+	int ret;
+
+	guard(mutex)(&st->lock);
+
+	ret = 0;
+	/* stop pulsed mode if odr is configured */
+	if (st->odr >= 0) {
+		val = ICT1531X_MODE_CTRL_MODE(ICT1531X_MODE_CTRL_MODE_SLEEP) |
+		      ICT1531X_MODE_CTRL_ODR(st->odr);
+		ret = regmap_write(st->map, ICT1531X_REG_MODE_CTRL, val);
+	}
+
+	return ret;
 }
 
 static const struct iio_buffer_setup_ops ict1531x_buffer_ops = {
 	.preenable = ict1531x_enable_buffer,
+	.postdisable = ict1531x_disable_buffer,
 };
 
 static int ict1531x_init_chip(struct ict1531x_state *st)
@@ -366,6 +488,8 @@ static int ict1531x_probe(struct i2c_client *client)
 	st = iio_priv(indio_dev);
 	st->map = regmap;
 	mutex_init(&st->lock);
+	/* init odr to single mode */
+	st->odr = -1;
 
 	ret = iio_read_mount_matrix(dev, &st->orientation);
 	if (ret) {

-- 
2.34.1

