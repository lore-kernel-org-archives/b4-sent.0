From: Bruce Tsao <bruce.tsao@analog.com>
Date: Thu, 31 Dec 2026 22:45:42 +0800
Subject: [PATCH v3 6/9] iio: dac: ad5758: enable the supplies
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261231-ad5413-upstream-v3-6-cdb880ce3280@analog.com>
References: <20261231-ad5413-upstream-v3-0-cdb880ce3280@analog.com>
In-Reply-To: <20261231-ad5413-upstream-v3-0-cdb880ce3280@analog.com>
To: =?utf-8?q?Nuno_S=C3=A1?= <nuno.sa@analog.com>, 
 Michael Hennerich <Michael.Hennerich@analog.com>, 
 Jonathan Cameron <jic23@kernel.org>, David Lechner <dlechner@baylibre.com>, 
 Andy Shevchenko <andy@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Philipp Zabel <p.zabel@pengutronix.de>
Cc: linux@analog.com, linux-iio@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Bruce Tsao <bruce.tsao@analog.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798728353; l=2050;
 i=bruce.tsao@analog.com; s=20261017; h=from:subject:message-id;
 bh=VglHVGU5dg7mSnVhwUlGvPL2Dl8BUbWo9KMo4tLacFE=;
 b=N+HHy1YsEthdcCwqwtWaIPkJy1LMwPbXXobEz7aiXqsj1eyvDddqwu9k/v13nLT3em1hhDFFC
 Xm1DRpRYF0HDdWolh3r5UIj0kPZJXwziTubBd9/r9av0Pnds0hFFMv+
X-Developer-Key: i=bruce.tsao@analog.com; a=ed25519;
 pk=dT7qI1i91oYvnYmY2ljmdZ0ZQoCZIzrQ8hnsyjuBedg=
X-Endpoint-Received: by B4 Relay for bruce.tsao@analog.com/20261017 with auth_id=1215
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The AD5758 has four supply pins, AVDD1, AVDD2, AVSS and VLOGIC, which
the binding now describes. Get and enable them at probe, before the
first access to the device.

AVDD1, AVDD2 and VLOGIC are required by the binding. AVSS is optional
for a unipolar current output, where it may be tied to AGND, so a
missing AVSS supply is not an error.

On devicetree systems a required supply that is not described is
replaced by a dummy regulator, and a warning is printed.

Signed-off-by: Bruce Tsao <bruce.tsao@analog.com>
---
 drivers/iio/dac/ad5758.c | 20 ++++++++++++++++++++
 1 file changed, 20 insertions(+)

diff --git a/drivers/iio/dac/ad5758.c b/drivers/iio/dac/ad5758.c
index 1e5e41d87865..3658552ec800 100644
--- a/drivers/iio/dac/ad5758.c
+++ b/drivers/iio/dac/ad5758.c
@@ -12,6 +12,7 @@
 #include <linux/math64.h>
 #include <linux/module.h>
 #include <linux/property.h>
+#include <linux/regulator/consumer.h>
 #include <linux/spi/spi.h>
 #include <linux/unaligned.h>
 #include <linux/gpio/consumer.h>
@@ -865,6 +866,12 @@ static int ad5758_init(struct ad5758_state *st)
 				     AD5758_DAC_CONFIG_OUT_EN_MODE(1));
 }
 
+static const char * const ad5758_supply_names[] = {
+	"avdd1",
+	"avdd2",
+	"vlogic",
+};
+
 static int ad5758_probe(struct spi_device *spi)
 {
 	struct ad5758_state *st;
@@ -902,6 +909,19 @@ static int ad5758_probe(struct spi_device *spi)
 	else
 		indio_dev->channels = ad5758_current_ch;
 
+	ret = devm_regulator_bulk_get_enable(&spi->dev,
+					     ARRAY_SIZE(ad5758_supply_names),
+					     ad5758_supply_names);
+	if (ret)
+		return dev_err_probe(&spi->dev, ret,
+				     "Failed to enable supplies\n");
+
+	/* AVSS may be tied to AGND for a unipolar current output */
+	ret = devm_regulator_get_enable_optional(&spi->dev, "avss");
+	if (ret && ret != -ENODEV)
+		return dev_err_probe(&spi->dev, ret,
+				     "Failed to enable the AVSS supply\n");
+
 	ret = ad5758_init(st);
 	if (ret < 0) {
 		dev_err(&spi->dev, "AD5758 init failed\n");

-- 
2.53.0

