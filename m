From: Lars Schellhas van Kisfeld <lars.schellhas-van-kisfeld@schellhasconsulting.de>
Date: Mon, 14 Dec 2026 09:11:57 +0100
Subject: [PATCH v2 7/8] power: supply: surface_battery: Add DPTF battery
 data
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261214-surface-sb3-dptf-v2-7-7d845d21032c@schellhasconsulting.de>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797235919; l=17354;
 i=lars.schellhas-van-kisfeld@schellhasconsulting.de; s=20261207;
 h=from:subject:message-id; bh=Ceeq08sv4Lz1yz2Rf8WiHECl/8NS4QY+ODIwRD48oq0=;
 b=EBtr2cOZpbe+5Eesh1A0BoRXaW2R1yaL/tg3YJtJRd5R2D6FT774+ww0ltjyQHGgruNc1Dgwi
 vQCj/UhIeXxAachz9dJ2926dVTl78D+ud9vvFBhDPhsPbEO0x+/v7Li
X-Developer-Key: i=lars.schellhas-van-kisfeld@schellhasconsulting.de;
 a=ed25519; pk=mSRCyYurZdwIu/eF39qDn4p3VlBLoMsUxko24cXSMck=
X-Endpoint-Received: by B4 Relay for lars.schellhas-van-kisfeld@schellhasconsulting.de/20261207 with auth_id=1782
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The battery subsystem of the Surface Aggregator Module EC provides the
data that platform power management (DPTF) uses: the battery's peak and
sustained power, its impedance and no-load voltage, the power available
from the connected sources and the rest-of-platform power. The EC sends
it as event 0x53 when the power source changes, and answers a request
with the same command ID. The driver already receives the event, but
drops it ("TODO: Implement support for DPTF event").

Request the data at probe time, when the external power changes and after
resume from suspend (it can be stale then, for example if the power was
disconnected while suspended), update it from the event, and expose it in
a "dptf" attribute group on the battery. A failed request keeps the last
complete data.

The attribute names and units are those of the DPTF participant
attributes in drivers/acpi/dptf/dptf_power.c where one exists: four come
from the battery participant (INT3532), rest_of_platform_power_mw from
the power participant (INT3407), and available_input_power_mw has no
counterpart there. The group name is neutral on purpose: the driver does
not implement either participant's interface, and the values belong to
one battery. On the Surface Book 3, each part reports its own values
(for example 72.7 W available input power and 9.7 W rest-of-platform
power for the display part, 119.25 W and 13.0 W for the base, with the
Surface PSU, whose adapter rating reads 120 W).

An EC that does not support the command does not answer the request and
the request runs into a timeout, so the driver cannot use the request to
find out about the support. It handles the data only on devices that
have the "has_dptf" device property, which the Surface Aggregator
registry sets for the devices that support it. Everywhere else the
driver sends no request, ignores the event and does not create the
attribute group. If the request fails on a device with the property,
the driver logs a warning and goes on without the data.

The first byte of the data is a version, which is 1 on the Surface Book 3.
The driver warns once per device about any other value but still exposes
the data, since the layout is checked by its length.

User space uses this to reproduce the Windows power management, which
sets, for example, the platform power limit (psys) from the available
input power. On Linux it otherwise stays at its boot value.

