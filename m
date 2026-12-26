From: Ram Jhydell Balala <rjbalala.thefrontier@gmail.com>
Date: Sat, 26 Dec 2026 20:18:25 +0800
Subject: [PATCH] staging: iio: impedance-analyzer: ad5933: Fix CamelCase
 macro names
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261226-iio-ad5933-fix-camelcase-macros-v1-1-2f245a6a02c0@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/x3NUQrCMAwA0KuEfC9gMla1VxE/YpfNgFulARmM3
 V3Yu8DbMay5BWbYsdnPw+uKGbgDLG9dZyMfMQPKRRKLJHKvpONw73uafKOii32KhtGipdUgvV2
 N08DyMsYO8Nts8u0cHs/j+ANb9Pv5cQAAAA==
X-Change-ID: 20261226-iio-ad5933-fix-camelcase-macros-a87e16512be1
To: =?utf-8?q?Nuno_S=C3=A1?= <nuno.sa@analog.com>, 
 Michael Hennerich <Michael.Hennerich@analog.com>, 
 Jonathan Cameron <jic23@kernel.org>, David Lechner <dlechner@baylibre.com>, 
 Andy Shevchenko <andy@kernel.org>, 
 Greg Kroah-Hartman <gregkh@linuxfoundation.org>
Cc: linux@analog.com, linux-iio@vger.kernel.org, 
 linux-staging@lists.linux.dev, 
 Ram Jhydell Balala <rjbalala.thefrontier@gmail.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798287510; l=2275;
 i=rjbalala.thefrontier@gmail.com; s=20261226; h=from:subject:message-id;
 bh=3jNN4UvoLWQIQ6Z7zTPAaNKLXtIyMRd72hNsGVc6znU=;
 b=y+QMsZaPXejvu0pe3wnG7jYxWEfZ+mXBVU/ZjLKxBr/oxP5rAuYiOYGy0ta3eLUGkohuG0e1z
 EsTqPqzfO+TCHm511/LIVL68Tjr7hRg9JAwRZhyEOKQX/TIRGgQvw4O
X-Developer-Key: i=rjbalala.thefrontier@gmail.com; a=ed25519;
 pk=s3HXxlLBzG3qmaiRTitDiqOwxXR3yGnMA9nGlBePHxY=
X-Endpoint-Received: by B4 Relay for rjbalala.thefrontier@gmail.com/20261226 with auth_id=1996
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Rename macro definitions with CamelCase unit suffixes (Hz and mVpp)
to uppercase to follow the Linux kernel coding style and resolve a
checkpatch.pl check.

Signed-off-by: Ram Jhydell Balala <rjbalala.thefrontier@gmail.com>
---
 drivers/staging/iio/impedance-analyzer/ad5933.c | 16 ++++++++--------
 1 file changed, 8 insertions(+), 8 deletions(-)

diff --git a/drivers/staging/iio/impedance-analyzer/ad5933.c b/drivers/staging/iio/impedance-analyzer/ad5933.c
index 51d73c5ab9a1..e3b08046a919 100644
--- a/drivers/staging/iio/impedance-analyzer/ad5933.c
+++ b/drivers/staging/iio/impedance-analyzer/ad5933.c
@@ -45,10 +45,10 @@
 #define AD5933_CTRL_POWER_DOWN		(0xA << 4)
 #define AD5933_CTRL_STANDBY		(0xB << 4)
 
-#define AD5933_CTRL_RANGE_2000mVpp	(0x0 << 1)
-#define AD5933_CTRL_RANGE_200mVpp	(0x1 << 1)
-#define AD5933_CTRL_RANGE_400mVpp	(0x2 << 1)
-#define AD5933_CTRL_RANGE_1000mVpp	(0x3 << 1)
+#define AD5933_CTRL_RANGE_2000MVPP	(0x0 << 1)
+#define AD5933_CTRL_RANGE_200MVPP	(0x1 << 1)
+#define AD5933_CTRL_RANGE_400MVPP	(0x2 << 1)
+#define AD5933_CTRL_RANGE_1000MVPP	(0x3 << 1)
 #define AD5933_CTRL_RANGE(x)		((x) << 1)
 
 #define AD5933_CTRL_PGA_GAIN_1		(0x1 << 0)
@@ -70,8 +70,8 @@
 #define AD5933_I2C_ADDR_POINTER		0xB0
 
 /* Device Specs */
-#define AD5933_INT_OSC_FREQ_Hz		16776000
-#define AD5933_MAX_OUTPUT_FREQ_Hz	100000
+#define AD5933_INT_OSC_FREQ_HZ		16776000
+#define AD5933_MAX_OUTPUT_FREQ_HZ	100000
 #define AD5933_MAX_RETRIES		100
 
 #define AD5933_OUT_RANGE		1
@@ -304,7 +304,7 @@ static ssize_t ad5933_store_frequency(struct device *dev,
 	if (ret)
 		return ret;
 
-	if (val > AD5933_MAX_OUTPUT_FREQ_Hz)
+	if (val > AD5933_MAX_OUTPUT_FREQ_HZ)
 		return -EINVAL;
 
 	if (!iio_device_claim_direct(indio_dev))
@@ -693,7 +693,7 @@ static int ad5933_probe(struct i2c_client *client)
 		st->mclk_hz = ext_clk_hz;
 		st->ctrl_lb = AD5933_CTRL_EXT_SYSCLK;
 	} else {
-		st->mclk_hz = AD5933_INT_OSC_FREQ_Hz;
+		st->mclk_hz = AD5933_INT_OSC_FREQ_HZ;
 		st->ctrl_lb = AD5933_CTRL_INT_SYSCLK;
 	}
 

---
base-commit: d0ac0ed03397698072d7b3b146b75cef734b70f9
change-id: 20261226-iio-ad5933-fix-camelcase-macros-a87e16512be1

Best regards,
-- 
Ram Jhydell Balala <rjbalala.thefrontier@gmail.com>

