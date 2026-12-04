From: He Xin <hexin@hexin.host>
Date: Fri, 04 Dec 2026 19:13:07 +0800
Subject: [PATCH v3 16/18] iio: accel: mxc6255: support mount matrix
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261204-work-v3-16-c7b74b9bc63f@hexin.host>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796382823; l=2021;
 i=hexin@hexin.host; s=20261130; h=from:subject:message-id;
 bh=EZ/3r6LeZ0osz3t28l4EoxYGb+Vx5S3MI9Ypv2noROU=;
 b=+9C4orjhhXFTAST3dwp3UzTCKUvHZ7cjMgJ/qyMG/f7s+W9Wk4HwthBrOAE9I6tUV/mS92VdB
 n3HFQc7cg5hDIlyPXT27V+KHskt5nBl6OfrjVwRgEWNOdLVA5UuZO7V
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
 drivers/iio/accel/mxc6255.c | 23 +++++++++++++++++++++++
 1 file changed, 23 insertions(+)

diff --git a/drivers/iio/accel/mxc6255.c b/drivers/iio/accel/mxc6255.c
index a9f41cf27a..e14ca1509a 100644
--- a/drivers/iio/accel/mxc6255.c
+++ b/drivers/iio/accel/mxc6255.c
@@ -42,6 +42,7 @@ enum mxc6255_axis {
 struct mxc6255_data {
 	struct i2c_client *client;
 	struct regmap *regmap;
+	struct iio_mount_matrix orientation;
 };
 
 static int mxc6255_read_raw(struct iio_dev *indio_dev,
@@ -76,8 +77,23 @@ static const struct iio_info mxc6255_info = {
 	.read_raw	= mxc6255_read_raw,
 };
 
+static const struct iio_mount_matrix *
+mxc6255_get_mount_matrix(const struct iio_dev *indio_dev,
+			 const struct iio_chan_spec *chan)
+{
+	struct mxc6255_data *data = iio_priv(indio_dev);
+
+	return &data->orientation;
+}
+
+static const struct iio_chan_spec_ext_info mxc6255_ext_info[] = {
+	IIO_MOUNT_MATRIX(IIO_SHARED_BY_TYPE, mxc6255_get_mount_matrix),
+	{ }
+};
+
 #define MXC6255_CHANNEL(_axis, reg) {				\
 	.type = IIO_ACCEL,					\
+	.ext_info = mxc6255_ext_info,				\
 	.modified = 1,						\
 	.channel2 = IIO_MOD_##_axis,				\
 	.address = reg,						\
@@ -130,6 +146,13 @@ static int mxc6255_probe(struct i2c_client *client)
 	}
 
 	data = iio_priv(indio_dev);
+
+	if (!iio_read_acpi_mount_matrix(&client->dev, &data->orientation, "ROTM")) {
+		ret = iio_read_mount_matrix(&client->dev, &data->orientation);
+		if (ret)
+			return ret;
+	}
+
 	i2c_set_clientdata(client, indio_dev);
 	data->client = client;
 	data->regmap = regmap;

-- 
2.53.0