Tested on a Surface Book 3 (15", i7-1065G7, 7.3.4-1-surface) with the
three DPTF patches of this series built out of tree: the values for both
batteries match the raw EC data read through the SSAM debug device, and
unplugging and replugging the Surface PSU (with a USB-C charger
connected) updated the base battery's available input power within a few
seconds (119.25 W -> 65 W -> 119.25 W). Over 60 s at idle the driver
sent no 0x53 request and no SAM request timed out.

This version was tested again on the same device, with the driver
built for linux-surface 7.3.6-1: both batteries show the six values,
and after unplugging the Surface PSU the available input power of both
went to 0 and after plugging it back in returned to 72.7 W and
119.25 W, with no kernel messages.

The visibility of the group was checked with the driver built for
linux-surface 7.3.6-1: both batteries show the six attributes, and a
test build looking for another property name creates no "dptf"
directory.

The analysis, the patch and this changelog were prepared with the help
of an AI coding assistant (Claude, Anthropic). I reviewed the change.

Link: https://github.com/linux-surface/surface-aggregator-module/issues/29
Link: https://github.com/linux-surface/linux-surface/issues/2383
Signed-off-by: Lars Schellhas van Kisfeld <lars.schellhas-van-kisfeld@schellhasconsulting.de>
---
 .../ABI/testing/sysfs-class-power-surface          |  96 +++++++++++
 drivers/power/supply/surface_battery.c             | 186 ++++++++++++++++++++-
 2 files changed, 276 insertions(+), 6 deletions(-)

diff --git a/Documentation/ABI/testing/sysfs-class-power-surface b/Documentation/ABI/testing/sysfs-class-power-surface
index 79cde4dcf..1014ea1f2 100644
--- a/Documentation/ABI/testing/sysfs-class-power-surface
+++ b/Documentation/ABI/testing/sysfs-class-power-surface
@@ -13,3 +13,99 @@ Description:
 
 		Valid values: In micro-Wh or micro-Ah, depending on the power unit
 		of the battery
+
+What:		/sys/class/power_supply/<supply_name>/dptf/max_platform_power_mw
+Date:		December 2026
+KernelVersion:	7.5
+Contact:	Lars Schellhas van Kisfeld <lars.schellhas-van-kisfeld@schellhasconsulting.de>
+Description:
+		Maximum peak power the battery can deliver, in mW (DPTF PMAX).
+
+		The embedded controller provides this value for platform power
+		management (DPTF) and updates it when the power source changes
+		and on resume from suspend.
+		The attribute is only present on devices whose embedded
+		controller is known to provide the data.
+
+		Access: Read
+
+What:		/sys/class/power_supply/<supply_name>/dptf/max_steady_state_power_mw
+Date:		December 2026
+KernelVersion:	7.5
+Contact:	Lars Schellhas van Kisfeld <lars.schellhas-van-kisfeld@schellhasconsulting.de>
+Description:
+		Maximum sustained power the battery can deliver, in mW (DPTF PBSS).
+
+		The embedded controller provides this value for platform power
+		management (DPTF) and updates it when the power source changes
+		and on resume from suspend.
+		The attribute is only present on devices whose embedded
+		controller is known to provide the data.
+
+		Access: Read
+
+What:		/sys/class/power_supply/<supply_name>/dptf/high_freq_impedance_mohm
+Date:		December 2026
+KernelVersion:	7.5
+Contact:	Lars Schellhas van Kisfeld <lars.schellhas-van-kisfeld@schellhasconsulting.de>
+Description:
+		High-frequency impedance of the battery, in mOhm (DPTF RBHF).
+
+		The embedded controller provides this value for platform power
+		management (DPTF) and updates it when the power source changes
+		and on resume from suspend.
+		The attribute is only present on devices whose embedded
+		controller is known to provide the data.
+
+		Access: Read
+
+What:		/sys/class/power_supply/<supply_name>/dptf/no_load_voltage_mv
+Date:		December 2026
+KernelVersion:	7.5
+Contact:	Lars Schellhas van Kisfeld <lars.schellhas-van-kisfeld@schellhasconsulting.de>
+Description:
+		No-load voltage of the battery, in mV (DPTF VBNL).
+
+		The embedded controller provides this value for platform power
+		management (DPTF) and updates it when the power source changes
+		and on resume from suspend.
+		The attribute is only present on devices whose embedded
+		controller is known to provide the data.
+
+		Access: Read
+
+What:		/sys/class/power_supply/<supply_name>/dptf/available_input_power_mw
+Date:		December 2026
+KernelVersion:	7.5
+Contact:	Lars Schellhas van Kisfeld <lars.schellhas-van-kisfeld@schellhasconsulting.de>
+Description:
+		Power available from the connected power sources, in mW, as
+		reported by the embedded controller with this battery's data.
+		On a device with two batteries each one has its own value; on
+		the Surface Book 3 the two values differ.
+
+		The embedded controller provides this value for platform power
+		management (DPTF) and updates it when the power source changes
+		and on resume from suspend.
+		The attribute is only present on devices whose embedded
+		controller is known to provide the data.
+
+		Access: Read
+
+What:		/sys/class/power_supply/<supply_name>/dptf/rest_of_platform_power_mw
+Date:		December 2026
+KernelVersion:	7.5
+Contact:	Lars Schellhas van Kisfeld <lars.schellhas-van-kisfeld@schellhasconsulting.de>
+Description:
+		Power of the rest of the platform, in mW (DPTF PROP), as reported
+		by the embedded controller with this battery's data. On a device
+		with two batteries each one has its own value; on the Surface
+		Book 3 the two values differ.
+
+		The embedded controller provides this value for platform power
+		management (DPTF) and updates it when the power source changes
+		and on resume from suspend.
+		The attribute is only present on devices whose embedded
+		controller is known to provide the data.
+
+		Access: Read
diff --git a/drivers/power/supply/surface_battery.c b/drivers/power/supply/surface_battery.c
index dac19932c..3de02532b 100644
--- a/drivers/power/supply/surface_battery.c
+++ b/drivers/power/supply/surface_battery.c
@@ -12,6 +12,7 @@
 #include <linux/module.h>
 #include <linux/mutex.h>
 #include <linux/power_supply.h>
+#include <linux/property.h>
 #include <linux/sysfs.h>
 #include <linux/types.h>
 #include <linux/workqueue.h>
@@ -81,6 +82,27 @@ struct spwr_bst {
 
 static_assert(sizeof(struct spwr_bst) == 16);
 
+/*
+ * Battery data for platform power management (DPTF), command 0x53. The EC
+ * also sends it as an event when the power source changes. The names of the
+ * DPTF objects (PMAX, PBSS, RBHF, VBNL, PROP) are those used by
+ * drivers/acpi/dptf/dptf_power.c.
+ */
+struct spwr_dptf {
+	u8 version;
+	__le32 max_platform_power;	/* mW, peak power the battery can deliver (PMAX) */
+	__le32 max_steady_state_power;	/* mW, sustained battery power (PBSS) */
+	__le16 high_freq_impedance;	/* mOhm (RBHF) */
+	__le16 no_load_voltage;		/* mV (VBNL) */
+	__le32 available_input_power;	/* mW, power available from all sources */
+	__le32 rest_of_platform_power;	/* mW (PROP) */
+} __packed;
+
+static_assert(sizeof(struct spwr_dptf) == 21);
+
+/* The only DPTF data version seen on devices so far (Surface Book 3). */
+#define SPWR_DPTF_VERSION		1
+
 #define SPWR_BIX_REVISION		0
 #define SPWR_BATTERY_VALUE_UNKNOWN	0xffffffff
 
@@ -102,6 +124,12 @@ SSAM_DEFINE_SYNC_REQUEST_CL_R(ssam_bat_get_bst, struct spwr_bst, {
 	.command_id      = 0x03,
 });
 
+/* Get battery data for platform power management (DPTF). */
+SSAM_DEFINE_SYNC_REQUEST_CL_R(ssam_bat_get_dptf, struct spwr_dptf, {
+	.target_category = SSAM_SSH_TC_BAT,
+	.command_id      = 0x53,
+});
+
 /* Set battery trip point (_BTP). */
 SSAM_DEFINE_SYNC_REQUEST_CL_W(ssam_bat_set_btp, __le32, {
 	.target_category = SSAM_SSH_TC_BAT,
@@ -134,6 +162,10 @@ struct spwr_battery_device {
 	struct spwr_bix bix;
 	struct spwr_bst bst;
 	u32 alarm;
+
+	bool has_dptf;		/* the device supports the DPTF request (device property) */
+	bool dptf_version_warned;
+	struct spwr_dptf dptf;
 };
 
 
@@ -196,6 +228,55 @@ static int spwr_battery_load_bst(struct spwr_battery_device *bat)
 	return ssam_retry(ssam_bat_get_bst, bat->sdev, &bat->bst);
 }
 
+static void spwr_battery_check_dptf_version(struct spwr_battery_device *bat)
+{
+	lockdep_assert_held(&bat->lock);
+
+	if (bat->dptf.version == SPWR_DPTF_VERSION || bat->dptf_version_warned)
+		return;
+
+	bat->dptf_version_warned = true;
+	dev_warn(&bat->sdev->dev, "unexpected DPTF data version %u, the values may be wrong\n",
+		 bat->dptf.version);
+}
+
+static int spwr_battery_load_dptf_unlocked(struct spwr_battery_device *bat)
+{
+	struct spwr_dptf dptf;
+	int status;
+
+	lockdep_assert_held(&bat->lock);
+
+	/*
+	 * A short response is copied before its length is checked, so receive
+	 * into a local buffer to keep the last complete data on failure.
+	 */
+	status = ssam_retry(ssam_bat_get_dptf, bat->sdev, &dptf);
+	if (status)
+		return status;
+
+	bat->dptf = dptf;
+	spwr_battery_check_dptf_version(bat);
+
+	return 0;
+}
+
+/* Reload the DPTF data, which can go stale while the driver is not notified. */
+static void spwr_battery_reload_dptf(struct spwr_battery_device *bat)
+{
+	int status;
+
+	if (!bat->has_dptf)
+		return;
+
+	mutex_lock(&bat->lock);
+	status = spwr_battery_load_dptf_unlocked(bat);
+	mutex_unlock(&bat->lock);
+
+	if (status)
+		dev_warn(&bat->sdev->dev, "failed to update DPTF data: %d\n", status);
+}
+
 static int spwr_battery_set_alarm_unlocked(struct spwr_battery_device *bat, u32 value)
 {
 	__le32 value_le = cpu_to_le32(value);
@@ -340,6 +421,23 @@ static int spwr_battery_recheck_status(struct spwr_battery_device *bat)
 	return status;
 }
 
+static int spwr_battery_update_dptf(struct spwr_battery_device *bat, const struct ssam_event *event)
+{
+	if (!bat->has_dptf)
+		return 0;
+
+	if (event->length < sizeof(bat->dptf))
+		return -EPROTO;
+
+	mutex_lock(&bat->lock);
+	memcpy(&bat->dptf, event->data, sizeof(bat->dptf));
+	spwr_battery_check_dptf_version(bat);
+	mutex_unlock(&bat->lock);
+
+	power_supply_changed(bat->psy);
+	return 0;
+}
+
 static u32 spwr_notify_bat(struct ssam_event_notifier *nf, const struct ssam_event *event)
 {
 	struct spwr_battery_device *bat = container_of(nf, struct spwr_battery_device, notif);
@@ -376,10 +474,7 @@ static u32 spwr_notify_bat(struct ssam_event_notifier *nf, const struct ssam_eve
 		break;
 
 	case SAM_EVENT_CID_BAT_DPTF:
-		/*
-		 * TODO: Implement support for DPTF event.
-		 */
-		status = 0;
+		status = spwr_battery_update_dptf(bat, event);
 		break;
 
 	default:
@@ -397,6 +492,9 @@ static void spwr_battery_update_bst_workfn(struct work_struct *work)
 
 	bat = container_of(dwork, struct spwr_battery_device, update_work);
 
+	/* The EC does not send the DPTF event for every power source change. */
+	spwr_battery_reload_dptf(bat);
+
 	status = spwr_battery_update_bst(bat, false);
 	if (status) {
 		dev_err(&bat->sdev->dev, "failed to update battery state: %d\n", status);
@@ -713,7 +811,64 @@ static struct attribute *spwr_battery_attrs[] = {
 	&dev_attr_alarm.attr,
 	NULL,
 };
-ATTRIBUTE_GROUPS(spwr_battery);
+
+static const struct attribute_group spwr_battery_group = {
+	.attrs = spwr_battery_attrs,
+};
+
+/* -- DPTF attributes. ------------------------------------------------------ */
+
+#define SPWR_DPTF_SHOW(_name, _field, _get)						\
+static ssize_t _name##_show(struct device *dev, struct device_attribute *attr, char *buf)	\
+{											\
+	struct spwr_battery_device *bat = power_supply_get_drvdata(dev_to_psy(dev));	\
+	u32 value;									\
+											\
+	mutex_lock(&bat->lock);								\
+	value = _get(&bat->dptf._field);						\
+	mutex_unlock(&bat->lock);							\
+											\
+	return sysfs_emit(buf, "%u\n", value);						\
+}											\
+static DEVICE_ATTR_RO(_name)
+
+SPWR_DPTF_SHOW(max_platform_power_mw, max_platform_power, get_unaligned_le32);
+SPWR_DPTF_SHOW(max_steady_state_power_mw, max_steady_state_power, get_unaligned_le32);
+SPWR_DPTF_SHOW(high_freq_impedance_mohm, high_freq_impedance, get_unaligned_le16);
+SPWR_DPTF_SHOW(no_load_voltage_mv, no_load_voltage, get_unaligned_le16);
+SPWR_DPTF_SHOW(available_input_power_mw, available_input_power, get_unaligned_le32);
+SPWR_DPTF_SHOW(rest_of_platform_power_mw, rest_of_platform_power, get_unaligned_le32);
+
+static struct attribute *spwr_dptf_attrs[] = {
+	&dev_attr_max_platform_power_mw.attr,
+	&dev_attr_max_steady_state_power_mw.attr,
+	&dev_attr_high_freq_impedance_mohm.attr,
+	&dev_attr_no_load_voltage_mv.attr,
+	&dev_attr_available_input_power_mw.attr,
+	&dev_attr_rest_of_platform_power_mw.attr,
+	NULL,
+};
+
+static bool spwr_dptf_group_visible(struct kobject *kobj)
+{
+	struct spwr_battery_device *bat = power_supply_get_drvdata(dev_to_psy(kobj_to_dev(kobj)));
+
+	return bat->has_dptf;
+}
+
+DEFINE_SIMPLE_SYSFS_GROUP_VISIBLE(spwr_dptf);
+
+static const struct attribute_group spwr_dptf_group = {
+	.name = "dptf",
+	.attrs = spwr_dptf_attrs,
+	.is_visible = SYSFS_GROUP_VISIBLE(spwr_dptf),
+};
+
+static const struct attribute_group *spwr_battery_groups[] = {
+	&spwr_battery_group,
+	&spwr_dptf_group,
+	NULL,
+};
 
 
 /* -- Device setup. --------------------------------------------------------- */
@@ -755,6 +910,12 @@ static int spwr_battery_register(struct spwr_battery_device *bat)
 	if ((le32_to_cpu(sta) & SAM_BATTERY_STA_OK) != SAM_BATTERY_STA_OK)
 		return -ENODEV;
 
+	/*
+	 * The EC does not answer the DPTF request if it does not support it,
+	 * so only send it if the device is marked as supporting it.
+	 */
+	bat->has_dptf = device_property_read_bool(&bat->sdev->dev, "has_dptf");
+
 	/* Satisfy lockdep although we are in an exclusive context here. */
 	mutex_lock(&bat->lock);
 
@@ -764,6 +925,14 @@ static int spwr_battery_register(struct spwr_battery_device *bat)
 		return status;
 	}
 
+	if (bat->has_dptf) {
+		status = spwr_battery_load_dptf_unlocked(bat);
+		if (status) {
+			dev_warn(&bat->sdev->dev, "failed to load DPTF data: %d\n", status);
+			bat->has_dptf = false;
+		}
+	}
+
 	if (spwr_battery_present(bat)) {
 		u32 cap_warn = get_unaligned_le32(&bat->bix.design_cap_warn);
 
@@ -810,7 +979,12 @@ static int spwr_battery_register(struct spwr_battery_device *bat)
 
 static int __maybe_unused surface_battery_resume(struct device *dev)
 {
-	return spwr_battery_recheck_full(dev_get_drvdata(dev));
+	struct spwr_battery_device *bat = dev_get_drvdata(dev);
+
+	/* The power source can have changed while suspended. */
+	spwr_battery_reload_dptf(bat);
+
+	return spwr_battery_recheck_full(bat);
 }
 static SIMPLE_DEV_PM_OPS(surface_battery_pm_ops, NULL, surface_battery_resume);
 

-- 
2.43.0

