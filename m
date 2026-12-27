From: Hugo Sales <hugo@hsal.es>
Date: Sun, 27 Dec 2026 22:04:06 +0000
Subject: [PATCH 4/4] platform/asus: asus-armoury: Notify when the XG Mobile
 connector changes
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261227-asus-wmi-egpu-notify-v1-4-9ff6ad3a6f91@hsal.es>
References: <20261227-asus-wmi-egpu-notify-v1-0-9ff6ad3a6f91@hsal.es>
In-Reply-To: <20261227-asus-wmi-egpu-notify-v1-0-9ff6ad3a6f91@hsal.es>
To: Corentin Chary <corentin.chary@gmail.com>, 
 "Luke D. Jones" <luke@ljones.dev>, Denis Benato <denis.benato@linux.dev>, 
 Ahmed Yaseen <yaseen@ghoul.dev>, Hans de Goede <hansg@kernel.org>, 
 =?utf-8?q?Ilpo_J=C3=A4rvinen?= <ilpo.jarvinen@linux.intel.com>
Cc: platform-driver-x86@vger.kernel.org, Hugo Sales <hugo@hsal.es>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=9920; i=hugo@hsal.es;
 h=from:subject:message-id; bh=c4PCvpE8u7/3vFRbYtqChontA7GKa+vfE5sp3iqy2j4=;
 b=owJ4nJvAy8zAJVbLU7f+5A3TBYyn1ZIYsg27g6dLWUR+OH6BkedVpVze4SNHnQufmfEWMfd4c
 Ez8cKKoNrGjlIVBjItBVkyRRfeGJwPLxMkzc4qeL4GZw8oEMoSBi1MAJvKil+F/6kGtyuYZp/Kq
 3P1r1JclFXfsqr526ZvLN8msd8dSHKW4GBn601/PXL5zyxrBtiVd9RJLbM7Yx+sx/Pifv/allv2
 N7ptcAMBiSo0=
X-Developer-Key: i=hugo@hsal.es; a=openpgp;
 fpr=193D095149CF7E8737B39064D912B0DB205A91C1
X-Endpoint-Received: by B4 Relay for hugo@hsal.es/default with auth_id=1417
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

egpu_connected shows whether an XG Mobile is connected, but userspace isn't
told when it changes and has to poll it, and reading the attribute can race
the firmware's view of the state. The firmware sends an event when the
state differs from the one it saved, but reading egpu_connected or
egpu_enable updates the saved state too. If the read comes first, the
firmware sees no difference and sends nothing

On the connector events, read the state and call sysfs_notify() on
egpu_connected/current_value if it changed

Also check after resume, because the state may have changed while
suspended, or when asus-nb-wmi starts to receive events

The deprecated asus-wmi egpu_connected attribute does not notify

Signed-off-by: Hugo Sales <hugo@hsal.es>
---
 drivers/platform/asus/asus-armoury.c | 123 +++++++++++++++++++++++++++++++++--
 drivers/platform/asus/asus-wmi.c     |  26 +++++++-
 2 files changed, 143 insertions(+), 6 deletions(-)

diff --git a/drivers/platform/asus/asus-armoury.c b/drivers/platform/asus/asus-armoury.c
index 4bb19dcfe71b9..96f49652a4144 100644
--- a/drivers/platform/asus/asus-armoury.c
+++ b/drivers/platform/asus/asus-armoury.c
@@ -29,10 +29,12 @@
 #include <linux/kstrtox.h>
 #include <linux/module.h>
 #include <linux/mutex.h>
+#include <linux/notifier.h>
 #include <linux/pci.h>
 #include <linux/platform_data/x86/asus-wmi.h>
 #include <linux/printk.h>
 #include <linux/power_supply.h>
+#include <linux/suspend.h>
 #include <linux/sysfs.h>
 
 #include "asus-armoury.h"
