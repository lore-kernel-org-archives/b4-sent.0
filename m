From: Maoyi Xie <maoyixie.tju@gmail.com>
Date: Mon, 14 Dec 2026 14:44:01 +0800
Subject: [PATCH 1/8] iio: imu: bmi323: check the sensor type in
 bmi323_read_raw()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261214-iio-register-value-checks-v1-1-2b1df35ea10b@gmail.com>
References: <20261214-iio-register-value-checks-v1-0-2b1df35ea10b@gmail.com>
In-Reply-To: <20261214-iio-register-value-checks-v1-0-2b1df35ea10b@gmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797230640; l=2514;
 i=maoyixie.tju@gmail.com; s=20261205; h=from:subject:message-id;
 bh=GftMd7e7ulSh1PKAJEVGNcufe7bj0vttZO2nBKHnXvU=;
 b=J0V0KxbkGraMtQM+XjDJHfYCG35vBSRmsi77OVaaA/xQl1DoPs8mWed4UFoVANXiSjh8SV/K6
 Ob5MrAZqriBCxvPUs3B1i0FDw1MaTR+tuZXm++LmV1K6t8APBFMsb+Q
X-Developer-Key: i=maoyixie.tju@gmail.com; a=ed25519;
 pk=ydzJ0f1uQvj5L6EhJ06HNQgqdJc9AbK3VpVFt+TW8R8=
X-Endpoint-Received: by B4 Relay for maoyixie.tju@gmail.com/20261205 with auth_id=1755
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

bmi323_iio_to_sensor() returns -EINVAL for a channel type other than
IIO_ACCEL and IIO_ANGL_VEL. In the IIO_CHAN_INFO_SCALE case,
bmi323_read_raw() passes the result to bmi323_get_scale() without a
check, and bmi323_get_scale() uses it as an index into bmi323_hw[]. The
call sits under the IIO_ACCEL and IIO_ANGL_VEL cases of a switch on
chan->type, so the index is valid at run time.

Clang still compiles a path for the -EINVAL index. Since the commit
below added a check of scale_table_len, clang ends that path at the
out-of-bounds read of scale_table_len, and objtool reports an
unexpected end of section.

Check the result before use and return the error.

Fixes: 2eacc75d7040 ("iio: imu: bmi323: check the config fields used as table indices")
Reported-by: kernel test robot <lkp@intel.com>
Closes: https://lore.kernel.org/oe-kbuild-all/20261212053950.k0iqQdgu-lkp@intel.com/
Signed-off-by: Maoyi Xie <maoyixie.tju@gmail.com>
---
Reproduced with the robot's config and clang 18.1.8 for LoongArch. The
warning is gone with this patch. Not tested on hardware.

Denis Rastyogin's patch [1] checks the result of the same helper in
bmi323_read_avail(), bmi323_write_raw() and two other cases of
bmi323_read_raw(). This patch adds the check in the scale case, where
the warning comes from.

[1] https://lore.kernel.org/linux-iio/20260504111946.28315-1-gerben@altlinux.org/

I used an LLM to help with the reproduction and this patch.
---
 drivers/iio/imu/bmi323/bmi323_core.c | 9 ++++++---
 1 file changed, 6 insertions(+), 3 deletions(-)

diff --git a/drivers/iio/imu/bmi323/bmi323_core.c b/drivers/iio/imu/bmi323/bmi323_core.c
index 17f1d7e354aa..ad198da1874e 100644
--- a/drivers/iio/imu/bmi323/bmi323_core.c
+++ b/drivers/iio/imu/bmi323/bmi323_core.c
@@ -1757,6 +1757,7 @@ static int bmi323_read_raw(struct iio_dev *indio_dev,
 			   int *val2, long mask)
 {
 	struct bmi323_data *data = iio_priv(indio_dev);
+	int sensor;
 	int ret;
 
 	switch (mask) {
@@ -1783,10 +1784,12 @@ static int bmi323_read_raw(struct iio_dev *indio_dev,
 		switch (chan->type) {
 		case IIO_ACCEL:
 		case IIO_ANGL_VEL:
+			sensor = bmi323_iio_to_sensor(chan->type);
+			if (sensor < 0)
+				return sensor;
+
 			*val = 0;
-			return bmi323_get_scale(data,
-						bmi323_iio_to_sensor(chan->type),
-						val2);
+			return bmi323_get_scale(data, sensor, val2);
 		case IIO_TEMP:
 			*val = BMI323_TEMP_SCALE / MEGA;
 			*val2 = BMI323_TEMP_SCALE % MEGA;

-- 
2.34.1

