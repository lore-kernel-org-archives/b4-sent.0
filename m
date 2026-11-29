From: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
Date: Sun, 29 Nov 2026 11:31:09 +0400
Subject: [PATCH] thermal/drivers/amlogic: Disable the sensor after the zone
 is gone
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261129-s2p-d95-v1-1-3618c6d48854@mbzuai.ac.ae>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQ5AMBCF4avIrDXRSqV1FbEoHYwF0kEk0rsrl
 l/yv3cDYyBkqLMbAp7EtC4JMs+gn9wyoiCfDKpQlZTKClab8FYLaQc0pTFeuwpSvQUc6PqemvY
 3H92M/f7OIcYH1xYDhGsAAAA=
X-Change-ID: 20261129-s2p-d95-19fe8388d5a6
To: Guillaume La Roque <glaroque@baylibre.com>, 
 "Rafael J. Wysocki" <rafael@kernel.org>, 
 Daniel Lezcano <daniel.lezcano@kernel.org>, Zhang Rui <rui.zhang@intel.com>, 
 Lukasz Luba <lukasz.luba@arm.com>, Amit Kucheria <amit.kucheria@linaro.org>
Cc: linux-pm@vger.kernel.org, linux-amlogic@lists.infradead.org, 
 Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1795937469; l=2821;
 i=arina.kharlamova@mbzuai.ac.ae; s=20261123; h=from:subject:message-id;
 bh=ilu4f67cwd67PEIeQR4BuPXRB7qhgkfhzQEYZFGdePg=;
 b=ey6wm5E4NvGwrt17e9KTvvlYxKYN6aEIIrNzrhqMmETp1wP5xqlsVRJZqGUmdjqluP+jInTYt
 k2IBgqC/hSkDoNK6btSjMTAUmusmWxJZ+sJi3GUYCLwUsFMrbUMAJo1
X-Developer-Key: i=arina.kharlamova@mbzuai.ac.ae; a=ed25519;
 pk=DzQWwMpUtJvSDuzprqvRdbrC72n4Sq8dW6cq3NRt2Mk=
X-Endpoint-Received: by B4 Relay for arina.kharlamova@mbzuai.ac.ae/20261123 with auth_id=1625
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The thermal zone is registered with devm_thermal_of_zone_register(),
so it is unregistered only after amlogic_thermal_remove() has run. The
remove callback disables the sensor and its clocks, and until the
devres release a polling or sysfs temperature read accesses the sensor
registers with the clocks off.

Enable the sensor before the zone is registered and disable it from a
devm action, so that the zone is unregistered first. This also means
the first temperature read at registration sees an enabled sensor.

Fixes: 421eda108e6c ("thermal: amlogic: Add thermal driver to support G12 SoCs")
Signed-off-by: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
---
Found by checks derived from the spec2patch kernel API specifications,
with the help of an AI coding assistant (Claude); I reviewed the
analysis and the fix.
---
 drivers/thermal/amlogic_thermal.c | 25 ++++++++++++++-----------
 1 file changed, 14 insertions(+), 11 deletions(-)

diff --git a/drivers/thermal/amlogic_thermal.c b/drivers/thermal/amlogic_thermal.c
index 5f2565d02829..8971c5304e5d 100644
--- a/drivers/thermal/amlogic_thermal.c
+++ b/drivers/thermal/amlogic_thermal.c
@@ -160,6 +160,11 @@ static void amlogic_thermal_disable(struct amlogic_thermal *data)
 	clk_bulk_disable_unprepare(data->num_clks, data->clks);
 }
 
+static void amlogic_thermal_disable_action(void *data)
+{
+	amlogic_thermal_disable(data);
+}
+
 static int amlogic_thermal_get_temp(struct thermal_zone_device *tz, int *temp)
 {
 	unsigned int tval;
@@ -336,6 +341,14 @@ static int amlogic_thermal_probe(struct platform_device *pdev)
 	if (ret)
 		return ret;
 
+	ret = amlogic_thermal_enable(pdata);
+	if (ret)
+		return ret;
+
+	ret = devm_add_action_or_reset(dev, amlogic_thermal_disable_action, pdata);
+	if (ret)
+		return ret;
+
 	pdata->tzd = devm_thermal_of_zone_register(&pdev->dev,
 						   0,
 						   pdata,
@@ -348,16 +361,7 @@ static int amlogic_thermal_probe(struct platform_device *pdev)
 
 	devm_thermal_add_hwmon_sysfs(&pdev->dev, pdata->tzd);
 
-	ret = amlogic_thermal_enable(pdata);
-
-	return ret;
-}
-
-static void amlogic_thermal_remove(struct platform_device *pdev)
-{
-	struct amlogic_thermal *data = platform_get_drvdata(pdev);
-
-	amlogic_thermal_disable(data);
+	return 0;
 }
 
 static int amlogic_thermal_suspend(struct device *dev)
@@ -387,7 +391,6 @@ static struct platform_driver amlogic_thermal_driver = {
 		.of_match_table = of_amlogic_thermal_match,
 	},
 	.probe = amlogic_thermal_probe,
-	.remove = amlogic_thermal_remove,
 };
 
 module_platform_driver(amlogic_thermal_driver);

---
base-commit: 25faec9ce61c01fb45abf812a222c5b43c3cd5c5
change-id: 20261129-s2p-d95-19fe8388d5a6

Best regards,
--  
Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>

