From: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
Date: Tue, 01 Dec 2026 02:56:54 +0400
Subject: [PATCH] thermal/drivers/broadcom: Unmap PVTMON after the zone is
 gone
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261201-s2p-d96-v1-1-1237c7eeb3e7@mbzuai.ac.ae>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQqAIBCF4avErBNSRLKrRIvSqaaFiVMRRHfPa
 vnB/94FjImQoSkuSHgQ0xoyZFmAm/swoSCfDapSRkplBasovDXCmXrUvbTOo4Zcx4Qjnd9T2/3
 mfVjQbe8c7vsBjp6aFmsAAAA=
X-Change-ID: 20261129-s2p-d96-c68f4a19cde4
To: "Rafael J. Wysocki" <rafael@kernel.org>, 
 Daniel Lezcano <daniel.lezcano@kernel.org>, Zhang Rui <rui.zhang@intel.com>, 
 Lukasz Luba <lukasz.luba@arm.com>, 
 =?utf-8?q?Rafa=C5=82_Mi=C5=82ecki?= <rafal@milecki.pl>, 
 Jon Mason <jon.mason@broadcom.com>, Eduardo Valentin <edubezval@gmail.com>
Cc: linux-pm@vger.kernel.org, 
 Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796079416; l=2604;
 i=arina.kharlamova@mbzuai.ac.ae; s=20261123; h=from:subject:message-id;
 bh=q+OMi9CMmthcbwiC3jEvVNWGPrY4hewOBrUWpjsxbV8=;
 b=/8hzJzMNgr4Zs4oy1URqqaLzX9+/iT7f6xZgg96Z0XoPQlKg6h8fLqzX58fGFIFJxSwOq7DKS
 8vlwRDZB5KIBzN4C2QjjB0ejp6eUParVEH9JiLN8OUlJY4cPdrtCQbr
X-Developer-Key: i=arina.kharlamova@mbzuai.ac.ae; a=ed25519;
 pk=DzQWwMpUtJvSDuzprqvRdbrC72n4Sq8dW6cq3NRt2Mk=
X-Endpoint-Received: by B4 Relay for arina.kharlamova@mbzuai.ac.ae/20261123 with auth_id=1625
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The thermal zone is registered with devm_thermal_of_zone_register(),
so it is unregistered only after ns_thermal_remove() has unmapped the
PVTMON registers. Until then a polling or sysfs temperature read calls
ns_thermal_get_temp(), which reads the unmapped address.

Unmap the registers from a devm action registered before the zone, and
drop the remove callback.

Fixes: a94cb7eeecc4 ("thermal: broadcom: add Northstar thermal driver")
Signed-off-by: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
---
Found by checks derived from the spec2patch kernel API specifications,
with the help of an AI coding assistant (Claude); I reviewed the
analysis and the fix.
---
 drivers/thermal/broadcom/ns-thermal.c | 25 ++++++++++++-------------
 1 file changed, 12 insertions(+), 13 deletions(-)

diff --git a/drivers/thermal/broadcom/ns-thermal.c b/drivers/thermal/broadcom/ns-thermal.c
index 8b5b32f749ee..b18b67e14eab 100644
--- a/drivers/thermal/broadcom/ns-thermal.c
+++ b/drivers/thermal/broadcom/ns-thermal.c
@@ -42,36 +42,36 @@ static const struct thermal_zone_device_ops ns_thermal_ops = {
 	.get_temp = ns_thermal_get_temp,
 };
 
+static void ns_thermal_iounmap(void *data)
+{
+	iounmap((void __force __iomem *)data);
+}
+
 static int ns_thermal_probe(struct platform_device *pdev)
 {
 	struct device *dev = &pdev->dev;
 	struct thermal_zone_device *tz;
 	void __iomem *pvtmon;
+	int ret;
 
 	pvtmon = of_iomap(dev_of_node(dev), 0);
 	if (WARN_ON(!pvtmon))
 		return -ENOENT;
 
+	ret = devm_add_action_or_reset(dev, ns_thermal_iounmap,
+				       (void __force *)pvtmon);
+	if (ret)
+		return ret;
+
 	tz = devm_thermal_of_zone_register(dev, 0,
 					   pvtmon,
 					   &ns_thermal_ops);
-	if (IS_ERR(tz)) {
-		iounmap(pvtmon);
+	if (IS_ERR(tz))
 		return PTR_ERR(tz);
-	}
-
-	platform_set_drvdata(pdev, pvtmon);
 
 	return 0;
 }
 
-static void ns_thermal_remove(struct platform_device *pdev)
-{
-	void __iomem *pvtmon = platform_get_drvdata(pdev);
-
-	iounmap(pvtmon);
-}
-
 static const struct of_device_id ns_thermal_of_match[] = {
 	{ .compatible = "brcm,ns-thermal", },
 	{},
@@ -80,7 +80,6 @@ MODULE_DEVICE_TABLE(of, ns_thermal_of_match);
 
 static struct platform_driver ns_thermal_driver = {
 	.probe		= ns_thermal_probe,
-	.remove		= ns_thermal_remove,
 	.driver = {
 		.name = "ns-thermal",
 		.of_match_table = ns_thermal_of_match,

---
base-commit: 25faec9ce61c01fb45abf812a222c5b43c3cd5c5
change-id: 20261129-s2p-d96-c68f4a19cde4

Best regards,
--  
Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>

