From: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
Date: Tue, 01 Dec 2026 02:57:02 +0400
Subject: [PATCH] thermal/drivers/stm32: Turn the sensor off after the zone
 is unregistered
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261201-s2p-d100-v1-1-de2b3253b738@mbzuai.ac.ae>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQqAIBCF4avErBMcicCuEi3KxpoWJk5FEN09q
 +UH/3sXCCUmgaa4INHBwmvIwLIAN/dhIsVjNhhtakRjlZioRtRa+dr3A9rKWUeQ85jI8/ldtd1
 v2YeF3Pbu4b4fTtwj5GwAAAA=
X-Change-ID: 20261129-s2p-d100-f6fab194c9ce
To: "Rafael J. Wysocki" <rafael@kernel.org>, 
 Daniel Lezcano <daniel.lezcano@kernel.org>, Zhang Rui <rui.zhang@intel.com>, 
 Lukasz Luba <lukasz.luba@arm.com>, 
 Maxime Coquelin <mcoquelin.stm32@gmail.com>, 
 Alexandre Torgue <alexandre.torgue@foss.st.com>, 
 David HERNANDEZ SANCHEZ <david.hernandezsanchez@st.com>, 
 Eduardo Valentin <edubezval@gmail.com>
Cc: linux-pm@vger.kernel.org, linux-stm32@st-md-mailman.stormreply.com, 
 linux-arm-kernel@lists.infradead.org, 
 Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796079424; l=2269;
 i=arina.kharlamova@mbzuai.ac.ae; s=20261123; h=from:subject:message-id;
 bh=UUarzhKlXxo8Kzl5/CwVwG5hKVosZgMdllj+jQDohpE=;
 b=DrGDqfeVmtBOdn5uEJfvJlE3r/yZW2xx7+lsOgVsR0b/0jqcTZSh8jaWISOiWnqHdpR6Ohc/T
 y//BPCIstiFDtdP6aG6ZUjqsqcHnnquCLKBRyNKUs1+hOf5XcBBvyB4
X-Developer-Key: i=arina.kharlamova@mbzuai.ac.ae; a=ed25519;
 pk=DzQWwMpUtJvSDuzprqvRdbrC72n4Sq8dW6cq3NRt2Mk=
X-Endpoint-Received: by B4 Relay for arina.kharlamova@mbzuai.ac.ae/20261123 with auth_id=1625
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

remove() calls stm_thermal_sensor_off(), which powers the sensor down
and disables its clock. The threaded interrupt requested with
devm_request_threaded_irq() is only freed by devres after remove()
returns. If it runs in that window, stm_thermal_irq_handler() reads and
writes the DTS registers with the clock off and enables the sensor
interrupts again.

Also, when probe fails after the sensor was powered on, nothing turns
it off.

Register the power off as a devres action before the zone and the
interrupt, so it runs after both are released, and drop the call from
remove().

Fixes: 1d6931556073 ("thermal: add stm32 thermal driver")
Signed-off-by: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
---
Found by checks derived from the spec2patch kernel API specifications,
with the help of an AI coding assistant (Claude); I reviewed the
analysis and the fix.
---
 drivers/thermal/st/stm_thermal.c | 11 ++++++++++-
 1 file changed, 10 insertions(+), 1 deletion(-)

diff --git a/drivers/thermal/st/stm_thermal.c b/drivers/thermal/st/stm_thermal.c
index 46d1db8618e9..77e048e006cb 100644
--- a/drivers/thermal/st/stm_thermal.c
+++ b/drivers/thermal/st/stm_thermal.c
@@ -413,6 +413,11 @@ static int stm_thermal_sensor_off(struct stm_thermal_sensor *sensor)
 	return 0;
 }
 
+static void stm_thermal_sensor_off_action(void *data)
+{
+	stm_thermal_sensor_off(data);
+}
+
 static int stm_thermal_prepare(struct stm_thermal_sensor *sensor)
 {
 	int ret;
@@ -529,6 +534,11 @@ static int stm_thermal_probe(struct platform_device *pdev)
 		return ret;
 	}
 
+	ret = devm_add_action_or_reset(&pdev->dev,
+				       stm_thermal_sensor_off_action, sensor);
+	if (ret)
+		return ret;
+
 	sensor->th_dev = devm_thermal_of_zone_register(&pdev->dev, 0,
 						       sensor,
 						       &stm_tz_ops);
@@ -568,7 +578,6 @@ static void stm_thermal_remove(struct platform_device *pdev)
 {
 	struct stm_thermal_sensor *sensor = platform_get_drvdata(pdev);
 
-	stm_thermal_sensor_off(sensor);
 	thermal_remove_hwmon_sysfs(sensor->th_dev);
 }
 

---
base-commit: 25faec9ce61c01fb45abf812a222c5b43c3cd5c5
change-id: 20261129-s2p-d100-f6fab194c9ce

Best regards,
--  
Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>

