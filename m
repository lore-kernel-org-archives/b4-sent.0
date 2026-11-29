From: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
Date: Sun, 29 Nov 2026 15:28:46 +0400
Subject: [PATCH v2] thermal/drivers/rzg2l: Release the TSU after the
 thermal zone is gone
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261129-s2p-d98-v2-1-a063d752cbe5@mbzuai.ac.ae>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/2WNyw6CMBBFf4XM2hKmPGJd+R+GRR+DjIlAWiAq6
 b9LcenyJOeeu0EgzxTgkm3gaeXA47CDPGVgez3cSbDbGWQhG0SpRJCTcOoskJzD0tS16izs9uS
 p49dRurU/Dot5kJ3TPBk9h3n07+NqxeT9V1cUKIytVNHUpW6K6vo0n0Vzrm2uCdoY4xeTO4zjs
 wAAAA==
X-Change-ID: 20261129-s2p-d98-1edd13b559fc
To: "Rafael J. Wysocki" <rafael@kernel.org>, 
 Daniel Lezcano <daniel.lezcano@kernel.org>, Zhang Rui <rui.zhang@intel.com>, 
 Lukasz Luba <lukasz.luba@arm.com>, Biju Das <biju.das.jz@bp.renesas.com>, 
 Lad Prabhakar <prabhakar.mahadev-lad.rj@bp.renesas.com>
Cc: linux-pm@vger.kernel.org, 
 Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1795951728; l=4006;
 i=arina.kharlamova@mbzuai.ac.ae; s=20261123; h=from:subject:message-id;
 bh=2ej1ESkfIYHC9STWqo5He/ZxvY0UFz5/Zlw1PLcL0hs=;
 b=ouxcJx5K2/pTlAnOOZ1lv+FoFlaHHgkthp4NmYfEQoaqJLWicd5nKsXwOVUkN9SRxT/dgb+rv
 lHOGP8aGZxIBoM51DEAlHNVdvqN+IkddKSD572wmAwXBkv25ZATriXJ
X-Developer-Key: i=arina.kharlamova@mbzuai.ac.ae; a=ed25519;
 pk=DzQWwMpUtJvSDuzprqvRdbrC72n4Sq8dW6cq3NRt2Mk=
X-Endpoint-Received: by B4 Relay for arina.kharlamova@mbzuai.ac.ae/20261123 with auth_id=1625
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The thermal zone is registered with devm_thermal_of_zone_register(),
but remove() asserts the TSU reset, drops the runtime PM reference and
disables runtime PM by hand. devres unregisters the zone only after
remove() has returned, so in that window the polling work or a sysfs
read can still call rzg2l_thermal_get_temp() and read TSU_SAD from a
block held in reset. The probe error path does the same after the zone
is registered.

Register the reset and runtime PM teardown as a devres action right
after they are set up, so it runs after the zone is unregistered, and
drop the manual calls from remove() and the error path.

Fixes: 673c68bd4839 ("thermal/drivers: Add TSU driver for RZ/G2L")
Signed-off-by: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
---
Found by checks derived from the spec2patch kernel API specifications,
with the help of an AI coding assistant (Claude); I reviewed the
analysis and the fix.
---
Changes in v2:
- Use dev_err_probe() for the two error messages in probe (Biju Das)
- Link to v1: https://patch.msgid.link/20261129-s2p-d98-v1-1-bc490653a604@mbzuai.ac.ae
---
 drivers/thermal/renesas/rzg2l_thermal.c | 35 +++++++++++++++------------------
 1 file changed, 16 insertions(+), 19 deletions(-)

diff --git a/drivers/thermal/renesas/rzg2l_thermal.c b/drivers/thermal/renesas/rzg2l_thermal.c
index 90e2ba378a4b..b83304bab05f 100644
--- a/drivers/thermal/renesas/rzg2l_thermal.c
+++ b/drivers/thermal/renesas/rzg2l_thermal.c
@@ -140,12 +140,12 @@ static int rzg2l_thermal_init(struct rzg2l_thermal_priv *priv)
 				  RZG2L_TSU_SS_TIMEOUT_US);
 }
 
-static void rzg2l_thermal_reset_assert_pm_disable_put(struct platform_device *pdev)
+static void rzg2l_thermal_reset_assert_pm_disable_put(void *data)
 {
-	struct rzg2l_thermal_priv *priv = dev_get_drvdata(&pdev->dev);
+	struct rzg2l_thermal_priv *priv = data;
 
-	pm_runtime_put(&pdev->dev);
-	pm_runtime_disable(&pdev->dev);
+	pm_runtime_put(priv->dev);
+	pm_runtime_disable(priv->dev);
 	reset_control_assert(priv->rstc);
 }
 
@@ -154,7 +154,6 @@ static void rzg2l_thermal_remove(struct platform_device *pdev)
 	struct rzg2l_thermal_priv *priv = dev_get_drvdata(&pdev->dev);
 
 	thermal_remove_hwmon_sysfs(priv->zone);
-	rzg2l_thermal_reset_assert_pm_disable_put(pdev);
 }
 
 static int rzg2l_thermal_probe(struct platform_device *pdev)
@@ -185,6 +184,12 @@ static int rzg2l_thermal_probe(struct platform_device *pdev)
 	pm_runtime_enable(dev);
 	pm_runtime_get_sync(dev);
 
+	ret = devm_add_action_or_reset(dev,
+				       rzg2l_thermal_reset_assert_pm_disable_put,
+				       priv);
+	if (ret)
+		return ret;
+
 	priv->calib0 = rzg2l_thermal_read(priv, OTPTSUTRIM_REG(0));
 	if (priv->calib0 & OTPTSUTRIM_EN_MASK)
 		priv->calib0 &= OTPTSUTRIM_MASK;
@@ -199,32 +204,24 @@ static int rzg2l_thermal_probe(struct platform_device *pdev)
 
 	platform_set_drvdata(pdev, priv);
 	ret = rzg2l_thermal_init(priv);
-	if (ret) {
-		dev_err(dev, "Failed to start TSU");
-		goto err;
-	}
+	if (ret)
+		return dev_err_probe(dev, ret, "Failed to start TSU\n");
 
 	zone = devm_thermal_of_zone_register(dev, 0, priv,
 					     &rzg2l_tz_of_ops);
-	if (IS_ERR(zone)) {
-		dev_err(dev, "Can't register thermal zone");
-		ret = PTR_ERR(zone);
-		goto err;
-	}
+	if (IS_ERR(zone))
+		return dev_err_probe(dev, PTR_ERR(zone),
+				     "Can't register thermal zone\n");
 
 	priv->zone = zone;
 	ret = thermal_add_hwmon_sysfs(priv->zone);
 	if (ret)
-		goto err;
+		return ret;
 
 	dev_dbg(dev, "TSU probed with %s calibration values",
 		rzg2l_thermal_read(priv, OTPTSUTRIM_REG(0)) ?  "hw" : "sw");
 
 	return 0;
-
-err:
-	rzg2l_thermal_reset_assert_pm_disable_put(pdev);
-	return ret;
 }
 
 static const struct of_device_id rzg2l_thermal_dt_ids[] = {

---
base-commit: 25faec9ce61c01fb45abf812a222c5b43c3cd5c5
change-id: 20261129-s2p-d98-1edd13b559fc

Best regards,
--  
Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>

