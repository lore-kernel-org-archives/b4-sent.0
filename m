From: Miqi Zhang <tsubakui39@gmail.com>
Date: Tue, 15 Dec 2026 10:37:52 +0800
Subject: [PATCH v3 3/4] platform/x86: bitland-mifs-wmi: Export notifier
 registration
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261215-huaqin-hqwi-tm2127-v3-3-f24c0525c877@gmail.com>
References: <20261215-huaqin-hqwi-tm2127-v3-0-f24c0525c877@gmail.com>
In-Reply-To: <20261215-huaqin-hqwi-tm2127-v3-0-f24c0525c877@gmail.com>
To: Mingyou Chen <qby140326@gmail.com>, 
 Ilya Gladyshev <ilya.gladyshev@linux.dev>, Hans de Goede <hansg@kernel.org>, 
 =?utf-8?q?Ilpo_J=C3=A4rvinen?= <ilpo.jarvinen@linux.intel.com>, 
 Guenter Roeck <linux@roeck-us.net>, Armin Wolf <W_Armin@gmx.de>, 
 Jonathan Corbet <corbet@lwn.net>, Shuah Khan <skhan@linuxfoundation.org>, 
 Randy Dunlap <rdunlap@infradead.org>
Cc: platform-driver-x86@vger.kernel.org, linux-kernel@vger.kernel.org, 
 linux-hwmon@vger.kernel.org, linux-doc@vger.kernel.org, 
 Miqi Zhang <tsubakui39@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797302377; l=4675;
 i=tsubakui39@gmail.com; s=20261212; h=from:subject:message-id;
 bh=t4slblQRuOtEYK0xdClkh5DlruUHrGfduS0gLBOOZs4=;
 b=b6RU9yU0Rifk56Y0LRfvwcO1xp4dEFRaDlnMSj1cfUMHPeRkhrrj0Op4NjPC0/q+Zc7ArXaFg
 cWrTkoLOMNJBez7zmO8slWVRS1TYXnsvYowiqo0Btog2JWKlEXqMSbn
X-Developer-Key: i=tsubakui39@gmail.com; a=ed25519;
 pk=7zM5m4NvzHr0rwn6qxLwkStlbQSHVjPH3QS34kFPSQ4=
X-Endpoint-Received: by B4 Relay for tsubakui39@gmail.com/20261212 with auth_id=1857
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The MIFS WMI event GUID (46C93E13-EE9B-4262-8488-563BCA757FEF) is also
used on laptops that control platform profiles through a separate WMI
interface. bitland-mifs-wmi already handles the event device
independently of the control interface.

Move the notifier action types into bitland-mifs-wmi.h and export
devm_bitland_mifs_register_notifier() under the BITLAND_MIFS_WMI
namespace so other drivers can subscribe to events directly.

Signed-off-by: Miqi Zhang <tsubakui39@gmail.com>
---
 MAINTAINERS                             |  2 +-
 drivers/platform/x86/bitland-mifs-wmi.c | 33 ++++++++++++++++++---------------
 drivers/platform/x86/bitland-mifs-wmi.h | 33 +++++++++++++++++++++++++++++++++
 3 files changed, 52 insertions(+), 16 deletions(-)

diff --git a/MAINTAINERS b/MAINTAINERS
index ba7650cb86b..87a84141d7f 100644
--- a/MAINTAINERS
+++ b/MAINTAINERS
@@ -23697,7 +23697,7 @@ M:	Mingyou Chen <qby140326@gmail.com>
 M:	Ilya Gladyshev <ilya.gladyshev@linux.dev>
 L:	platform-driver-x86@vger.kernel.org
 S:	Maintained
-F:	drivers/platform/x86/bitland-mifs-wmi.c
+F:	drivers/platform/x86/bitland-mifs-wmi.[ch]
 
 REDPINE WIRELESS DRIVER
 L:	linux-wireless@vger.kernel.org
diff --git a/drivers/platform/x86/bitland-mifs-wmi.c b/drivers/platform/x86/bitland-mifs-wmi.c
index f032aeb775b..595c1279f9b 100644
--- a/drivers/platform/x86/bitland-mifs-wmi.c
+++ b/drivers/platform/x86/bitland-mifs-wmi.c
@@ -17,6 +17,7 @@
 #include <linux/device.h>
 #include <linux/device/devres.h>
 #include <linux/err.h>
