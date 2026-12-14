From: Lars Schellhas van Kisfeld <lars.schellhas-van-kisfeld@schellhasconsulting.de>
Date: Mon, 14 Dec 2026 09:11:58 +0100
Subject: [PATCH v2 8/8] power: supply: surface_charger: Add the adapter
 rating
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261214-surface-sb3-dptf-v2-8-7d845d21032c@schellhasconsulting.de>
References: <20261214-surface-sb3-dptf-v2-0-7d845d21032c@schellhasconsulting.de>
In-Reply-To: <20261214-surface-sb3-dptf-v2-0-7d845d21032c@schellhasconsulting.de>
To: Hans de Goede <hansg@kernel.org>, 
 =?utf-8?q?Ilpo_J=C3=A4rvinen?= <ilpo.jarvinen@linux.intel.com>, 
 Maximilian Luz <luzmaximilian@gmail.com>, 
 Guenter Roeck <linux@roeck-us.net>, Sebastian Reichel <sre@kernel.org>, 
 Ivor Wanders <ivor@iwanders.net>
Cc: platform-driver-x86@vger.kernel.org, linux-hwmon@vger.kernel.org, 
 linux-pm@vger.kernel.org, 
 Lars Schellhas van Kisfeld <lars.schellhas-van-kisfeld@schellhasconsulting.de>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797235919; l=7424;
 i=lars.schellhas-van-kisfeld@schellhasconsulting.de; s=20261207;
 h=from:subject:message-id; bh=oVa5OfFu6QQ8tET/Ji/DCgZKN7+neynpG2CzJlJWfpM=;
 b=weYc2SHDYeDD11UA3w89iRHQutKHrbTJLmilC0hNZCCUJnvnA2EAw6EaZJIg9m9APzzeMAxqQ
 4892hOootw+A+Vmlv00rcN2t2zAIv/BPeM49+TwLCNl7Efeg+xeXrQa
X-Developer-Key: i=lars.schellhas-van-kisfeld@schellhasconsulting.de;
 a=ed25519; pk=mSRCyYurZdwIu/eF39qDn4p3VlBLoMsUxko24cXSMck=
X-Endpoint-Received: by B4 Relay for lars.schellhas-van-kisfeld@schellhasconsulting.de/20261207 with auth_id=1782
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The EC also reports the power rating of the connected adapter (DPTF
ARTG, command 0x0f), next to the power source (PSRC, 0x0d) that the
driver already reads. Expose it as dptf/adapter_rating_mw on the AC
device, with the name and unit of the DPTF power participant
(drivers/acpi/dptf/dptf_power.c, INT3407). The group name is neutral on
purpose: the driver does not implement that participant's interface.
On the Surface Book 3 it reads 0 while no adapter is connected. The EC
answers 0x80000000 if it has no value to give (seen for a battery
instance that does not exist), and reading then fails with ENODATA. The
driver requests the value on every read and caches nothing, so it is
never stale after resume.

An EC that does not support the command does not answer the request and
the request runs into a timeout, so the driver cannot use the request to
find out about the support. It creates the attribute only on devices
that have the "has_dptf" device property, which the Surface Aggregator
registry sets for the devices that support it, and sends no request
otherwise.

On those devices it also requests the value once at probe time. If that
fails, it logs a warning and does not create the attribute, as the
battery driver does with its data.

