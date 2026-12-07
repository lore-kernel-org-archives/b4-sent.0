From: Aurelie Fontaine <aurelie.fontaine@tdk.com>
Date: Mon, 07 Dec 2026 15:17:14 +0100
Subject: [PATCH 6/6] iio: magnetometer: ict1531x: add magnetic reset
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261207-iio-mag-ict1531x-v1-6-e64942d73e49@tdk.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796653037; l=2801;
 i=aurelie.fontaine@tdk.com; s=20261207; h=from:subject:message-id;
 bh=YeH+QZrykXiiIh5WIQojVWzVfY0vVBi940hp26+Y3HM=;
 b=mQl7ts1Wdsc2ml5jOKF/KRKyZvOtJMes2PPe6YI6KKAynjV5qL6XrDzNLy1waZWjgx55PCpqZ
 iuEY16P0QF0B5iJOQqCvcoaKMAzxqhmAanQWnuGExs6ey5dTtMCqHII
X-Developer-Key: i=aurelie.fontaine@tdk.com; a=ed25519;
 pk=pv0WyxZm5hYkO8AL1UtIgOYL7E6rg8MOBfqHD+5ItyM=
X-Endpoint-Received: by B4 Relay for aurelie.fontaine@tdk.com/20261207 with auth_id=1776
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Enable new ICT-1531x attribute magnetic reset to set MRM mode
and trigger a magnetic reset of the TMR sensor element with a
pulsed current.

Signed-off-by: Aurelie Fontaine <aurelie.fontaine@tdk.com>
---
 drivers/iio/magnetometer/ict1531x.c | 50 ++++++++++++++++++++++++++++++++++++-
 1 file changed, 49 insertions(+), 1 deletion(-)

diff --git a/drivers/iio/magnetometer/ict1531x.c b/drivers/iio/magnetometer/ict1531x.c
index d51d99f3db6b..19618d59e011 100644
--- a/drivers/iio/magnetometer/ict1531x.c
+++ b/drivers/iio/magnetometer/ict1531x.c
@@ -98,6 +98,23 @@ struct ict1531x_state {
 	struct ict1531x_data sample __aligned(IIO_DMA_MINALIGN);
 };
 
+static int ict1531x_do_mrm(struct ict1531x_state *st)
+{
+	unsigned int reg_val;
+	int ret;
+
+	reg_val = ICT1531X_MODE_CTRL_MODE(ICT1531X_MODE_CTRL_MODE_MRM);
+	ret = regmap_write(st->map, ICT1531X_REG_MODE_CTRL, reg_val);
+	if (ret)
+		return ret;
+
+	/* wait 10 us and go back to sleep */
+	fsleep(10);
+
+	reg_val = ICT1531X_MODE_CTRL_MODE(ICT1531X_MODE_CTRL_MODE_SLEEP);
+	return regmap_write(st->map, ICT1531X_REG_MODE_CTRL, reg_val);
+}
+
 static int ict1531x_do_single_meas(struct ict1531x_state *st)
 {
 	unsigned int reg_val;
@@ -313,13 +330,43 @@ static ssize_t ict1531x_samp_freq_store(struct device *dev,
 	return count;
 }
 
+static ssize_t magnetic_reset_store(struct device *dev, struct device_attribute *attr,
+				    const char *buf, size_t len)
+{
+	struct iio_dev *indio_dev = dev_to_iio_dev(dev);
+	struct ict1531x_state *st = iio_priv(indio_dev);
+	bool mag_reset;
+	int ret;
+
+	if (kstrtobool(buf, &mag_reset) || !mag_reset)
+		return -EINVAL;
+
+	guard(mutex)(&st->lock);
+
+	ret = ict1531x_do_mrm(st);
+	if (ret)
+		return ret;
+
+	if (iio_buffer_enabled(indio_dev) && st->odr >= 0) {
+		ret = ict1531x_start_pulsed(st);
+		if (ret)
+			return ret;
+		/* init frame count for ignoring 1st value */
+		st->frame_cnt = -1;
+	}
+
+	return ret ? ret : len;
+}
+
 /* do not advertise 320Hz because it is not possible with single measurement */
 static IIO_CONST_ATTR_SAMP_FREQ_AVAIL("0 5 10 20 50 100 200");
 static IIO_DEV_ATTR_SAMP_FREQ(0644, ict1531x_samp_freq_show, ict1531x_samp_freq_store);
+static IIO_DEVICE_ATTR_WO(magnetic_reset, 0);
 
 static struct attribute *ict1531x_attributes[] = {
 	&iio_const_attr_sampling_frequency_available.dev_attr.attr,
 	&iio_dev_attr_sampling_frequency.dev_attr.attr,
+	&iio_dev_attr_magnetic_reset.dev_attr.attr,
 	NULL,
 };
 
@@ -460,7 +507,8 @@ static int ict1531x_init_chip(struct ict1531x_state *st)
 		return -ENODEV;
 	}
 
-	return ret;
+	/* launch MRM to finalize init */
+	return ict1531x_do_mrm(st);
 }
 
 static const struct regmap_config ict1531x_regmap_config = {

-- 
2.34.1

