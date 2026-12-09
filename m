From: He Xin <hexin@hexin.host>
Date: Wed, 09 Dec 2026 18:19:06 +0800
Subject: [PATCH v2 1/2] iio: accel: stk8ba50: support mount matrix
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261209-stk8ba50-mm-v2-1-15588f022d0b@hexin.host>
References: <20261209-stk8ba50-mm-v2-0-15588f022d0b@hexin.host>
In-Reply-To: <20261209-stk8ba50-mm-v2-0-15588f022d0b@hexin.host>
To: linux-iio@vger.kernel.org
Cc: Jonathan Cameron <jic23@kernel.org>, 
 David Lechner <dlechner@baylibre.com>, 
 =?utf-8?q?Nuno_S=C3=A1?= <nuno.sa@analog.com>, 
 Andy Shevchenko <andy@kernel.org>, He Xin <hexin@hexin.host>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796811562; l=2789;
 i=hexin@hexin.host; s=20261130; h=from:subject:message-id;
 bh=P6RbyvKTElVNdJ/qP6WJbQg7nXb/kQmSWQi+WqaEHdY=;
 b=azmAYihjWmKHJCgUt+TTVaS8f9FqTMfwpooGSnzfkjHSTxGBuCO6iSy8j8wSM2ZC2akuseDzg
 LhtTblVraxoDEFO6c+WKhV3oLtqSgVGzNGYKx0eixQEQdcTe/cXKAm+
X-Developer-Key: i=hexin@hexin.host; a=ed25519;
 pk=XShmjlZrsbSLtSY1GT4Ptl+4KQ/QVjE9VGdvbN87rFk=
X-Endpoint-Received: by B4 Relay for hexin@hexin.host/20261130 with auth_id=1691
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The driver ignores the mount matrix described by the firmware, so the
orientation reported to userspace is wrong whenever the sensor is not
mounted axis-aligned with the display.

Read the matrix once the private data is allocated: try the ACPI "ROTM"
method first, fall back to the "mount-matrix" property (devicetree, or
_DSD on ACPI platforms), and expose the result through IIO_MOUNT_MATRIX().

Firmware shipped on the Phytium D3000M tablet describes the orientation in
_DSD "mount-matrix" instead of the pseudo standard ROTM method used on
other ACPI systems, so both forms are supported here.

Tested on that tablet, sensor mounted rotated 180 degrees about X: without
the patch in_accel_mount_matrix is absent, so iio-sensor-proxy falls back
to a udev/hwdb override; with it the matrix from _DSD is reported and the
orientation is correct.

Signed-off-by: He Xin <hexin@hexin.host>
---
The other accelerometer drivers that ignore the property are not part of
this change; they can follow once the generic handling in the IIO core is
settled.
---
 drivers/iio/accel/stk8ba50.c | 24 ++++++++++++++++++++++++
 1 file changed, 24 insertions(+)

diff --git a/drivers/iio/accel/stk8ba50.c b/drivers/iio/accel/stk8ba50.c
index 6c1e286c0a..69bbcc0478 100644
--- a/drivers/iio/accel/stk8ba50.c
+++ b/drivers/iio/accel/stk8ba50.c
@@ -102,10 +102,26 @@ struct stk8ba50_data {
 		s16 chans[3];
 		aligned_s64 timetamp;
 	} scan;
+	struct iio_mount_matrix orientation;
+};
+
+static const struct iio_mount_matrix *
+stk8ba50_get_mount_matrix(const struct iio_dev *indio_dev,
+			  const struct iio_chan_spec *chan)
+{
+	struct stk8ba50_data *data = iio_priv(indio_dev);
+
+	return &data->orientation;
+}
+
+static const struct iio_chan_spec_ext_info stk8ba50_ext_info[] = {
+	IIO_MOUNT_MATRIX(IIO_SHARED_BY_TYPE, stk8ba50_get_mount_matrix),
+	{ }
 };
 
 #define STK8BA50_ACCEL_CHANNEL(index, reg, axis) {			\
 	.type = IIO_ACCEL,						\
+	.ext_info = stk8ba50_ext_info,					\
 	.address = reg,							\
 	.modified = 1,							\
 	.channel2 = IIO_MOD_##axis,					\
@@ -386,6 +402,7 @@ static const struct iio_buffer_setup_ops stk8ba50_buffer_setup_ops = {
 
 static int stk8ba50_probe(struct i2c_client *client)
 {
+	struct device *dev = &client->dev;
 	int ret;
 	struct iio_dev *indio_dev;
 	struct stk8ba50_data *data;
@@ -395,6 +412,13 @@ static int stk8ba50_probe(struct i2c_client *client)
 		return -ENOMEM;
 
 	data = iio_priv(indio_dev);
+
+	if (!iio_read_acpi_mount_matrix(dev, &data->orientation, "ROTM")) {
+		ret = iio_read_mount_matrix(dev, &data->orientation);
+		if (ret)
+			return ret;
+	}
+
 	data->client = client;
 	i2c_set_clientdata(client, indio_dev);
 	mutex_init(&data->lock);

-- 
2.53.0

