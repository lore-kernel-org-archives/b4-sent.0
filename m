From: Hugo Sales <hugo@hsal.es>
Date: Sun, 27 Dec 2026 22:04:04 +0000
Subject: [PATCH 2/4] platform/asus: asus-wmi: Let other drivers listen for
 WMI events
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261227-asus-wmi-egpu-notify-v1-2-9ff6ad3a6f91@hsal.es>
References: <20261227-asus-wmi-egpu-notify-v1-0-9ff6ad3a6f91@hsal.es>
In-Reply-To: <20261227-asus-wmi-egpu-notify-v1-0-9ff6ad3a6f91@hsal.es>
To: Corentin Chary <corentin.chary@gmail.com>, 
 "Luke D. Jones" <luke@ljones.dev>, Denis Benato <denis.benato@linux.dev>, 
 Ahmed Yaseen <yaseen@ghoul.dev>, Hans de Goede <hansg@kernel.org>, 
 =?utf-8?q?Ilpo_J=C3=A4rvinen?= <ilpo.jarvinen@linux.intel.com>
Cc: platform-driver-x86@vger.kernel.org, Hugo Sales <hugo@hsal.es>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=3690; i=hugo@hsal.es;
 h=from:subject:message-id; bh=z+MaSTi1fuIH5EMMyQpt37nKvb5qpQRtyliSj0qvyiI=;
 b=owJ4nJvAy8zAJVbLU7f+5A3TBYyn1ZIYsg27gz2k/s0UXVoye8aSpdEzGPSeG3h91ehpP76gb
 Lv21I/xzDc7SlkYxLgYZMUUWXRveDKwTJw8M6fo+RKYOaxMIEMYuDgFYCJMFxn+l4g98Tyx1/RN
 Y07tvQtHYgVrfGQL7v5c835Jns3R/65cqxkZrlk91XnSvXjVp+a5u3s3VvbdYljvuqTEcFPs7L7
 +31Ov8gEAeeJOCQ==
X-Developer-Key: i=hugo@hsal.es; a=openpgp;
 fpr=193D095149CF7E8737B39064D912B0DB205A91C1
X-Endpoint-Received: by B4 Relay for hugo@hsal.es/default with auth_id=1417
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

asus-wmi receives the WMI events and only handles them itself, but
asus-armoury needs the ones about the XG Mobile connector. Add a notifier
chain that passes on the event codes, before asus-wmi handles them as
hotkeys

Signed-off-by: Hugo Sales <hugo@hsal.es>
---
asus-armoury can't bind to the event GUID itself, because the WMI core
disables the event when a driver unbinds. Unloading asus-armoury could
then stop the hotkeys that asus-nb-wmi handles
---
 drivers/platform/asus/asus-wmi.c           | 20 ++++++++++++++++++++
 include/linux/platform_data/x86/asus-wmi.h | 12 ++++++++++++
 2 files changed, 32 insertions(+)

diff --git a/drivers/platform/asus/asus-wmi.c b/drivers/platform/asus/asus-wmi.c
index e66986ae346a2..9fbadbedbffc5 100644
--- a/drivers/platform/asus/asus-wmi.c
+++ b/drivers/platform/asus/asus-wmi.c
@@ -30,6 +30,7 @@
 #include <linux/minmax.h>
 #include <linux/module.h>
 #include <linux/mutex.h>
+#include <linux/notifier.h>
 #include <linux/pci.h>
 #include <linux/pci_hotplug.h>
 #include <linux/platform_data/x86/asus-wmi.h>
@@ -804,6 +805,23 @@ static void asus_wmi_tablet_mode_get_state(struct asus_wmi *asus)
 		asus_wmi_tablet_sw_report(asus, result);
 }
 
+/* Event notifier *************************************************************/
+
+static BLOCKING_NOTIFIER_HEAD(asus_wmi_event_chain);
+
+/* Listeners are called with the event code as the action and no data */
+int asus_wmi_register_event_notifier(struct notifier_block *nb)
+{
+	return blocking_notifier_chain_register(&asus_wmi_event_chain, nb);
+}
+EXPORT_SYMBOL_NS_GPL(asus_wmi_register_event_notifier, "ASUS_WMI");
+
+int asus_wmi_unregister_event_notifier(struct notifier_block *nb)
+{
+	return blocking_notifier_chain_unregister(&asus_wmi_event_chain, nb);
+}
+EXPORT_SYMBOL_NS_GPL(asus_wmi_unregister_event_notifier, "ASUS_WMI");
+
 /* Charging mode, 1=Barrel, 2=USB ******************************************/
 #if IS_ENABLED(CONFIG_ASUS_WMI_DEPRECATED_ATTRS)
 static ssize_t charge_mode_show(struct device *dev,
@@ -4806,6 +4824,8 @@ static void asus_wmi_notify(union acpi_object *obj, void *context)
 		return;
 	}
 
+	/* Ignore the result, so listeners can't block hotkeys */
+	blocking_notifier_call_chain(&asus_wmi_event_chain, code, NULL);
 	asus_wmi_handle_event_code(code, asus);
 }
 
diff --git a/include/linux/platform_data/x86/asus-wmi.h b/include/linux/platform_data/x86/asus-wmi.h
index c4eec69db787d..9843ac209e3d1 100644
--- a/include/linux/platform_data/x86/asus-wmi.h
+++ b/include/linux/platform_data/x86/asus-wmi.h
@@ -5,6 +5,8 @@
 #include <linux/errno.h>
 #include <linux/types.h>
 
+struct notifier_block;
+
 #define ASUS_WMI_MGMT_GUID	"97845ED0-4E6D-11DE-8A39-0800200C9A66"
 #define ASUS_ACPI_UID_ASUSWMI	"ASUSWMI"
 
@@ -210,6 +212,8 @@ int asus_hid_register_listener(struct asus_hid_listener *cdev);
 void asus_hid_unregister_listener(struct asus_hid_listener *cdev);
 int asus_hid_event(enum asus_hid_event event);
 bool asus_wmi_custom_fan_curve_is_enabled(void);
+int asus_wmi_register_event_notifier(struct notifier_block *nb);
+int asus_wmi_unregister_event_notifier(struct notifier_block *nb);
 #else
 static inline void set_ally_mcu_hack(enum asus_ally_mcu_hack status)
 {
@@ -245,6 +249,14 @@ static inline bool asus_wmi_custom_fan_curve_is_enabled(void)
 {
 	return false;
 }
+static inline int asus_wmi_register_event_notifier(struct notifier_block *nb)
+{
+	return -ENODEV;
+}
+static inline int asus_wmi_unregister_event_notifier(struct notifier_block *nb)
+{
+	return -ENODEV;
+}
 #endif
 
 #endif	/* __PLATFORM_DATA_X86_ASUS_WMI_H */

-- 
2.56.1

