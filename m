From: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
Date: Tue, 01 Dec 2026 23:27:02 +0400
Subject: [PATCH] iio: gyro: fxas21002c: Get the regulators from the sensor
 device
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261201-s2p-lpr-iio-v1-1-dd9309a0c65d@mbzuai.ac.ae>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/6tWKk4tykwtVrJSqFYqSi3LLM7MzwNyDHUUlJIzE
 vPSU3UzU4B8JSMDIzNDIwND3WKjAt2cgiLdzMx83UTTRHNzC4tky8Q0cyWgjoKi1LTMCrBp0bE
 QfnFpUlZqcgnICKXaWgAt38tKbwAAAA==
X-Change-ID: 20261201-s2p-lpr-iio-a5a7788c9af7
To: Jonathan Cameron <jic23@kernel.org>, 
 David Lechner <dlechner@baylibre.com>, 
 =?utf-8?q?Nuno_S=C3=A1?= <nuno.sa@analog.com>, 
 Andy Shevchenko <andy@kernel.org>
Cc: Rui Miguel Silva <rui.silva@linaro.org>, linux-iio@vger.kernel.org, 
 stable@vger.kernel.org, Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796153223; l=2173;
 i=arina.kharlamova@mbzuai.ac.ae; s=20261123; h=from:subject:message-id;
 bh=LpkPQBUeDO+D8i8kLdIy0poJiSFdmKi/uYb27Ugl8jk=;
 b=tlqtTTnE9Hd5nlIUH3pxOVHwMS6mz15FQYnHyKn9yf+LLaX91D3KpujOeXms6EnLToN3eD43g
 psxjBrW7WO2CnIyWJeh67HMFB8Aor/53eHeKMRni/QNFyPTytV9ppMf
X-Developer-Key: i=arina.kharlamova@mbzuai.ac.ae; a=ed25519;
 pk=DzQWwMpUtJvSDuzprqvRdbrC72n4Sq8dW6cq3NRt2Mk=
X-Endpoint-Received: by B4 Relay for arina.kharlamova@mbzuai.ac.ae/20261123 with auth_id=1625
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

fxas21002c_regulators_get() passes dev->parent to
devm_regulator_get(). dev is the I2C client or SPI device, so its
parent is the bus adapter or controller. The vdd-supply and
vddio-supply properties of the sensor node are never used, and the
regulator references are added to the bus device. They are not
dropped when the sensor driver is unbound or its probe fails, so each
probe adds two more.

Pass the sensor device.

Fixes: a0701b6263ae ("iio: gyro: add core driver for fxas21002c")
Cc: stable@vger.kernel.org
Signed-off-by: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
---
The supplies are looked up on the bus device, so the sensor's own
supply properties are ignored and references leak on every probe.

I found this with spec2patch. I model-checked the probe and remove paths
of the driver with CBMC against formal specifications of the kernel APIs
it calls. The specifications are checked against the kernel source, and
some of them are proved in Rocq against a transcription of the kernel
code. I also checked lock usage separately. With the help of an AI
coding assistant (Claude); I reviewed the analysis and the fix.
Compile-tested only, not tested on hardware.
---
 drivers/iio/gyro/fxas21002c_core.c | 4 ++--
 1 file changed, 2 insertions(+), 2 deletions(-)

diff --git a/drivers/iio/gyro/fxas21002c_core.c b/drivers/iio/gyro/fxas21002c_core.c
index a88670207cec..aa12783579c1 100644
--- a/drivers/iio/gyro/fxas21002c_core.c
+++ b/drivers/iio/gyro/fxas21002c_core.c
@@ -912,11 +912,11 @@ static int fxas21002c_regulators_get(struct fxas21002c_data *data)
 {
 	struct device *dev = regmap_get_device(data->regmap);
 
-	data->vdd = devm_regulator_get(dev->parent, "vdd");
+	data->vdd = devm_regulator_get(dev, "vdd");
 	if (IS_ERR(data->vdd))
 		return PTR_ERR(data->vdd);
 
-	data->vddio = devm_regulator_get(dev->parent, "vddio");
+	data->vddio = devm_regulator_get(dev, "vddio");
 
 	return PTR_ERR_OR_ZERO(data->vddio);
 }

---
base-commit: 23c47e17ad8c18057f17be2a5beeccde9b5ca112
change-id: 20261201-s2p-lpr-iio-a5a7788c9af7

Best regards,
--  
Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>