Tested on a Surface Book 3 (15", i7-1065G7, 7.3.4-1-surface) with the
three DPTF patches of this series built out of tree: it reads 120000
with the Surface PSU, matching the raw EC data read through the SSAM
debug device, and 65000 while only a 65 W USB-C charger was connected.

With the driver built for linux-surface 7.3.6-1 it reads 120000 with the
Surface PSU and 0 on battery, and a test build looking for another
property name creates no "dptf" directory.

The request at probe time was added after these tests and run on the
same device, with the driver built for linux-surface 7.3.6-1: loaded
with the Surface PSU it reads 120000, loaded without it 0 and 120000
after plugging it in, and a test build in which the probe request is
forced to fail logs the warning and creates no "dptf" directory.

The analysis, the patch and this changelog were prepared with the help
of an AI coding assistant (Claude, Anthropic). I reviewed the change.

Link: https://github.com/linux-surface/surface-aggregator-module/issues/29
Signed-off-by: Lars Schellhas van Kisfeld <lars.schellhas-van-kisfeld@schellhasconsulting.de>
---
 .../ABI/testing/sysfs-class-power-surface          | 14 ++++
 drivers/power/supply/surface_charger.c             | 75 ++++++++++++++++++++++
 2 files changed, 89 insertions(+)

diff --git a/Documentation/ABI/testing/sysfs-class-power-surface b/Documentation/ABI/testing/sysfs-class-power-surface
index 1014ea1f2..f76beefc5 100644
--- a/Documentation/ABI/testing/sysfs-class-power-surface
+++ b/Documentation/ABI/testing/sysfs-class-power-surface
@@ -109,3 +109,17 @@ Description:
 		controller is known to provide the data.
 
 		Access: Read
+
+What:		/sys/class/power_supply/<supply_name>/dptf/adapter_rating_mw
+Date:		December 2026
+KernelVersion:	7.5
+Contact:	Lars Schellhas van Kisfeld <lars.schellhas-van-kisfeld@schellhasconsulting.de>
+Description:
+		Power rating of the connected adapter, in mW (DPTF ARTG), as
+		reported by the embedded controller. It reads 0 while no adapter
+		is connected (seen on the Surface Book 3). Reading it fails with
+		ENODATA if the embedded controller has no value to give. The
+		attribute is only present on devices whose embedded controller
+		is known to provide the value.
+
+		Access: Read
diff --git a/drivers/power/supply/surface_charger.c b/drivers/power/supply/surface_charger.c
index e8e790f65..f9a6fbfc7 100644
--- a/drivers/power/supply/surface_charger.c
+++ b/drivers/power/supply/surface_charger.c
@@ -11,6 +11,8 @@
 #include <linux/module.h>
 #include <linux/mutex.h>
 #include <linux/power_supply.h>
+#include <linux/property.h>
+#include <linux/sysfs.h>
 #include <linux/types.h>
 
 #include <linux/surface_aggregator/device.h>
@@ -40,6 +42,19 @@ SSAM_DEFINE_SYNC_REQUEST_CL_R(ssam_bat_get_psrc, __le32, {
 });
 
 
+/* Get the power rating of the connected adapter (DPTF ARTG), in mW. */
+SSAM_DEFINE_SYNC_REQUEST_CL_R(ssam_bat_get_artg, __le32, {
+	.target_category = SSAM_SSH_TC_BAT,
+	.command_id      = 0x0f,
+});
+
+/*
+ * ARTG value the EC returns when it has no value to give (seen for a battery
+ * instance that does not exist). Without an adapter the Surface Book 3
+ * reports 0.
+ */
+#define SPWR_AC_ARTG_UNKNOWN		0x80000000
+
 /* -- Device structures. ---------------------------------------------------- */
 
 struct spwr_psy_properties {
@@ -59,6 +74,7 @@ struct spwr_ac_device {
 	struct mutex lock;  /* Guards access to state below. */
 
 	__le32 state;
+	bool has_artg;	/* the device supports the ARTG request (property and probe) */
 };
 
 
@@ -164,6 +180,50 @@ static int spwr_ac_get_property(struct power_supply *psy, enum power_supply_prop
 }
 
 
+/* -- DPTF attributes. ------------------------------------------------------ */
+
+static ssize_t adapter_rating_mw_show(struct device *dev, struct device_attribute *attr, char *buf)
+{
+	struct spwr_ac_device *ac = power_supply_get_drvdata(dev_to_psy(dev));
+	__le32 artg;
+	int status;
+
+	status = ssam_retry(ssam_bat_get_artg, ac->sdev, &artg);
+	if (status)
+		return status;
+
+	if (le32_to_cpu(artg) == SPWR_AC_ARTG_UNKNOWN)
+		return -ENODATA;
+
+	return sysfs_emit(buf, "%u\n", le32_to_cpu(artg));
+}
+static DEVICE_ATTR_RO(adapter_rating_mw);
+
+static struct attribute *spwr_ac_dptf_attrs[] = {
+	&dev_attr_adapter_rating_mw.attr,
+	NULL,
+};
+
+static bool spwr_ac_dptf_group_visible(struct kobject *kobj)
+{
+	struct spwr_ac_device *ac = power_supply_get_drvdata(dev_to_psy(kobj_to_dev(kobj)));
+
+	return ac->has_artg;
+}
+
+DEFINE_SIMPLE_SYSFS_GROUP_VISIBLE(spwr_ac_dptf);
+
+static const struct attribute_group spwr_ac_dptf_group = {
+	.name = "dptf",
+	.attrs = spwr_ac_dptf_attrs,
+	.is_visible = SYSFS_GROUP_VISIBLE(spwr_ac_dptf),
+};
+
+static const struct attribute_group *spwr_ac_groups[] = {
+	&spwr_ac_dptf_group,
+	NULL,
+};
+
 /* -- Device setup. --------------------------------------------------------- */
 
 static char *battery_supplied_to[] = {
@@ -197,6 +257,7 @@ static void spwr_ac_init(struct spwr_ac_device *ac, struct ssam_device *sdev,
 static int spwr_ac_register(struct spwr_ac_device *ac)
 {
 	struct power_supply_config psy_cfg = {};
+	__le32 artg;
 	__le32 sta;
 	int status;
 
@@ -208,7 +269,21 @@ static int spwr_ac_register(struct spwr_ac_device *ac)
 	if ((le32_to_cpu(sta) & SAM_BATTERY_STA_OK) != SAM_BATTERY_STA_OK)
 		return -ENODEV;
 
+	/*
+	 * An EC that does not support the ARTG request does not answer it, so
+	 * only send it on devices marked as supporting it. Create the attribute
+	 * only if the request succeeds here.
+	 */
+	if (device_property_read_bool(&ac->sdev->dev, "has_dptf")) {
+		status = ssam_retry(ssam_bat_get_artg, ac->sdev, &artg);
+		if (status)
+			dev_warn(&ac->sdev->dev, "failed to read adapter rating: %d\n", status);
+		else
+			ac->has_artg = true;
+	}
+
 	psy_cfg.drv_data = ac;
+	psy_cfg.attr_grp = spwr_ac_groups;
 	psy_cfg.supplied_to = battery_supplied_to;
 	psy_cfg.num_supplicants = ARRAY_SIZE(battery_supplied_to);
 

-- 
2.43.0

