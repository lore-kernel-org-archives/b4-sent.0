From: He Xin <hexin@hexin.host>
Date: Tue, 08 Dec 2026 10:42:19 +0800
Subject: [PATCH] iio: accel: stk8ba50: support mount matrix
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261208-stk8ba50-mm-v1-1-ef47302f3c0c@hexin.host>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/6tWKk4tykwtVrJSqFYqSi3LLM7MzwNyDHUUlJIzE
 vPSU3UzU4B8JSMDIzNDIwNz3eKSbIukRFMD3dxcXRNDU7NUM8uUxNTkRCWgjoKi1LTMCrBp0bG
 1tQBoe2zcXQAAAA==
X-Change-ID: 20261207-stk8ba50-mm-4156e69daeca
To: linux-iio@vger.kernel.org
Cc: Jonathan Cameron <jic23@kernel.org>, 
 David Lechner <dlechner@baylibre.com>, 
 =?utf-8?q?Nuno_S=C3=A1?= <nuno.sa@analog.com>, 
 Andy Shevchenko <andy@kernel.org>, He Xin <hexin@hexin.host>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796697751; l=3040;
 i=hexin@hexin.host; s=20261130; h=from:subject:message-id;
 bh=OzcbaerPst5ksOCzxBfsvHigDh9DLQanWEJ/kLMstKU=;
 b=vBZPO3gc/M7DbyizoHVvlg4y0W8n9UNBjdAyGqonwvOyRxbdqeJmRDMCKeL70hXzBKidnf9lb
 QSKGkEi8p6+CygYs/fnrNcSiBD65qvRLG6lwBVdo0zwcOtZOvtOCS4F
X-Developer-Key: i=hexin@hexin.host; a=ed25519;
 pk=XShmjlZrsbSLtSY1GT4Ptl+4KQ/QVjE9VGdvbN87rFk=
X-Endpoint-Received: by B4 Relay for hexin@hexin.host/20261130 with auth_id=1691
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The driver ignores the mount matrix described by the firmware, so the
orientation reported to userspace is wrong whenever the sensor is not
mounted axis-aligned with the display.

Read the matrix once the private data is allocated: try the ACPI ROTM
method first, fall back to the "mount-matrix" property (devicetree, or
_DSD on ACPI platforms), and expose the result through
IIO_MOUNT_MATRIX().

This one is sent on its own because the firmware it is needed for is
unusual: it describes the orientation in _DSD "mount-matrix" rather than
implementing a ROTM method, and those tables are part of the board
firmware, so they cannot be corrected on units that already shipped.
The hardware is a Phytium D3000M tablet shipped in volume, with an
STK8BA53 accelerometer behind the STK8BA50 ACPI ID; it is the only
sensor on that platform that exposes the property.  Newer firmware will
carry a ROTM method, which the driver then uses without another change.

The other accelerometer drivers that ignore the property are not part of
this change; they can follow once the generic handling in the IIO core
is settled.

Tested on that tablet, sensor mounted rotated 180 degrees about X:
without the patch in_accel_mount_matrix is absent, so iio-sensor-proxy
falls back to a udev/hwdb override; with it the matrix from _DSD is
reported and the orientation is correct.

Signed-off-by: He Xin <hexin@hexin.host>
---
 drivers/iio/accel/stk8ba50.c | 23 +++++++++++++++++++++++
 1 file changed, 23 insertions(+)

diff --git a/drivers/iio/accel/stk8ba50.c b/drivers/iio/accel/stk8ba50.c
index 6c1e286c0a..f64ed8d3d6 100644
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
@@ -395,6 +411,13 @@ static int stk8ba50_probe(struct i2c_client *client)
 		return -ENOMEM;
 
 	data = iio_priv(indio_dev);
+
+	if (!iio_read_acpi_mount_matrix(&client->dev, &data->orientation, "ROTM")) {
+		ret = iio_read_mount_matrix(&client->dev, &data->orientation);
+		if (ret)
+			return ret;
+	}
+
 	data->client = client;
 	i2c_set_clientdata(client, indio_dev);
 	mutex_init(&data->lock);

---
base-commit: fe6ff8d5d675c01793b9f051d16055dd4aa75244
change-id: 20261207-stk8ba50-mm-4156e69daeca

Best regards,
-- 
He Xin <hexin@hexin.host>

