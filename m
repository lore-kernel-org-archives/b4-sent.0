From: Peter Favrholdt <linux@how.dk>
Date: Sun, 27 Dec 2026 16:21:20 +0100
Subject: [PATCH 4/6] platform/lenovo: wmi-other: Expose read-only fan RPM
 on Yoga Pro 9 15N1X11
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261227-lenovo-arm64-83sr-v1-4-8e873b6646fc@how.dk>
References: <20261227-lenovo-arm64-83sr-v1-0-8e873b6646fc@how.dk>
In-Reply-To: <20261227-lenovo-arm64-83sr-v1-0-8e873b6646fc@how.dk>
To: Sergio Melas <sergiomelas@gmail.com>, 
 Guenter Roeck <linux@roeck-us.net>, Jonathan Corbet <corbet@lwn.net>, 
 Shuah Khan <skhan@linuxfoundation.org>, 
 Randy Dunlap <rdunlap@infradead.org>, 
 Mark Pearson <mpearson-lenovo@squebb.ca>, 
 "Derek J. Clark" <derekjohn.clark@gmail.com>, Rong Zhang <i@rong.moe>, 
 Hans de Goede <hansg@kernel.org>, 
 =?utf-8?q?Ilpo_J=C3=A4rvinen?= <ilpo.jarvinen@linux.intel.com>, 
 Ike Panhc <ikepanhc@gmail.com>, 
 Henrique de Moraes Holschuh <hmh@hmh.eng.br>, 
 Jackie Dong <xy-jackie@139.com>, Dave Carey <carvsdriver@gmail.com>
Cc: linux-hwmon@vger.kernel.org, linux-doc@vger.kernel.org, 
 linux-kernel@vger.kernel.org, platform-driver-x86@vger.kernel.org, 
 ibm-acpi-devel@lists.sourceforge.net, Peter Favrholdt <linux@how.dk>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798384877; l=3224;
 i=linux@how.dk; s=20261224; h=from:subject:message-id;
 bh=AWnvfYmGhTHLZJcUkBypDzeQG1FtS9wMmS5gHhZWcE0=;
 b=wKQ/zTfvjhIKrHdQyAU7sEa9txrVV1ghYp2vOaFN0KcMxYKDK4yULamHU5UN7geApvLjpRoTA
 IkA5OP9AuxmBMAUbT5ZHfaEDHaoWx2lanhEqEWc/CZVxCwzC1OT2Faz
X-Developer-Key: i=linux@how.dk; a=ed25519;
 pk=cbkfs6tFdODedO7bUx/BY9J8nSjRKU9ajNzIcwblsC8=
X-Endpoint-Received: by B4 Relay for linux@how.dk/20261224 with auth_id=1987
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The Lenovo Yoga Pro 9 15N1X11 (83SR) omits the LENOVO_FAN_TEST_DATA WMI
block (min_rpm/max_rpm) while accurately populating only its two
physical fans (fan1 and fan2) in capdata00.

Add an 83SR entry to a DMI quirk table that enables read-only fan RPM
reporting without requiring the global expose_all_fans module parameter
or affecting models that rely on LENOVO_FAN_TEST_DATA to filter
unpopulated fan slots.

Signed-off-by: Peter Favrholdt <linux@how.dk>
---
 drivers/platform/lenovo/wmi-other.c | 27 ++++++++++++++++++++++-----
 1 file changed, 22 insertions(+), 5 deletions(-)

diff --git a/drivers/platform/lenovo/wmi-other.c b/drivers/platform/lenovo/wmi-other.c
index 498be0a103..21ddecb929 100644
--- a/drivers/platform/lenovo/wmi-other.c
+++ b/drivers/platform/lenovo/wmi-other.c
@@ -32,6 +32,7 @@
 #include <linux/component.h>
 #include <linux/container_of.h>
 #include <linux/device.h>
+#include <linux/dmi.h>
 #include <linux/export.h>
 #include <linux/firmware_attributes.h>
 #include <linux/gfp_types.h>
@@ -231,6 +232,17 @@ MODULE_PARM_DESC(expose_all_fans,
 	"This option skips some capability checks and solely relies on per-channel ones "
 	"to expose fan attributes. Use with caution.");
 
+static const struct dmi_system_id lwmi_om_expose_all_fans_dmi_table[] = {
+	{
+		/* Lenovo Yoga Pro 9 15N1X11 */
+		.matches = {
+			DMI_MATCH(DMI_SYS_VENDOR, "LENOVO"),
+			DMI_MATCH(DMI_PRODUCT_NAME, "83SR"),
+		},
+	},
+	{ }
+};
+
 static bool relax_fan_constraint;
 module_param(relax_fan_constraint, bool, 0444);
 MODULE_PARM_DESC(relax_fan_constraint,
@@ -324,11 +336,12 @@ static umode_t lwmi_om_hwmon_is_visible(const void *drvdata, enum hwmon_sensor_t
 				return 0644;
 
 			/*
-			 * Reaching here implies expose_all_fans is set.
-			 * See lwmi_om_hwmon_add().
+			 * Reaching here implies expose_all_fans or a DMI quirk
+			 * is active. See lwmi_om_hwmon_add().
 			 */
-			dev_warn_once(&priv->wdev->dev,
-				      "fan tuning disabled due to missing RPM constraint\n");
+			if (expose_all_fans)
+				dev_warn_once(&priv->wdev->dev,
+					      "fan tuning disabled due to missing RPM constraint\n");
 			return 0;
 		case hwmon_fan_div:
 		case hwmon_fan_input:
@@ -494,6 +507,7 @@ static const struct hwmon_chip_info lwmi_om_hwmon_chip_info = {
  */
 static void lwmi_om_hwmon_add(struct lwmi_om_priv *priv)
 {
+	bool expose_fans;
 	int i, valid;
 
 	if (WARN_ON(priv->hwmon_dev))
@@ -512,6 +526,9 @@ static void lwmi_om_hwmon_add(struct lwmi_om_priv *priv)
 	if (relax_fan_constraint)
 		dev_warn(&priv->wdev->dev, "fan RPM constraint relaxed. Use with caution\n");
 
+	expose_fans = expose_all_fans ||
+		      dmi_check_system(lwmi_om_expose_all_fans_dmi_table);
+
 	valid = 0;
 	for (i = 0; i < LWMI_FAN_NR; i++) {
 		if (!(priv->fan_info[i].supported & LWMI_SUPP_VALID))
@@ -519,7 +536,7 @@ static void lwmi_om_hwmon_add(struct lwmi_om_priv *priv)
 
 		valid++;
 
-		if (!expose_all_fans &&
+		if (!expose_fans &&
 		    (priv->fan_info[i].min_rpm < 0 || priv->fan_info[i].max_rpm < 0)) {
 			dev_dbg(&priv->wdev->dev, "missing RPM constraint for fan%d, hiding\n",
 				LWMI_FAN_ID(i));

-- 
2.55.0

