From: Miao Tianzhong <3514767322@qq.com>
Date: Thu, 17 Dec 2026 23:11:16 +0800
Subject: [PATCH v3 6/6] hwmon: (ds1621) add device tree support
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261217-ds1621-v1-v3-6-f56f685d27f4@qq.com>
References: <20261217-ds1621-v1-v3-0-f56f685d27f4@qq.com>
In-Reply-To: <20261217-ds1621-v1-v3-0-f56f685d27f4@qq.com>
To: Guenter Roeck <linux@roeck-us.net>
Cc: linux-hwmon@vger.kernel.org, devicetree@vger.kernel.org, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Miao Tianzhong <3514767322@qq.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797520272; l=2130;
 i=3514767322@qq.com; s=default; h=from:subject:message-id;
 bh=8NZJEPH1/fGVLisn7Bx41ADeG40J4WEq7ngTuMTjd3Y=;
 b=XEArIaJBeir9uyVOHVXlJB3SUkDcR4eRR+n8fo90FxODd5Yaojwn+O6XECUbv24ScQbIDUWbo
 CZPJRezO707AU/r7rT0bE+QS0Kh24GmV2E+Flu19OSRup7/mwIIpyGb
X-Developer-Key: i=3514767322@qq.com; a=ed25519;
 pk=VaXiL+9MRiErF9XrJB+1t1IDrfFIVne11twJP7ImNgY=
X-Endpoint-Received: by B4 Relay for 3514767322@qq.com/default with auth_id=1791
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add an of_match_table for the supported chips and use the chip type as
the hwmon name, matching the other instantiation methods.

Signed-off-by: Miao Tianzhong <3514767322@qq.com>
---
 drivers/hwmon/ds1621.c | 22 +++++++++++++++++++++-
 1 file changed, 21 insertions(+), 1 deletion(-)

diff --git a/drivers/hwmon/ds1621.c b/drivers/hwmon/ds1621.c
index cc706d5825ad..1b2998283903 100644
--- a/drivers/hwmon/ds1621.c
+++ b/drivers/hwmon/ds1621.c
@@ -27,12 +27,21 @@
 #include <linux/i2c.h>
 #include <linux/init.h>
 #include <linux/kernel.h>
+#include <linux/of.h>
 #include <linux/regmap.h>
 #include <linux/slab.h>
 
 /* Supported devices */
 enum chips { ds1621 = 1, ds1625, ds1631, ds1721, ds1731 };
 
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
@@ -530,7 +539,7 @@ static int ds1621_probe(struct i2c_client *client)
 		return dev_err_probe(dev, err, "failed to initialize chip\n");
 
 	return PTR_ERR_OR_ZERO(devm_hwmon_device_register_with_info(dev,
-								   client->name,
+								   ds1621_names[data->kind],
 								   data,
 								   &ds1621_chip_info,
 								   NULL));
@@ -546,10 +555,21 @@ static const struct i2c_device_id ds1621_id[] = {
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

