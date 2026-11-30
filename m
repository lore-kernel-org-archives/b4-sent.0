From: He Xin <hexin@hexin.host>
Subject: [PATCH v2 00/18] iio: accel: add mount matrix support to 18
 accelerometer drivers
Date: Mon, 30 Nov 2026 14:29:29 +0800
Message-Id: <20261130-work-v2-0-9eccecc71702@hexin.host>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/6tWKk4tykwtVrJSqFYqSi3LLM7MzwNyjHQUlJIzE
 vPSU3UzU4B8JSMDIzNDQ2MD3fL8omzdxCSDFEuz1GQzQ5NUJaDSgqLUtMwKsDHRsbW1AE+JPfd
 WAAAA
X-Change-ID: 20261130-work-ab0d96ec614e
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796020192; l=4460;
 i=hexin@hexin.host; s=20261130; h=from:subject:message-id;
 bh=18K405pR/z2mJ7T4pXHVfrEeE+/kEuX7KkJjKtsfnmM=;
 b=0s6WuTGTjphuadC/bJB7zLTvtK8oZkgzFgoESjUL4ORpmWoOMKltWKSxqQOKmeOm5k8fINPr7
 Xvt2EmDR89ABuuD6pA/c6evyz2TfhAKtud63VkjOF+WORBBeMm6VzvH
X-Developer-Key: i=hexin@hexin.host; a=ed25519;
 pk=XShmjlZrsbSLtSY1GT4Ptl+4KQ/QVjE9VGdvbN87rFk=
X-Endpoint-Received: by B4 Relay for hexin@hexin.host/20261130 with auth_id=1691
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

These drivers ignore the "mount-matrix" property that other accelerometer
drivers already honour, so userspace gets raw sensor axes on any board
whose sensor is not mounted axis-aligned with the display.  A udev/hwdb
override does not cover it either: it keys off the sensor modalias and
DMI, which do not tell such boards apart.

Each patch is mechanical and independent: store the matrix in the driver's
private data, add an IIO_MOUNT_MATRIX() ext_info entry to the accelerometer
channels, and read the property once in probe.

One behaviour change: a board whose firmware describes a matrix with the
wrong number of entries now fails to probe with -EINVAL instead of being
ignored, which is what the drivers that already support the property do.

Not converted here, because the change would not have the same shape:
adis16201, adis16209 and sca3000 list their channels as array literals,
adxl313_core and fxls8962af-core keep the probe in the bus wrappers, and
mma9551/mma9553 differ in both.  hid-sensor-accel-3d, ssp_accel_sensor and
cros_ec_accel_legacy take the orientation from the HID/SSP/EC side rather
than from a firmware property.

Changes in v2:
 - move stk8ba50 to patch 1
 - place the mount matrix before the __aligned(IIO_DMA_MINALIGN) members in
   adxl345, adxl355, adxl367, adxl380, bma220, bmi088 and sca3300, so the
   DMA buffers keep their own cacheline
 - add the missing blank line after the mount matrix read in probe
 - add the @orientation kernel-doc entry for msa311 and sca3300
 - shorten the stk8ba50 test note to the behaviour observed on the device
 - v1 lost its threading because the sending MTA rewrote Message-IDs while
   leaving References untouched; v2 is posted as a new series

Build tested with allmodconfig: drivers/iio/accel, 71 objects, no warnings;
checkpatch.pl is silent in default and in --strict mode.  Only stk8ba50 was
tested on hardware; the other 17 are compile tested.

Link: https://lore.kernel.org/linux-iio/5F08289E852625FC+20261127030810.3150676-1-hexin@hexin.host/
Signed-off-by: He Xin <hexin@hexin.host>
---
He Xin (18):
      iio: accel: stk8ba50: support mount matrix
      iio: accel: adxl345_core: support mount matrix
      iio: accel: adxl355_core: support mount matrix
      iio: accel: adxl367: support mount matrix
      iio: accel: adxl372: support mount matrix
      iio: accel: adxl380: support mount matrix
      iio: accel: bma220_core: support mount matrix
      iio: accel: bmi088-accel-core: support mount matrix
      iio: accel: da280: support mount matrix
      iio: accel: da311: support mount matrix
      iio: accel: dmard06: support mount matrix
      iio: accel: dmard09: support mount matrix
      iio: accel: dmard10: support mount matrix
      iio: accel: mma7455_core: support mount matrix
      iio: accel: msa311: support mount matrix
      iio: accel: mxc6255: support mount matrix
      iio: accel: sca3300: support mount matrix
      iio: accel: stk8312: support mount matrix

 drivers/iio/accel/adxl345_core.c      | 21 +++++++++++++++++++++
 drivers/iio/accel/adxl355_core.c      | 21 +++++++++++++++++++++
 drivers/iio/accel/adxl367.c           | 21 +++++++++++++++++++++
 drivers/iio/accel/adxl372.c           | 25 +++++++++++++++++++++++++
 drivers/iio/accel/adxl380.c           | 20 ++++++++++++++++++++
 drivers/iio/accel/bma220_core.c       | 25 +++++++++++++++++++++++++
 drivers/iio/accel/bmi088-accel-core.c | 21 +++++++++++++++++++++
 drivers/iio/accel/da280.c             | 25 +++++++++++++++++++++++++
 drivers/iio/accel/da311.c             | 25 +++++++++++++++++++++++++
 drivers/iio/accel/dmard06.c           | 25 +++++++++++++++++++++++++
 drivers/iio/accel/dmard09.c           | 21 +++++++++++++++++++++
 drivers/iio/accel/dmard10.c           | 25 +++++++++++++++++++++++++
 drivers/iio/accel/mma7455_core.c      | 21 +++++++++++++++++++++
 drivers/iio/accel/msa311.c            | 22 ++++++++++++++++++++++
 drivers/iio/accel/mxc6255.c           | 21 +++++++++++++++++++++
 drivers/iio/accel/sca3300.c           | 26 ++++++++++++++++++++++++++
 drivers/iio/accel/stk8312.c           | 25 +++++++++++++++++++++++++
 drivers/iio/accel/stk8ba50.c          | 21 +++++++++++++++++++++
 18 files changed, 411 insertions(+)
---
base-commit: fe6ff8d5d675c01793b9f051d16055dd4aa75244
change-id: 20261130-work-ab0d96ec614e

Best regards,
-- 
He Xin <hexin@hexin.host>