@@ -89,6 +91,10 @@ struct asus_armoury_priv {
 	 */
 	struct mutex egpu_mutex;
 
+	/* Protects last_egpu_connected, which is U32_MAX if unknown */
+	struct mutex last_egpu_connected_mutex;
+	u32 last_egpu_connected;
+
 	/* Index 0 for DC, 1 for AC */
 	struct rog_tunables *rog_tunables[2];
 
@@ -101,6 +107,8 @@ struct asus_armoury_priv {
 
 static struct asus_armoury_priv asus_armoury = {
 	.egpu_mutex = __MUTEX_INITIALIZER(asus_armoury.egpu_mutex),
+	.last_egpu_connected_mutex = __MUTEX_INITIALIZER(asus_armoury.last_egpu_connected_mutex),
+	.last_egpu_connected = U32_MAX,
 };
 
 struct fw_attrs_group {
@@ -566,6 +574,41 @@ static bool dgpu_disable_group_visible(struct kobject *kobj)
 ASUS_WMI_SHOW_INT(dgpu_disable_current_value, asus_armoury.dgpu_disable_dev_id);
 ASUS_ATTR_GROUP_BOOL(dgpu_disable, "dgpu_disable", "Disable the dGPU");
 
+/*
+ * Read the state and notify userspace if it changed. Use this for every read,
+ * because reading the state can make the firmware skip its event
+ */
+static int armoury_refresh_egpu_connected(u32 *connected)
+{
+	int err;
+
+	guard(mutex)(&asus_armoury.last_egpu_connected_mutex);
+
+	err = armoury_get_devstate(NULL, connected, ASUS_WMI_DEVID_EGPU_CONNECTED);
+	if (err)
+		return err;
+
+	if (asus_armoury.last_egpu_connected != *connected)
+		sysfs_notify(&asus_armoury.fw_attr_kset->kobj, "egpu_connected", "current_value");
+
+	asus_armoury.last_egpu_connected = *connected;
+
+	return 0;
+}
+
+static ssize_t egpu_connected_current_value_show(struct kobject *kobj,
+						 struct kobj_attribute *attr, char *buf)
+{
+	u32 connected;
+	int err;
+
+	err = armoury_refresh_egpu_connected(&connected);
+	if (err)
+		return err;
+
+	return sysfs_emit(buf, "%u\n", connected);
+}
+
 /* Values map for eGPU activation requests. */
 static u32 egpu_status_map[] = {
 	[0] = 0x00000000U,
@@ -613,7 +656,7 @@ static ssize_t egpu_enable_current_value_store(struct kobject *kobj, struct kobj
 	scoped_guard(mutex, &asus_armoury.egpu_mutex) {
 		/* Ensure the eGPU is connected before attempting to activate it. */
 		if (enable) {
-			err = armoury_get_devstate(NULL, &result, ASUS_WMI_DEVID_EGPU_CONNECTED);
+			err = armoury_refresh_egpu_connected(&result);
 			if (err) {
 				pr_warn("Failed to get eGPU connection status: %d\n", err);
 				return err;
@@ -862,8 +905,9 @@ ASUS_ATTR_GROUP_BOOL_RW(panel_hd_mode, "panel_hd_mode", ASUS_WMI_DEVID_PANEL_HD,
 ASUS_ATTR_GROUP_BOOL_RW(screen_auto_brightness, "screen_auto_brightness",
 			ASUS_WMI_DEVID_SCREEN_AUTO_BRIGHTNESS,
 			"Set the panel brightness to Off<0> or On<1>");
-ASUS_ATTR_GROUP_BOOL_RO(egpu_connected, "egpu_connected", ASUS_WMI_DEVID_EGPU_CONNECTED,
-			"Show the eGPU connection status");
+ASUS_ATTR_GROUP_BOOL_RO_CUSTOM_SHOW(egpu_connected, "egpu_connected",
+				    ASUS_WMI_DEVID_EGPU_CONNECTED,
+				    "Show the eGPU connection status");
 ASUS_ATTR_GROUP_BOOL_RO(dgpu_power_state, "dgpu_power_state", ASUS_WMI_DEVID_DGPU_POWER_STATE,
 			"Show the dGPU power state (0: D3 cold, 1: D0 active)");
 ASUS_ATTR_GROUP_ROG_TUNABLE(ppt_pl1_spl, ATTR_PPT_PL1_SPL, ASUS_WMI_DEVID_PPT_PL1_SPL,
@@ -913,8 +957,59 @@ static const struct attribute_group *armoury_attr_groups[] = {
 	NULL
 };
 
+/*
+ * The firmware sends 0xba when egpu_connected changes, but can miss a change
+ * if something else reads the state first. 0xb9 and 0xbb are also about the
+ * connector, so check on those too
+ */
+static int armoury_wmi_event(struct notifier_block *nb, unsigned long code, void *data)
+{
+	u32 connected;
+
+	switch (code) {
+	case 0xb9:
+	case 0xba:
+	case 0xbb:
+		armoury_refresh_egpu_connected(&connected);
+		return NOTIFY_OK;
+	default:
+		return NOTIFY_DONE;
+	}
+}
+
+static struct notifier_block armoury_wmi_event_nb = {
+	.notifier_call = armoury_wmi_event,
+};
+
+/* The state may have changed while suspended, without an event */
+static int armoury_pm_event(struct notifier_block *nb, unsigned long action, void *data)
+{
+	u32 connected;
+
+	switch (action) {
+	case PM_POST_SUSPEND:
+	case PM_POST_HIBERNATION:
+	case PM_POST_RESTORE:
+		armoury_refresh_egpu_connected(&connected);
+		return NOTIFY_OK;
+	default:
+		return NOTIFY_DONE;
+	}
+}
+
+static struct notifier_block armoury_pm_nb = {
+	.notifier_call = armoury_pm_event,
+};
+
+static void armoury_unregister_notifiers(void)
+{
+	unregister_pm_notifier(&armoury_pm_nb);
+	asus_wmi_unregister_event_notifier(&armoury_wmi_event_nb);
+}
+
 static int asus_fw_attr_add(void)
 {
+	u32 connected;
 	int err;
 
 	asus_armoury.fw_attr_dev = device_create(&firmware_attributes_class, NULL, MKDEV(0, 0),
@@ -955,15 +1050,33 @@ static int asus_fw_attr_add(void)
 	else if (armoury_has_devstate(ASUS_WMI_DEVID_GPU_MODE))
 		asus_armoury.dgpu_disable_dev_id = ASUS_WMI_DEVID_GPU_MODE;
 
+	if (armoury_has_devstate(ASUS_WMI_DEVID_EGPU_CONNECTED)) {
+		err = asus_wmi_register_event_notifier(&armoury_wmi_event_nb);
+		if (err)
+			goto err_remove_file;
+
+		err = register_pm_notifier(&armoury_pm_nb);
+		if (err)
+			goto err_unregister_notifiers;
+
+		/*
+		 * Save the initial state before the file exists. If this
+		 * fails, the first read that works notifies
+		 */
+		armoury_refresh_egpu_connected(&connected);
+	}
+
 	err = sysfs_create_groups(&asus_armoury.fw_attr_kset->kobj,
 				  armoury_attr_groups);
 	if (err) {
 		pr_err("Failed to create firmware attributes groups\n");
-		goto err_remove_file;
+		goto err_unregister_notifiers;
 	}
 
 	return 0;
 
+err_unregister_notifiers:
+	armoury_unregister_notifiers();
 err_remove_file:
 	sysfs_remove_file(&asus_armoury.fw_attr_kset->kobj, &pending_reboot.attr);
 err_destroy_kset:
@@ -1134,6 +1247,8 @@ static int __init asus_fw_init(void)
 
 static void __exit asus_fw_exit(void)
 {
+	armoury_unregister_notifiers();
+
 	sysfs_remove_groups(&asus_armoury.fw_attr_kset->kobj,
 			    armoury_attr_groups);
 
diff --git a/drivers/platform/asus/asus-wmi.c b/drivers/platform/asus/asus-wmi.c
index 9fbadbedbffc5..c1811d58426bd 100644
--- a/drivers/platform/asus/asus-wmi.c
+++ b/drivers/platform/asus/asus-wmi.c
@@ -75,6 +75,7 @@ module_param(fnlock_default, bool, 0444);
 #define NOTIFY_LID_FLIP			0xfa
 #define NOTIFY_LID_FLIP_ROG		0xbd
 #define NOTIFY_KEYSTONE			0xb4
+#define NOTIFY_EGPU_CONNECTED		0xba
 
 #define ASUS_WMI_FNLOCK_BIOS_DISABLED	BIT(0)
 
@@ -913,6 +914,24 @@ static DEVICE_ATTR_RW(dgpu_disable);
 
 /* eGPU ********************************************************************/
 #if IS_ENABLED(CONFIG_ASUS_WMI_DEPRECATED_ATTRS)
+static int asus_wmi_get_egpu_connected_and_send_event(struct asus_wmi *asus)
+{
+	int result;
+
+	result = asus_wmi_get_devstate_simple(asus, ASUS_WMI_DEVID_EGPU_CONNECTED);
+
+	/*
+	 * This read can make the firmware skip its event, so send it to the
+	 * listeners ourselves. They read the state again, since this result
+	 * may be outdated by then
+	 */
+	if (result >= 0)
+		blocking_notifier_call_chain(&asus_wmi_event_chain,
+					     NOTIFY_EGPU_CONNECTED, NULL);
+
+	return result;
+}
+
 static ssize_t egpu_enable_show(struct device *dev,
 				   struct device_attribute *attr, char *buf)
 {
@@ -945,7 +964,7 @@ static ssize_t egpu_enable_store(struct device *dev,
 	if (enable > 1)
 		return -EINVAL;
 
-	err = asus_wmi_get_devstate_simple(asus, ASUS_WMI_DEVID_EGPU_CONNECTED);
+	err = asus_wmi_get_egpu_connected_and_send_event(asus);
 	if (err < 0) {
 		pr_warn("Failed to get egpu connection status: %d\n", err);
 		return err;
@@ -991,7 +1010,7 @@ static ssize_t egpu_connected_show(struct device *dev,
 	struct asus_wmi *asus = dev_get_drvdata(dev);
 	int result;
 
-	result = asus_wmi_get_devstate_simple(asus, ASUS_WMI_DEVID_EGPU_CONNECTED);
+	result = asus_wmi_get_egpu_connected_and_send_event(asus);
 	if (result < 0)
 		return result;
 
@@ -5376,6 +5395,9 @@ static int asus_wmi_add(struct platform_device *pdev)
 		goto fail_wmi_handler;
 	}
 
+	/* The state may have changed before we could receive events */
+	blocking_notifier_call_chain(&asus_wmi_event_chain, NOTIFY_EGPU_CONNECTED, NULL);
+
 	if (asus->driver->i8042_filter) {
 		err = i8042_install_filter(asus->driver->i8042_filter, NULL);
 		if (err)

-- 
2.56.1

