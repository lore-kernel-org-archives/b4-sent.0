From: Miao Tianzhong <3514767322@qq.com>
Date: Wed, 16 Dec 2026 16:01:02 +0800
Subject: [PATCH v2 3/3] hwmon: (ds1621) add device tree support
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261216-ds1621-v1-v2-3-1d1a96cfb392@qq.com>
References: <20261216-ds1621-v1-v2-0-1d1a96cfb392@qq.com>
In-Reply-To: <20261216-ds1621-v1-v2-0-1d1a96cfb392@qq.com>
To: Guenter Roeck <linux@roeck-us.net>
Cc: linux-hwmon@vger.kernel.org, devicetree@vger.kernel.org, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Miao Tianzhong <3514767322@qq.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797408062; l=2019;
 i=3514767322@qq.com; s=default; h=from:subject:message-id;
 bh=LtATccWPYuwyTgSK7oAp+sKdvQw5ESynkzPvwp17Fms=;
 b=BvnLK4fcs6Xu0/6KezuNNZorYnQVC1qW01IM5MkvAlRgM+XlyUhgG/ky82Q86ab2pQAACmSMm
 mA6pSUZfnkUCKT129u7AmzghpjxXdDhOuDJiXWNppJFjNGm2QlC6jnw
X-Developer-Key: i=3514767322@qq.com; a=ed25519;
 pk=VaXiL+9MRiErF9XrJB+1t1IDrfFIVne11twJP7ImNgY=
X-Endpoint-Received: by B4 Relay for 3514767322@qq.com/default with auth_id=1791
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add an of_match_table for the supported chips and derive the hwmon name
from the chip type, so that a device tree instantiation gets the same
name as the other instantiation methods.

Signed-off-by: Miao Tianzhong <3514767322@qq.com>
---
 drivers/hwmon/ds1621.c | 21 ++++++++++++++++++++-
 1 file changed, 20 insertions(+), 1 deletion(-)

diff --git a/drivers/hwmon/ds1621.c b/drivers/hwmon/ds1621.c
index a13b3e0acff1..73298764e085 100644
--- a/drivers/hwmon/ds1621.c
+++ b/drivers/hwmon/ds1621.c
@@ -34,6 +34,14 @@
 /* Supported devices */
 enum chips { ds1621, ds1625, ds1631, ds1721, ds1731 };
 
+static const char * const ds1621_names[] = {
+	[ds1621] = "ds1621",
+	[ds1625] = "ds1625",
+	[ds1631] = "ds1631",
+	[ds1721] = "ds1721",
+	[ds1731] = "ds1731",
+};
+
 /* Insmod parameters */
 static int polarity = -1;
 module_param(polarity, int, 0);
@@ -527,7 +535,7 @@ static int ds1621_probe(struct i2c_client *client)
 		return dev_err_probe(dev, err, "failed to initialize chip\n");
 
 	return PTR_ERR_OR_ZERO(devm_hwmon_device_register_with_info(dev,
-								   client->name,
+								   ds1621_names[data->kind],
 								   data,
 								   &ds1621_chip_info,
 								   NULL));
@@ -543,10 +551,21 @@ static const struct i2c_device_id ds1621_id[] = {
 };
 MODULE_DEVICE_TABLE(i2c, ds1621_id);
 
+static const struct of_device_id ds1621_of_match[] = {
+	{ .compatible = "dallas,ds1621", .data = (void *)ds1621 },
+	{ .compatible = "dallas,ds1625", .data = (void *)ds1625 },
+	{ .compatible = "dallas,ds1631", .data = (void *)ds1631 },
+	{ .compatible = "dallas,ds1721", .data = (void *)ds1721 },
+	{ .compatible = "dallas,ds1731", .data = (void *)ds1731 },
+	{ }
+};
+MODULE_DEVICE_TABLE(of, ds1621_of_match);
+
 /* This is the driver that will be inserted */
 static struct i2c_driver ds1621_driver = {
 	.driver = {
 		.name		= "ds1621",
+		.of_match_table	= ds1621_of_match,
 	},
 	.probe		= ds1621_probe,
 	.id_table	= ds1621_id,

-- 
2.56.1

