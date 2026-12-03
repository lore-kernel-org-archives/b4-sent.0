From: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
Date: Thu, 03 Dec 2026 15:13:30 +0400
Subject: [PATCH v2] hwmon: (da9052) Tie the tsiref regulator to the hwmon
 device
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261203-s2p-lpr-hwmon-v2-1-8d808e44d20e@mbzuai.ac.ae>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/3WNyw6CMBBFf4XM2iG0+Aiu/A/DYihTGSOPtIAP0
 n+X4trlSc49dwHPTtjDOVnA8Sxe+m4FvUvANNTdGKVeGXSmj0pnCr0e8DE4bJ5t36GtcpvtayI
 6HWDdDI6tvLbetfyxn6o7mzFGotGIH3v33g5nFb1/7VmhQlPUZGyRM7G6tNVnIknJpMRQhhC+N
 3aC+b8AAAA=
X-Change-ID: 20261201-s2p-lpr-hwmon-fb3f04daaa75
To: Support Opensource <support.opensource@diasemi.com>, 
 Guenter Roeck <linux@roeck-us.net>, Liam Girdwood <lgirdwood@gmail.com>, 
 Mark Brown <broonie@kernel.org>, David Lechner <dlechner@baylibre.com>, 
 Jonathan Cameron <jic23@kernel.org>
Cc: linux-hwmon@vger.kernel.org, linux-kernel@vger.kernel.org, 
 stable@vger.kernel.org, Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796296517; l=3835;
 i=arina.kharlamova@mbzuai.ac.ae; s=20261123; h=from:subject:message-id;
 bh=wIKeW4rDVEvDlt6TMOfuwZb66zMri7E3syMvbEogvDw=;
 b=wXIrWwb8OSNqKvkNcN+bs2ybGQ1yNT4rAh+LMbMHcn1Y6pkieeATm5qKiViZAE1Ju8FtKEuLg
 18K6AqTtmQ7CYOwFJLigRykaKJpCtMTc9yGb73EJFJmIoPAMZH3Qm1u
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
Reviewed-by: David Lechner <dlechner@baylibre.com>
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
Changes in v2:
- Explain in a comment why regulator_get_optional() is used (David Lechner).
- Rename the helper to da9052_tsiref_get_enable_read_voltage() (David Lechner).
- Add Reviewed-by from David Lechner.
- Link to v1: https://patch.msgid.link/20261201-s2p-lpr-hwmon-v1-1-c9dacf93eae1@mbzuai.ac.ae
---
 drivers/hwmon/da9052-hwmon.c | 44 ++++++++++++++++++++++++++++++++++++++++++--
 1 file changed, 42 insertions(+), 2 deletions(-)

diff --git a/drivers/hwmon/da9052-hwmon.c b/drivers/hwmon/da9052-hwmon.c
index a795b71c54f6..58131398b166 100644
--- a/drivers/hwmon/da9052-hwmon.c
+++ b/drivers/hwmon/da9052-hwmon.c
@@ -391,6 +391,47 @@ static irqreturn_t da9052_tsi_datardy_irq(int irq, void *data)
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
+static int da9052_tsiref_get_enable_read_voltage(struct device *dev)
+{
+	struct regulator *tsiref;
+	int ret;
+
+	/*
+	 * The supply is not optional. As in
+	 * devm_regulator_get_enable_read_voltage(), use
+	 * regulator_get_optional() to fail with -ENODEV here instead of
+	 * getting a dummy regulator and failing later with -EINVAL in
+	 * regulator_get_voltage().
+	 */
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
@@ -413,8 +454,7 @@ static int da9052_hwmon_probe(struct platform_device *pdev)
 		device_property_read_bool(pdev->dev.parent, "dlg,tsi-as-adc");
 
 	if (hwmon->tsi_as_adc) {
-		tsiref_uv = devm_regulator_get_enable_read_voltage(dev->parent,
-								   "tsiref");
+		tsiref_uv = da9052_tsiref_get_enable_read_voltage(dev);
 		if (tsiref_uv < 0)
 			return dev_err_probe(dev, tsiref_uv,
 					     "failed to get tsiref voltage\n");

---
base-commit: c4ec4861692504bfac647bad458fef66a150d3ab
change-id: 20261201-s2p-lpr-hwmon-fb3f04daaa75

Best regards,
--  
Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>

