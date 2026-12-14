From: Maoyi Xie <maoyixie.tju@gmail.com>
Subject: [PATCH 0/8] iio: two fixes and more checks of register values
Date: Mon, 14 Dec 2026 14:44:00 +0800
Message-Id: <20261214-iio-register-value-checks-v1-0-2b1df35ea10b@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIADCQH2sC/3WMQQrCMBBFr1Jm7YCJIsWriItkOmlGpZWZthRK7
 26ia5fv8/7bwFiFDa7NBsqLmIxDAXdogHIYekbpCoM/+ovzzqPIiMq92MSKS3jNjJSZnoYUuti
 G5NtzOkH5v5WTrN/27f5jm+ODaarBasRgjFHDQLlO/9NVhH3/AK6/7leuAAAA
X-Change-ID: 20261212-iio-register-value-checks-cadb8af284f3
To: Jonathan Cameron <jic23@kernel.org>
Cc: =?utf-8?q?Nuno_S=C3=A1?= <nuno.sa@analog.com>, 
 Andy Shevchenko <andy@kernel.org>, Denis Rastyogin <gerben@altlinux.org>, 
 Nishant Malpani <nish.malpani25@gmail.com>, 
 David Lechner <dlechner@baylibre.com>, 
 Michael Hennerich <Michael.Hennerich@analog.com>, 
 Crt Mori <cmo@melexis.com>, Antoniu Miclaus <antoniu.miclaus@analog.com>, 
 Jagath Jog J <jagathjog1996@gmail.com>, Maoyi Xie <maoyixie.tju@gmail.com>, 
 Marcelo Schmitt <marcelo.schmitt@analog.com>, 
 Marek Vasut <marek.vasut@mailbox.org>, 
 Jean-Baptiste Maneyrol <jean-baptiste.maneyrol@tdk.com>, linux@analog.com, 
 linux-iio@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797230640; l=1784;
 i=maoyixie.tju@gmail.com; s=20261205; h=from:subject:message-id;
 bh=Bq8corXzAKgt6RYSp+/0KOsrR9YT+wzzIhL6ytFaO3E=;
 b=pqkmxQDoJe19cm5R0DQogV3WF1VTuLm2FhdtCnNyW1m4r8dgQZlDtJFdr63BS8z8pUv8y+X+O
 IdD4P2Jy4HZBVKGVNFbu12ku+mrgDU7YC4v9U6T1GXpsKF/h1Co5/2k
X-Developer-Key: i=maoyixie.tju@gmail.com; a=ed25519;
 pk=ydzJ0f1uQvj5L6EhJ06HNQgqdJc9AbK3VpVFt+TW8R8=
X-Endpoint-Received: by B4 Relay for maoyixie.tju@gmail.com/20261205 with auth_id=1755
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Patches 1 and 2 are fixes. Patch 1 fixes the objtool warning that the
kernel test robot reported for the bmi323 patch of [1]. Patch 2 fixes
the IIR code that mlx90614 writes for the MLX90615. Each can be applied
on its own.

The other patches add the same kind of hardening check as the two
earlier series [1] [2].

[1] https://lore.kernel.org/linux-iio/20261123135554.2983499-1-maoyixie.tju@gmail.com/
[2] https://lore.kernel.org/linux-iio/20261130122853.2473023-1-maoyixie.tju@gmail.com/

---
Maoyi Xie (8):
      iio: imu: bmi323: check the sensor type in bmi323_read_raw()
      iio: temperature: mlx90614: fix the IIR code written on the MLX90615
      iio: temperature: mlx90614: check the IIR code in mlx90614_read_raw()
      iio: accel: adxl372: check the FIFO count in adxl372_trigger_handler()
      iio: imu: inv_icm42600: clamp the FIFO count to the buffer size
      iio: imu: adis16475: check FILT_CTRL in adis16475_get_filter()
      iio: gyro: adxrs290: check the HPF index in adxrs290_read_raw()
      iio: magnetometer: yamaha-yas530: handle unknown YAS530 versions

 drivers/iio/accel/adxl372.c                        | 4 ++++
 drivers/iio/gyro/adxrs290.c                        | 3 +++
 drivers/iio/imu/adis16475.c                        | 7 +++++--
 drivers/iio/imu/bmi323/bmi323_core.c               | 9 ++++++---
 drivers/iio/imu/inv_icm42600/inv_icm42600_buffer.c | 3 ++-
 drivers/iio/magnetometer/yamaha-yas530.c           | 6 ++++++
 drivers/iio/temperature/mlx90614.c                 | 8 +++++---
 7 files changed, 31 insertions(+), 9 deletions(-)
---
base-commit: d0ac0ed03397698072d7b3b146b75cef734b70f9
change-id: 20261212-iio-register-value-checks-cadb8af284f3

Best regards,
-- 
Maoyi Xie <maoyixie.tju@gmail.com>

