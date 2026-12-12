From: Maoyi Xie <maoyixie.tju@gmail.com>
Date: Sat, 12 Dec 2026 16:31:20 +0800
Subject: [PATCH v2 1/2] iio: magnetometer: hmc5843: mask the rate code in
 hmc5843_read_raw()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261212-hmc5843-rate-mask-v2-1-bbe4785cff0a@gmail.com>
References: <20261212-hmc5843-rate-mask-v2-0-bbe4785cff0a@gmail.com>
In-Reply-To: <20261212-hmc5843-rate-mask-v2-0-bbe4785cff0a@gmail.com>
To: Jonathan Cameron <jic23@kernel.org>
Cc: Praveen Kakkolangara <praveen.kakkolangara@aumovio.com>, 
 =?utf-8?q?Nuno_S=C3=A1?= <nuno.sa@analog.com>, 
 Andy Shevchenko <andy@kernel.org>, David Lechner <dlechner@baylibre.com>, 
 linux-iio@vger.kernel.org, Maoyi Xie <maoyixie.tju@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797064279; l=2322;
 i=maoyixie.tju@gmail.com; s=20261205; h=from:subject:message-id;
 bh=FEbwvis59calk3ggpjuHJ2S1HNUWFo3PhQ8ukQTRI4c=;
 b=ImWergfBxgHZWCRHEIk26HZxXQ+3nH19vYvhs+q5vsfCsczfT0RWU+RId1CRDHsZmuyvRga1X
 /SuedhHdSO9Ccz5QaHrDrgY+U6WO7IiMdrs1e4yGmPwXNCrnA2xqVdg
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

v2: Use FIELD_GET() and include <linux/bitfield.h>.
---
 drivers/iio/magnetometer/hmc5843_core.c | 5 ++++-
 1 file changed, 4 insertions(+), 1 deletion(-)

diff --git a/drivers/iio/magnetometer/hmc5843_core.c b/drivers/iio/magnetometer/hmc5843_core.c
index fc16ebd314f7..f252272ad7f5 100644
--- a/drivers/iio/magnetometer/hmc5843_core.c
+++ b/drivers/iio/magnetometer/hmc5843_core.c
@@ -11,6 +11,7 @@
  * Split to multiple files by Josef Gajdusek <atx@atx.name> - 2014
  */
 
+#include <linux/bitfield.h>
 #include <linux/module.h>
 #include <linux/regmap.h>
 #include <linux/iio/iio.h>
@@ -384,7 +385,9 @@ static int hmc5843_read_raw(struct iio_dev *indio_dev,
 		ret = regmap_read(data->regmap, HMC5843_CONFIG_REG_A, &rval);
 		if (ret < 0)
 			return ret;
-		rval >>= HMC5843_RATE_OFFSET;
+		rval = FIELD_GET(HMC5843_RATE_MASK, rval);
+		if (rval >= data->variant->n_regval_to_samp_freq)
+			return -ERANGE;
 		*val = data->variant->regval_to_samp_freq[rval][0];
 		*val2 = data->variant->regval_to_samp_freq[rval][1];
 		return IIO_VAL_INT_PLUS_MICRO;

-- 
2.34.1

