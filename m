From: He Xin <hexin@hexin.host>
Date: Fri, 04 Dec 2026 19:12:57 +0800
Subject: [PATCH v3 06/18] iio: accel: adxl380: support mount matrix
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261204-work-v3-6-c7b74b9bc63f@hexin.host>
References: <20261204-work-v3-0-c7b74b9bc63f@hexin.host>
In-Reply-To: <20261204-work-v3-0-c7b74b9bc63f@hexin.host>
To: linux-iio@vger.kernel.org, 
 Michael Hennerich <Michael.Hennerich@analog.com>, 
 Puranjay Mohan <puranjay@kernel.org>, 
 Marcelo Schmitt <marcelo.schmitt@analog.com>, 
 Antoniu Miclaus <antoniu.miclaus@analog.com>, 
 Ramona Gradinariu <ramona.gradinariu@analog.com>, 
 Petre Rodan <petre.rodan@subdimension.ro>
Cc: Jonathan Cameron <jic23@kernel.org>, 
 David Lechner <dlechner@baylibre.com>, 
 =?utf-8?q?Nuno_S=C3=A1?= <nuno.sa@analog.com>, 
 Andy Shevchenko <andy@kernel.org>, linux@analog.com, 
 He Xin <hexin@hexin.host>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796382823; l=1961;
 i=hexin@hexin.host; s=20261130; h=from:subject:message-id;
 bh=KHX2ONd6z2k/4JuvyXKGtlufu/02VeQpq5/JZS/7EIk=;
 b=D5GPXKkBAoPYKDDLf7qA6m3Nvk2QHnx38h58jU0CmF6s3f4rFMWSiUligqvVLw/QaLfnRyKM5
 eXo1yE5kLnZCUd+phR9zxFSoUz+AktsdVRtCXAAdx0kMc5kAp3qBInV
X-Developer-Key: i=hexin@hexin.host; a=ed25519;
 pk=XShmjlZrsbSLtSY1GT4Ptl+4KQ/QVjE9VGdvbN87rFk=
X-Endpoint-Received: by B4 Relay for hexin@hexin.host/20261130 with auth_id=1691
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The driver ignores the mount matrix described by the firmware (ACPI
_DSD "mount-matrix" or the devicetree property), so the orientation
reported to userspace is wrong whenever the sensor is not mounted
axis-aligned with the display.

Read the mount matrix at probe time and expose it through
IIO_MOUNT_MATRIX(), as several other accelerometer drivers already do.

Signed-off-by: He Xin <hexin@hexin.host>
---
 drivers/iio/accel/adxl380.c | 22 ++++++++++++++++++++++
 1 file changed, 22 insertions(+)

diff --git a/drivers/iio/accel/adxl380.c b/drivers/iio/accel/adxl380.c
index 03b1403035..435ba9d997 100644
--- a/drivers/iio/accel/adxl380.c
+++ b/drivers/iio/accel/adxl380.c
@@ -223,6 +223,7 @@ struct adxl380_state {
 	int lpf_tbl[4];
 	int hpf_tbl[7][2];
 
+	struct iio_mount_matrix orientation;
 	__be16 fifo_buf[ADXL380_FIFO_SAMPLES] __aligned(IIO_DMA_MINALIGN);
 };
 
@@ -1785,8 +1786,23 @@ static const struct iio_event_spec adxl380_events[] = {
 	},
 };
 
+static const struct iio_mount_matrix *
+adxl380_get_mount_matrix(const struct iio_dev *indio_dev,
+			 const struct iio_chan_spec *chan)
+{
+	struct adxl380_state *st = iio_priv(indio_dev);
+
+	return &st->orientation;
+}
+
+static const struct iio_chan_spec_ext_info adxl380_ext_info[] = {
+	IIO_MOUNT_MATRIX(IIO_SHARED_BY_TYPE, adxl380_get_mount_matrix),
+	{ }
+};
+
 #define ADXL380_ACCEL_CHANNEL(index, reg, axis) {			\
 	.type = IIO_ACCEL,						\
+	.ext_info = adxl380_ext_info,					\
 	.address = reg,							\
 	.modified = 1,							\
 	.channel2 = IIO_MOD_##axis,					\
@@ -1978,6 +1994,12 @@ int adxl380_probe(struct device *dev, struct regmap *regmap,
 
 	st = iio_priv(indio_dev);
 
+	if (!iio_read_acpi_mount_matrix(dev, &st->orientation, "ROTM")) {
+		ret = iio_read_mount_matrix(dev, &st->orientation);
+		if (ret)
+			return ret;
+	}
+
 	st->dev = dev;
 	st->regmap = regmap;
 	st->chip_info = chip_info;

-- 
2.53.0

