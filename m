From: Maoyi Xie <maoyixie.tju@gmail.com>
Date: Mon, 07 Dec 2026 17:26:07 +0800
Subject: [PATCH] iio: magnetometer: hmc5843: mask the rate code in
 hmc5843_read_raw()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261207-hmc5843-rate-mask-v1-1-2ec8385f3b78@gmail.com>
X-B4-Tracking: v=1; b=H4sIAK57FmsC/2WMQQ7CIBBFr9LM2kmAFku8inHB4ChoioapxqTp3
 Qu6dPl+3n8LCJfEAodugcLvJOmRK+hdByH6fGVM58pglNlro0aMU7Bu6LH4mXHyckfVW7aaRyL
 noP6ehS/p820eTz+WF904zC3UDPLCSMXnENv0n2wCrOsGkgHdmJ4AAAA=
X-Change-ID: 20261207-hmc5843-rate-mask-035e51e7bb88
To: Jonathan Cameron <jic23@kernel.org>
Cc: David Lechner <dlechner@baylibre.com>, linux-iio@vger.kernel.org, 
 Maoyi Xie <maoyixie.tju@gmail.com>, 
 Praveen Kakkolangara <praveen.kakkolangara@aumovio.com>, 
 Andy Shevchenko <andy@kernel.org>, 
 =?utf-8?q?Nuno_S=C3=A1?= <nuno.sa@analog.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796635566; l=2226;
 i=maoyixie.tju@gmail.com; s=20261205; h=from:subject:message-id;
 bh=xzbFLqGyjADAQMBlJO6DcobwzN16qKSJR7Rh5QinDTo=;
 b=2MnlVp9nS1EdxjsPxFQNgsMkdcUQVVNfgu6CJa9/CCJuM0ZE3jOQjwRBa93JnWv0aXRbIrWkv
 mx8roxWokUfD3OxsRtG5BbXXtoDjqXpB9KdorAwED7a1k4OFxPfjOb5
X-Developer-Key: i=maoyixie.tju@gmail.com; a=ed25519;
 pk=ydzJ0f1uQvj5L6EhJ06HNQgqdJc9AbK3VpVFt+TW8R8=
X-Endpoint-Received: by B4 Relay for maoyixie.tju@gmail.com/20261205 with auth_id=1755
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

hmc5843_read_raw() indexes regval_to_samp_freq[] with
HMC5843_CONFIG_REG_A >> HMC5843_RATE_OFFSET. Bits 7:5 of the register
are not masked off.

The HMC5883L and HMC5983 datasheets define bits 6:5 as the number of
averaged samples. Their initialization examples write 0x70, which
selects 8 averaged samples. On HMC5983 bit 7 enables the temperature
sensor. The driver does not reset the chip and only updates bits 4:0. If
any of bits 7:5 is set at probe, every read of
in_magn_sampling_frequency indexes past the end of the table (7 rows, or
8 for HMC5983).

Apply HMC5843_RATE_MASK as hmc5843_set_samp_freq() does. The variants
with 7 rows do not use rate code 7, so also check the result against the
table size and return -ERANGE.

Fixes: f326a5250611 ("staging:iio:hmc5843: Added regmap support")
Co-developed-by: Praveen Kakkolangara <praveen.kakkolangara@aumovio.com>
Signed-off-by: Praveen Kakkolangara <praveen.kakkolangara@aumovio.com>
Signed-off-by: Maoyi Xie <maoyixie.tju@gmail.com>
---
Found with a CodeQL-based static analysis tool that we are developing.
Reproduced in a userspace harness under ASan. Not tested on hardware.

I used an LLM to help write the harness and this patch.
---
 drivers/iio/magnetometer/hmc5843_core.c | 4 +++-
 1 file changed, 3 insertions(+), 1 deletion(-)

diff --git a/drivers/iio/magnetometer/hmc5843_core.c b/drivers/iio/magnetometer/hmc5843_core.c
index fc16ebd314f7..449f53eeb242 100644
--- a/drivers/iio/magnetometer/hmc5843_core.c
+++ b/drivers/iio/magnetometer/hmc5843_core.c
@@ -384,7 +384,9 @@ static int hmc5843_read_raw(struct iio_dev *indio_dev,
 		ret = regmap_read(data->regmap, HMC5843_CONFIG_REG_A, &rval);
 		if (ret < 0)
 			return ret;
-		rval >>= HMC5843_RATE_OFFSET;
+		rval = (rval & HMC5843_RATE_MASK) >> HMC5843_RATE_OFFSET;
+		if (rval >= data->variant->n_regval_to_samp_freq)
+			return -ERANGE;
 		*val = data->variant->regval_to_samp_freq[rval][0];
 		*val2 = data->variant->regval_to_samp_freq[rval][1];
 		return IIO_VAL_INT_PLUS_MICRO;

---
base-commit: fba506008a5b548ad2708bc2765a039cb00a47ab
change-id: 20261207-hmc5843-rate-mask-035e51e7bb88

Best regards,
-- 
Maoyi Xie <maoyixie.tju@gmail.com>