+#include <linux/export.h>
 #include <linux/hwmon.h>
 #include <linux/init.h>
 #include <linux/input-event-codes.h>
@@ -39,6 +40,8 @@
 #include <linux/units.h>
 #include <linux/wmi.h>
 
+#include "bitland-mifs-wmi.h"
+
 #define BI_HOTKEY_CODE(id, low, high) \
 	(((u32)(high) << 24) | ((u32)(low) << 16) | ((u32)(id) << 8) | WMI_EVENT_TYPE_HOTKEY)
 
@@ -281,18 +284,6 @@ struct bitland_mifs_event {
 
 static BLOCKING_NOTIFIER_HEAD(bitland_notifier_list);
 
-enum bitland_notifier_actions {
-	BITLAND_NOTIFY_KBD_BRIGHTNESS,
-	BITLAND_NOTIFY_PLATFORM_PROFILE,
-	BITLAND_NOTIFY_PLATFORM_PROFILE_CYCLE,
-	BITLAND_NOTIFY_HWMON,
-};
-
-struct bitland_fan_notify_data {
-	int channel; /* 0 = CPU, 1 = GPU */
-	u16 speed;
-};
-
 struct bitland_mifs_wmi_data {
 	struct wmi_device *wdev;
 	struct mutex lock;		/* Protects WMI calls */
@@ -972,6 +963,20 @@ static const struct key_entry bitland_mifs_wmi_keymap[] = {
 	{ KE_END }
 };
 
+/**
+ * devm_bitland_mifs_register_notifier() - Subscribe to Bitland MIFS events
+ * @dev: Device for resource management
+ * @nb: Notifier block for the events
+ *
+ * Context: Process context. May sleep.
+ * Return: %0 on success or a negative error code on failure.
+ */
+int devm_bitland_mifs_register_notifier(struct device *dev, struct notifier_block *nb)
+{
+	return devm_blocking_notifier_chain_register(dev, &bitland_notifier_list, nb);
+}
+EXPORT_SYMBOL_NS_GPL(devm_bitland_mifs_register_notifier, "BITLAND_MIFS_WMI");
+
 static int bitland_notifier_callback(struct notifier_block *nb,
 				     unsigned long action, void *data)
 {
@@ -1111,9 +1116,7 @@ static int bitland_mifs_wmi_probe(struct wmi_device *wdev, const void *context)
 		return ret;
 
 	drv_data->notifier.notifier_call = bitland_notifier_callback;
-	return devm_blocking_notifier_chain_register(&wdev->dev,
-						     &bitland_notifier_list,
-						     &drv_data->notifier);
+	return devm_bitland_mifs_register_notifier(&wdev->dev, &drv_data->notifier);
 }
 
 static bool bitland_is_ai_key_scancode(unsigned int code)
diff --git a/drivers/platform/x86/bitland-mifs-wmi.h b/drivers/platform/x86/bitland-mifs-wmi.h
new file mode 100644
index 00000000000..f19e4085e44
--- /dev/null
+++ b/drivers/platform/x86/bitland-mifs-wmi.h
@@ -0,0 +1,33 @@
+/* SPDX-License-Identifier: GPL-2.0-or-later */
+#ifndef _BITLAND_MIFS_WMI_H_
+#define _BITLAND_MIFS_WMI_H_
+
+#include <linux/kconfig.h>
+#include <linux/types.h>
+
+struct device;
+struct notifier_block;
+
+enum bitland_notifier_actions {
+	BITLAND_NOTIFY_KBD_BRIGHTNESS,
+	BITLAND_NOTIFY_PLATFORM_PROFILE,
+	BITLAND_NOTIFY_PLATFORM_PROFILE_CYCLE,
+	BITLAND_NOTIFY_HWMON,
+};
+
+struct bitland_fan_notify_data {
+	int channel; /* 0 = CPU, 1 = GPU */
+	u16 speed;
+};
+
+#if IS_REACHABLE(CONFIG_BITLAND_MIFS_WMI)
+int devm_bitland_mifs_register_notifier(struct device *dev, struct notifier_block *nb);
+#else
+static inline int devm_bitland_mifs_register_notifier(struct device *dev,
+						      struct notifier_block *nb)
+{
+	return 0;
+}
+#endif
+
+#endif

-- 
2.56.1

