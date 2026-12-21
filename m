From: Fabio Forni <development@redaril.me>
Date: Mon, 21 Dec 2026 22:30:54 +0100
Subject: [PATCH v3 2/2] iio: afe: iio-rescale: Add platform IDs
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261221-iio_rescale_platform_ids-v3-2-e4e6dc9f15b3@redaril.me>
References: <20261221-iio_rescale_platform_ids-v3-0-e4e6dc9f15b3@redaril.me>
In-Reply-To: <20261221-iio_rescale_platform_ids-v3-0-e4e6dc9f15b3@redaril.me>
To: Greg Kroah-Hartman <gregkh@linuxfoundation.org>, 
 "Rafael J. Wysocki" <rafael@kernel.org>, Danilo Krummrich <dakr@kernel.org>, 
 Johan Hovold <johan@kernel.org>, Peter Rosin <peda@lysator.liu.se>, 
 Jonathan Cameron <jic23@kernel.org>, David Lechner <dlechner@baylibre.com>, 
 =?utf-8?q?Nuno_S=C3=A1?= <nuno.sa@analog.com>, 
 Andy Shevchenko <andy@kernel.org>
Cc: driver-core@lists.linux.dev, linux-kernel@vger.kernel.org, 
 linux-iio@vger.kernel.org, Fabio Forni <development@redaril.me>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=openpgp-sha256; l=2332;
 i=development@redaril.me; h=from:subject:message-id;
 bh=CbmEmix+uF54asQCldw2KdbmchdNCEL2AmB1lJL7Yd4=;
 b=owGbwMvMwCXWeKho1tqFWemMp9WSGLI1Z00Im3K1UERtoWJLvOy7NzecJp+8tObuqQye2W1pa
 R7Odw8c7ihlYRDjYpAVU2T572S0qdvMxOhWv0QtzBxWJpAhDFycAjCRp08Z/vDNFDjh5Bsha3eK
 K6jqPdOR5afL51f4MVUvfvuI4+AD7gqG/wGed1UEW/V21714ue52pImOraug2c95GwI5/z28ZrF
 OgRcA
X-Developer-Key: i=development@redaril.me; a=openpgp;
 fpr=FF4232B28B363432DA8F187D81C2729AADA16A67
X-Endpoint-Received: by B4 Relay for development@redaril.me/default with auth_id=1033
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When a rescaler is dynamically instantiated and configured with swnode,
device_get_match_data() will always set rescale->cfg to NULL, because
device_get_match_data() is unimplemented for software nodes.

Define a platform_device_id table (a replica of the of_device_id table)
and call the platform_get_match_data() helper, to deal with both
swnode-based and non-swnode-based instantiation methods.

Signed-off-by: Fabio Forni <development@redaril.me>
---
 drivers/iio/afe/iio-rescale.c | 30 +++++++++++++++++++++++++++++-
 1 file changed, 29 insertions(+), 1 deletion(-)

diff --git a/drivers/iio/afe/iio-rescale.c b/drivers/iio/afe/iio-rescale.c
index c01292a15a29..733df20d1176 100644
--- a/drivers/iio/afe/iio-rescale.c
+++ b/drivers/iio/afe/iio-rescale.c
@@ -518,6 +518,30 @@ static const struct of_device_id rescale_match[] = {
 };
 MODULE_DEVICE_TABLE(of, rescale_match);
 
+static const struct platform_device_id rescale_platform_ids[] = {
+	{
+		.name = "current-sense-amplifier",
+		.driver_data = (kernel_ulong_t)&rescale_cfg[CURRENT_SENSE_AMPLIFIER]
+	},
+	{	.name = "current-sense-shunt",
+		.driver_data = (kernel_ulong_t)&rescale_cfg[CURRENT_SENSE_SHUNT]
+	},
+	{
+		.name = "voltage-divider",
+		.driver_data = (kernel_ulong_t)&rescale_cfg[VOLTAGE_DIVIDER]
+	},
+	{
+		.name = "temperature-sense-rtd",
+		.driver_data = (kernel_ulong_t)&rescale_cfg[TEMP_SENSE_RTD]
+	},
+	{
+		.name = "temperature-transducer",
+		.driver_data = (kernel_ulong_t)&rescale_cfg[TEMP_TRANSDUCER]
+	},
+	{ }
+};
+MODULE_DEVICE_TABLE(platform, rescale_platform_ids);
+
 static int rescale_probe(struct platform_device *pdev)
 {
 	struct device *dev = &pdev->dev;
@@ -548,7 +572,10 @@ static int rescale_probe(struct platform_device *pdev)
 
 	rescale = iio_priv(indio_dev);
 
-	rescale->cfg = device_get_match_data(dev);
+	rescale->cfg = platform_get_match_data(pdev);
+	if (!rescale->cfg)
+		return dev_err_probe(dev, -ENODATA, "configuration was not set");
+
 	rescale->numerator = 1;
 	rescale->denominator = 1;
 	rescale->offset = 0;
@@ -603,6 +630,7 @@ static struct platform_driver rescale_driver = {
 		.name = "iio-rescale",
 		.of_match_table = rescale_match,
 	},
+	.id_table = rescale_platform_ids,
 };
 module_platform_driver(rescale_driver);
 

-- 
2.56.1

