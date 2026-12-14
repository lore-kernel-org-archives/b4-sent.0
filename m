From: Maoyi Xie <maoyixie.tju@gmail.com>
Date: Mon, 14 Dec 2026 14:44:07 +0800
Subject: [PATCH 7/8] iio: gyro: adxrs290: check the HPF index in
 adxrs290_read_raw()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261214-iio-register-value-checks-v1-7-2b1df35ea10b@gmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797230640; l=1361;
 i=maoyixie.tju@gmail.com; s=20261205; h=from:subject:message-id;
 bh=CDwGZcUavEAC5BEDaRs7tmoU7zH/H2pIkX22GKk0Lt4=;
 b=zgE+fSyc5PpB6ign6RbI2JfX0rV7++Et6vNHxFo2ooopzE1xAJM62HWytJzbo8cGmNSRtLzCm
 AHA3PHXaOpKBFJ5+yGLOQSiRdega/sFgVRgUWADa8uxzzgAacx1u+jy
X-Developer-Key: i=maoyixie.tju@gmail.com; a=ed25519;
 pk=ydzJ0f1uQvj5L6EhJ06HNQgqdJc9AbK3VpVFt+TW8R8=
X-Endpoint-Received: by B4 Relay for maoyixie.tju@gmail.com/20261205 with auth_id=1755
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

adxrs290_probe() caches the 4-bit HPF field of the FILTER register.
adxrs290_read_raw() uses it as an index into
adxrs290_hpf_3db_freq_hz_table[] without a check. The table has 11
rows, so codes 11 to 15 read past its end. The data sheet defines only
codes 0 to 10, and the driver selects no other code. So this needs a
chip or bus that returns a value it should not.

Check the index against the table size and return -ERANGE.

Signed-off-by: Maoyi Xie <maoyixie.tju@gmail.com>
---
Found with a CodeQL-based static analysis tool that we are developing.
Reproduced in a userspace harness under ASan and UBSan. Not tested on
hardware.

I used an LLM to help write the harness and this patch.
---
 drivers/iio/gyro/adxrs290.c | 3 +++
 1 file changed, 3 insertions(+)

diff --git a/drivers/iio/gyro/adxrs290.c b/drivers/iio/gyro/adxrs290.c
index 4e6977ece304..e1bba27760b5 100644
--- a/drivers/iio/gyro/adxrs290.c
+++ b/drivers/iio/gyro/adxrs290.c
@@ -333,6 +333,9 @@ static int adxrs290_read_raw(struct iio_dev *indio_dev,
 		switch (chan->type) {
 		case IIO_ANGL_VEL:
 			t = st->hpf_3db_freq_idx;
+			if (t >= ARRAY_SIZE(adxrs290_hpf_3db_freq_hz_table))
+				return -ERANGE;
+
 			*val = adxrs290_hpf_3db_freq_hz_table[t][0];
 			*val2 = adxrs290_hpf_3db_freq_hz_table[t][1];
 			return IIO_VAL_INT_PLUS_MICRO;

-- 
2.34.1

