From: He Xin <hexin@hexin.host>
Date: Mon, 30 Nov 2026 14:29:31 +0800
Subject: [PATCH v2 02/18] iio: accel: adxl345_core: support mount matrix
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261130-work-v2-2-9eccecc71702@hexin.host>
References: <20261130-work-v2-0-9eccecc71702@hexin.host>
In-Reply-To: <20261130-work-v2-0-9eccecc71702@hexin.host>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796020192; l=1983;
 i=hexin@hexin.host; s=20261130; h=from:subject:message-id;
 bh=vcTY1vlFzuv2SoiK0vM4PDoEL2iTZjUx/nyTNgT40dc=;
 b=OfFW9s4CRbjvx1sXZ2JZqOJ5J9NXNYPzzPrCkvAFz0QSeykQncI6KAVS4MN6H+R0miKrgGE4Z
 eHvQjh6Kw7oB2DlOOvg4si2wGPlpJSD3/KGPS/0acOD0mGCBo+6shyZ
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
 drivers/iio/accel/adxl345_core.c | 21 +++++++++++++++++++++
 1 file changed, 21 insertions(+)

diff --git a/drivers/iio/accel/adxl345_core.c b/drivers/iio/accel/adxl345_core.c
index 6c9080d88c..44816b48f6 100644
--- a/drivers/iio/accel/adxl345_core.c
+++ b/drivers/iio/accel/adxl345_core.c
@@ -203,6 +203,7 @@ struct adxl345_state {
 	u32 tap_latent_us;
 	u32 tap_window_us;
 
+	struct iio_mount_matrix orientation;
 	__le16 fifo_buf[ADXL345_DIRS * ADXL345_FIFO_SIZE + 1] __aligned(IIO_DMA_MINALIGN);
 };
 
@@ -248,8 +249,23 @@ static const struct iio_event_spec adxl345_events[] = {
 	},
 };
 
+static const struct iio_mount_matrix *
+adxl345_core_get_mount_matrix(const struct iio_dev *indio_dev,
+			      const struct iio_chan_spec *chan)
+{
+	struct adxl345_state *st = iio_priv(indio_dev);
+
+	return &st->orientation;
+}
+
+static const struct iio_chan_spec_ext_info adxl345_core_ext_info[] = {
+	IIO_MOUNT_MATRIX(IIO_SHARED_BY_TYPE, adxl345_core_get_mount_matrix),
+	{ }
+};
+
 #define ADXL345_CHANNEL(index, reg, axis) {					\
 	.type = IIO_ACCEL,						\
+	.ext_info = adxl345_core_ext_info,				\
 	.modified = 1,							\
 	.channel2 = IIO_MOD_##axis,					\
 	.address = (reg),						\
@@ -1902,6 +1918,11 @@ int adxl345_core_probe(struct device *dev, struct regmap *regmap,
 		return -ENOMEM;
 
 	st = iio_priv(indio_dev);
+
+	ret = iio_read_mount_matrix(dev, &st->orientation);
+	if (ret)
+		return ret;
+
 	st->regmap = regmap;
 	st->info = device_get_match_data(dev);
 	if (!st->info)

-- 
2.53.0

