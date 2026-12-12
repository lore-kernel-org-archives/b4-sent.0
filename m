From: Maoyi Xie <maoyixie.tju@gmail.com>
Date: Sat, 12 Dec 2026 16:31:21 +0800
Subject: [PATCH v2 2/2] iio: magnetometer: hmc5843: use FIELD_GET() and
 FIELD_PREP()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261212-hmc5843-rate-mask-v2-2-bbe4785cff0a@gmail.com>
References: <20261212-hmc5843-rate-mask-v2-0-bbe4785cff0a@gmail.com>
In-Reply-To: <20261212-hmc5843-rate-mask-v2-0-bbe4785cff0a@gmail.com>
To: Jonathan Cameron <jic23@kernel.org>
Cc: Praveen Kakkolangara <praveen.kakkolangara@aumovio.com>, 
 =?utf-8?q?Nuno_S=C3=A1?= <nuno.sa@analog.com>, 
 Andy Shevchenko <andy@kernel.org>, David Lechner <dlechner@baylibre.com>, 
 linux-iio@vger.kernel.org, Maoyi Xie <maoyixie.tju@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797064279; l=2604;
 i=maoyixie.tju@gmail.com; s=20261205; h=from:subject:message-id;
 bh=esLkZCgo4yM7of26NFsN7zwZbd2t87yRm4WfZ4LE1XI=;
 b=KtWR5YhiPDnfF1OgWIT5fX5WWPBD+5kZGkWZyoEkt8VvEoUp+yxb/wpYPIqNNZAVmw3iJzhFl
 mw2y/vjzyJTC/ZDBwWLdqWr+BLDdhRN3K0ihH0q76mi/fS4/w1OGcr3
X-Developer-Key: i=maoyixie.tju@gmail.com; a=ed25519;
 pk=ydzJ0f1uQvj5L6EhJ06HNQgqdJc9AbK3VpVFt+TW8R8=
X-Endpoint-Received: by B4 Relay for maoyixie.tju@gmail.com/20261205 with auth_id=1755
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Use FIELD_GET() and FIELD_PREP() with the existing masks in place of
the open-coded shifts. Drop the two offset macros, which are then
unused.

No functional change intended.

Suggested-by: Jonathan Cameron <jic23@kernel.org>
Co-developed-by: Praveen Kakkolangara <praveen.kakkolangara@aumovio.com>
Signed-off-by: Praveen Kakkolangara <praveen.kakkolangara@aumovio.com>
Signed-off-by: Maoyi Xie <maoyixie.tju@gmail.com>
---
A userspace harness gives the same results as before this patch for
every 8-bit register value and every rate or range code. Not tested on
hardware.

I used an LLM to help write the harness and this patch.

v2: New patch.
---
 drivers/iio/magnetometer/hmc5843_core.c | 8 +++-----
 1 file changed, 3 insertions(+), 5 deletions(-)

diff --git a/drivers/iio/magnetometer/hmc5843_core.c b/drivers/iio/magnetometer/hmc5843_core.c
index f252272ad7f5..ffefc2654cbe 100644
--- a/drivers/iio/magnetometer/hmc5843_core.c
+++ b/drivers/iio/magnetometer/hmc5843_core.c
@@ -28,7 +28,6 @@
  * Beware: HMC5843 and HMC5883 have different recommended sensor field
  * ranges; default corresponds to +-1.0 Ga and +-1.3 Ga, respectively
  */
-#define HMC5843_RANGE_GAIN_OFFSET		0x05
 #define HMC5843_RANGE_GAIN_DEFAULT		0x01
 #define HMC5843_RANGE_GAIN_MASK		0xe0
 
@@ -47,7 +46,6 @@
  * HMC5843: Minimum data output rate
  * HMC5883: Typical data output rate
  */
-#define HMC5843_RATE_OFFSET			0x02
 #define HMC5843_RATE_DEFAULT			0x04
 #define HMC5843_RATE_MASK		0x1c
 
@@ -294,7 +292,7 @@ static int hmc5843_set_samp_freq(struct hmc5843_data *data, u8 rate)
 	mutex_lock(&data->lock);
 	ret = regmap_update_bits(data->regmap, HMC5843_CONFIG_REG_A,
 				 HMC5843_RATE_MASK,
-				 rate << HMC5843_RATE_OFFSET);
+				 FIELD_PREP(HMC5843_RATE_MASK, rate));
 	mutex_unlock(&data->lock);
 
 	return ret;
@@ -320,7 +318,7 @@ static int hmc5843_set_range_gain(struct hmc5843_data *data, u8 range)
 	mutex_lock(&data->lock);
 	ret = regmap_update_bits(data->regmap, HMC5843_CONFIG_REG_B,
 				 HMC5843_RANGE_GAIN_MASK,
-				 range << HMC5843_RANGE_GAIN_OFFSET);
+				 FIELD_PREP(HMC5843_RANGE_GAIN_MASK, range));
 	mutex_unlock(&data->lock);
 
 	return ret;
@@ -377,7 +375,7 @@ static int hmc5843_read_raw(struct iio_dev *indio_dev,
 		ret = regmap_read(data->regmap, HMC5843_CONFIG_REG_B, &rval);
 		if (ret < 0)
 			return ret;
-		rval >>= HMC5843_RANGE_GAIN_OFFSET;
+		rval = FIELD_GET(HMC5843_RANGE_GAIN_MASK, rval);
 		*val = 0;
 		*val2 = data->variant->regval_to_nanoscale[rval];
 		return IIO_VAL_INT_PLUS_NANO;

-- 
2.34.1

