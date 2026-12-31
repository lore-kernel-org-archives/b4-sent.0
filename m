From: Bruce Tsao <bruce.tsao@analog.com>
Date: Thu, 31 Dec 2026 22:45:41 +0800
Subject: [PATCH v3 5/9] iio: dac: ad5758: add has_dcdc and has_crc to
 chip_info
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261231-ad5413-upstream-v3-5-cdb880ce3280@analog.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798728353; l=2914;
 i=bruce.tsao@analog.com; s=20261017; h=from:subject:message-id;
 bh=7rv0u8hjY6VT45bz5axsvNRS2XQCqKiuQtI8pUbz8P4=;
 b=Bhc5OxjVChee4NF6k2o/yV1kwqE2BIrylWYairok2kRNu2HExwwy1CYd+Jfv4QIppgagHKoKH
 cdqdzrbKmPVCOv+1d6hTdx6jMO7vq4DwdGdN06+xXhKyCD+pG0sDylp
X-Developer-Key: i=bruce.tsao@analog.com; a=ed25519;
 pk=dT7qI1i91oYvnYmY2ljmdZ0ZQoCZIzrQ8hnsyjuBedg=
X-Endpoint-Received: by B4 Relay for bruce.tsao@analog.com/20261017 with auth_id=1215
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add two flags to the chip_info for features in which the devices of
the family differ: whether the device has a dc-to-dc converter and
whether the SPI frames carry a CRC. The AD5758 has the converter and
does not use the CRC, so its behaviour does not change.

This prepares for adding the AD5413, which has no dc-to-dc converter
and keeps the CRC enabled.

No functional change intended.

Signed-off-by: Bruce Tsao <bruce.tsao@analog.com>
---
 drivers/iio/dac/ad5758.c | 40 ++++++++++++++++++++++++++--------------
 1 file changed, 26 insertions(+), 14 deletions(-)

diff --git a/drivers/iio/dac/ad5758.c b/drivers/iio/dac/ad5758.c
index f75cd1f06752..1e5e41d87865 100644
--- a/drivers/iio/dac/ad5758.c
+++ b/drivers/iio/dac/ad5758.c
@@ -96,10 +96,14 @@
  * struct ad5758_chip_info - chip specific information
  * @name:		device name
  * @realbits:		DAC resolution in bits
+ * @has_dcdc:		the device has a dc-to-dc converter
+ * @has_crc:		the SPI frames carry a CRC
  */
 struct ad5758_chip_info {
 	const char *name;
 	u8 realbits;
+	bool has_dcdc;
+	bool has_crc;
 };
 
 struct ad5758_range {
@@ -794,9 +798,11 @@ static int ad5758_init(struct ad5758_state *st)
 		return PTR_ERR(st->gpio_reset);
 
 	/* Disable CRC checks */
-	ret = ad5758_crc_disable(st);
-	if (ret < 0)
-		return ret;
+	if (!st->chip->has_crc) {
+		ret = ad5758_crc_disable(st);
+		if (ret < 0)
+			return ret;
+	}
 
 	/* Perform a reset */
 	ret = ad5758_reset(st);
@@ -804,9 +810,11 @@ static int ad5758_init(struct ad5758_state *st)
 		return ret;
 
 	/* Disable CRC checks */
-	ret = ad5758_crc_disable(st);
-	if (ret < 0)
-		return ret;
+	if (!st->chip->has_crc) {
+		ret = ad5758_crc_disable(st);
+		if (ret < 0)
+			return ret;
+	}
 
 	/* Perform a calibration memory refresh */
 	ret = ad5758_calib_mem_refresh(st);
@@ -822,15 +830,17 @@ static int ad5758_init(struct ad5758_state *st)
 	if (ret < 0)
 		return ret;
 
-	/* Set the dc-to-dc current limit */
-	ret = ad5758_set_dc_dc_ilim(st, st->dc_dc_ilim);
-	if (ret < 0)
-		return ret;
+	if (st->chip->has_dcdc) {
+		/* Set the dc-to-dc current limit */
+		ret = ad5758_set_dc_dc_ilim(st, st->dc_dc_ilim);
+		if (ret < 0)
+			return ret;
 
-	/* Configure the dc-to-dc controller mode */
-	ret = ad5758_set_dc_dc_conv_mode(st, st->dc_dc_mode);
-	if (ret < 0)
-		return ret;
+		/* Configure the dc-to-dc controller mode */
+		ret = ad5758_set_dc_dc_conv_mode(st, st->dc_dc_mode);
+		if (ret < 0)
+			return ret;
+	}
 
 	/* Configure the output range */
 	ret = ad5758_set_out_range(st, st->out_range.reg);
@@ -904,6 +914,8 @@ static int ad5758_probe(struct spi_device *spi)
 static const struct ad5758_chip_info ad5758_chip_info = {
 	.name = "ad5758",
 	.realbits = 16,
+	.has_dcdc = true,
+	.has_crc = false,
 };
 
 static const struct spi_device_id ad5758_id[] = {

-- 
2.53.0

