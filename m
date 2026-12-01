From: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
Date: Tue, 01 Dec 2026 23:26:40 +0400
Subject: [PATCH] hwmon: (da9052) Tie the tsiref regulator to the hwmon
 device
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261201-s2p-lpr-hwmon-v1-1-c9dacf93eae1@mbzuai.ac.ae>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/6tWKk4tykwtVrJSqFYqSi3LLM7MzwNyDHUUlJIzE
 vPSU3UzU4B8JSMDIzNDIwND3WKjAt2cgiLdjPLc/DzdtCTjNAOTlMTERHNTJaCegqLUtMwKsHn
 RsRB+cWlSVmpyCcgQpdpaALcZVb1xAAAA
X-Change-ID: 20261201-s2p-lpr-hwmon-fb3f04daaa75
To: Support Opensource <support.opensource@diasemi.com>, 
 Guenter Roeck <linux@roeck-us.net>, Liam Girdwood <lgirdwood@gmail.com>, 
 Mark Brown <broonie@kernel.org>, David Lechner <dlechner@baylibre.com>, 
 Jonathan Cameron <jic23@kernel.org>
Cc: linux-hwmon@vger.kernel.org, linux-kernel@vger.kernel.org, 
 stable@vger.kernel.org, Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796153203; l=3185;
 i=arina.kharlamova@mbzuai.ac.ae; s=20261123; h=from:subject:message-id;
 bh=b1HxyKd4eBWdNyAEK9wLgp/41/lir4pmkJUEpmwPVws=;
 b=zpWRajRJFX4ZP7PWMbT9aLQAIWnB6c6PIgUvuo5HsegkNB/LW5+rMIwWc0X5sfsKubCNC8DQe
 9YkxIxrzjK8DEvArfwejrQaOn6uOOkoXXcGYewQfURjokQWBm/x9Y/t
X-Developer-Key: i=arina.kharlamova@mbzuai.ac.ae; a=ed25519;
 pk=DzQWwMpUtJvSDuzprqvRdbrC72n4Sq8dW6cq3NRt2Mk=
X-Endpoint-Received: by B4 Relay for arina.kharlamova@mbzuai.ac.ae/20261123 with auth_id=1625
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

da9052_hwmon_probe() calls devm_regulator_get_enable_read_voltage() on
the parent MFD device, because the tsiref supply is described in the
PMIC node. The reference and the enable then belong to the parent and
are not dropped when the probe fails later or when the hwmon driver is
unbound. Every new bind enables the regulator once more.

Look the regulator up on the parent, but enable it with the plain
calls and disable and put it from a devm action of the hwmon device.

Fixes: d72fd5228c9f ("hwmon: (da9052) Use devm_regulator_get_enable_read_voltage()")
Cc: stable@vger.kernel.org
Signed-off-by: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
---
The tsiref regulator stays enabled after unbind or a failed probe,
and every bind enables it once more.

I found this with spec2patch. I model-checked the probe and remove paths
of the driver with CBMC against formal specifications of the kernel APIs
it calls. The specifications are checked against the kernel source, and
some of them are proved in Rocq against a transcription of the kernel
code. I also checked lock usage separately. With the help of an AI
coding assistant (Claude); I reviewed the analysis and the fix.
Compile-tested only, not tested on hardware.
---
 drivers/hwmon/da9052-hwmon.c | 37 +++++++++++++++++++++++++++++++++++--
 1 file changed, 35 insertions(+), 2 deletions(-)

diff --git a/drivers/hwmon/da9052-hwmon.c b/drivers/hwmon/da9052-hwmon.c
index a795b71c54f6..428da8022695 100644
--- a/drivers/hwmon/da9052-hwmon.c
+++ b/drivers/hwmon/da9052-hwmon.c
@@ -391,6 +391,40 @@ static irqreturn_t da9052_tsi_datardy_irq(int irq, void *data)
 	return IRQ_HANDLED;
 }
 
+static void da9052_tsiref_disable(void *data)
+{
+	struct regulator *tsiref = data;
+
+	regulator_disable(tsiref);
+	regulator_put(tsiref);
+}
+
+/*
+ * The tsiref supply is a property of the parent node, so look it up there,
+ * but let this device own the reference and the enable.
+ */
+static int da9052_tsiref_enable_read_voltage(struct device *dev)
+{
+	struct regulator *tsiref;
+	int ret;
+
+	tsiref = regulator_get_optional(dev->parent, "tsiref");
+	if (IS_ERR(tsiref))
+		return PTR_ERR(tsiref);
+
+	ret = regulator_enable(tsiref);
+	if (ret) {
+		regulator_put(tsiref);
+		return ret;
+	}
+
+	ret = devm_add_action_or_reset(dev, da9052_tsiref_disable, tsiref);
+	if (ret)
+		return ret;
+
+	return regulator_get_voltage(tsiref);
+}
+
 static int da9052_hwmon_probe(struct platform_device *pdev)
 {
 	struct device *dev = &pdev->dev;
@@ -413,8 +447,7 @@ static int da9052_hwmon_probe(struct platform_device *pdev)
 		device_property_read_bool(pdev->dev.parent, "dlg,tsi-as-adc");
 
 	if (hwmon->tsi_as_adc) {
-		tsiref_uv = devm_regulator_get_enable_read_voltage(dev->parent,
-								   "tsiref");
+		tsiref_uv = da9052_tsiref_enable_read_voltage(dev);
 		if (tsiref_uv < 0)
 			return dev_err_probe(dev, tsiref_uv,
 					     "failed to get tsiref voltage\n");

---
base-commit: 32a9f95f4fd42a0b7c0b750597e68175948fd3d0
change-id: 20261201-s2p-lpr-hwmon-fb3f04daaa75

Best regards,
--  
Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>

