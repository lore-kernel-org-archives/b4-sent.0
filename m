From: Miqi Zhang <tsubakui39@gmail.com>
Date: Tue, 15 Dec 2026 10:37:53 +0800
Subject: [PATCH v3 4/4] platform/x86: Add Huaqin HQWI platform profile
 driver
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261215-huaqin-hqwi-tm2127-v3-4-f24c0525c877@gmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797302377; l=13337;
 i=tsubakui39@gmail.com; s=20261212; h=from:subject:message-id;
 bh=ZpD9UUmr4ZRpfn1UHgfkW8riPjMyGCaoVUPOkhwsrAY=;
 b=OPRmt2+7QB7cF8IqAvxOKMD6ljX0WmSBBw6Kp0scBn3Box/s9I7DjIDIfx/MAldYMZL/vQ0lw
 UjClOWerdPUC5w5dzmj9G+TGFSViD25fm9DfH09bPbtz6U6pbjjgsPv
X-Developer-Key: i=tsubakui39@gmail.com; a=ed25519;
 pk=7zM5m4NvzHr0rwn6qxLwkStlbQSHVjPH3QS34kFPSQ4=
X-Endpoint-Received: by B4 Relay for tsubakui39@gmail.com/20261212 with auth_id=1857
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

On the TIMI A29R (TM2127, BIOS RMATG5B2P0606), platform profiles are
controlled through the Huaqin HQWI WMI interface
(657B6048-310C-4A90-A211-10A17922A0AF) instead of Bitland MIFS.
Method 9 (SetPerformanceMode) accepts an ASCII digit string ("0" for
performance, "1" for balanced, "2" for low-power), writes STNM in the
EC, and calls NTDP. There is no WMI getter, so the current mode is
read via EC method FUNR(0x16), and Fn+K changes arrive on the shared
MIFS WMI event GUID (event ID 0x16).

Add a platform_profile driver for this interface along with WMI device
documentation. Because the HQWI GUID alone does not identify method 9
or mode values, gate binding on a DMI match and the presence of EC
methods ECRD, ECWT, FUNR, and NTDP. Read back FUNR(0x16) after setting
a mode because WM01 returns the same success string even when it skips
the EC write, and subscribe to BITLAND_NOTIFY_PLATFORM_PROFILE via
bitland-mifs-wmi for Fn+K notifications.

Signed-off-by: Miqi Zhang <tsubakui39@gmail.com>
---
 Documentation/wmi/devices/huaqin-hqwi-wmi.rst |  76 ++++++++++
 MAINTAINERS                                   |   7 +
 drivers/platform/x86/Kconfig                  |  14 ++
 drivers/platform/x86/Makefile                 |   1 +
 drivers/platform/x86/huaqin-hqwi-wmi.c        | 211 ++++++++++++++++++++++++++
 5 files changed, 309 insertions(+)

diff --git a/Documentation/wmi/devices/huaqin-hqwi-wmi.rst b/Documentation/wmi/devices/huaqin-hqwi-wmi.rst
new file mode 100644
index 00000000000..fd4658bd83c
--- /dev/null
+++ b/Documentation/wmi/devices/huaqin-hqwi-wmi.rst
@@ -0,0 +1,76 @@
+.. SPDX-License-Identifier: GPL-2.0-or-later
+
+=====================================================
+Huaqin HQWI platform profile driver (huaqin-hqwi-wmi)
+=====================================================
+
+Introduction
+============
+
+Some Huaqin-built laptops (such as the TIMI A29R / TM2127) control
+platform profiles through the Huaqin HQWI WMI interface together with EC
+control methods. Because the HQWI GUID does not indicate which methods
+or mode encodings a model supports, the driver matches supported systems
+via DMI.
+
+WMI interface description
+=========================
+
+The WMI interface description can be decoded from the embedded binary MOF (bmof)
+data using the `bmfdec <https://github.com/pali/bmfdec>`_ utility:
+
+::
+
+  [WMI, Dynamic, Provider("WmiProv"), Locale("MS\\0x409"), Description("Class used to send HQ wmi request"), guid("657B6048-310C-4a90-A211-10A17922A0AF")]
+  class HQWmiCommonInterface {
+    [key, read] string InstanceName;
+    [read] boolean Active;
+
+    [WmiMethodId(1), Implemented, Description("Method used to send HQ wmi request")] void ChangeBootOption([in] string req, [out] string ret);
+    [WmiMethodId(2), Implemented, Description("Method used to send HQ wmi request")] void LoadDefault([in] string req, [out] string ret);
+    [WmiMethodId(3), Implemented, Description("Method used to send HQ wmi request")] void S5RTCWakeEnable([in] string req, [out] string ret);
+    [WmiMethodId(4), Implemented, Description("Method used to send HQ wmi request")] void EnablePXEBoot([in] string req, [out] string ret);
+    [WmiMethodId(5), Implemented, Description("Method used to send HQ wmi request")] void LoadDefaultKey([in] string req, [out] string ret);
+    [WmiMethodId(6), Implemented, Description("Method used to send HQ wmi request")] void ClearKey([in] string req, [out] string ret);
+    [WmiMethodId(7), Implemented, Description("Method used to send HQ wmi request")] void SetOOBTestMode([in] string req, [out] string ret);
+    [WmiMethodId(8), Implemented, Description("Method used to send HQ wmi request")] void ClearOOBTestMode([in] string req, [out] string ret);
+    [WmiMethodId(9), Implemented, Description("Method used to set performance mode")] void SetPerformanceMode([in] string req, [out] string ret);
+    [WmiMethodId(10), Implemented, Description("Method used to set wifi country code")] void WifiCountryCode([in] string req, [out] string ret);
+    [WmiMethodId(11), Implemented, Description("Method used to set shipping country code")] void ShippingCountryCode([in] string req, [out] string ret);
+  };
+
+WMI method SetPerformanceMode()
+-------------------------------
+
+Takes an ASCII digit string for the target profile, writes ``STNM`` in
+the EC via ``ECWT``, and calls ``NTDP``:
+
++-------+------------------+
+| Input | Platform profile |
++=======+==================+
+| ``0`` | ``performance``  |
++-------+------------------+
+| ``1`` | ``balanced``     |
++-------+------------------+
+| ``2`` | ``low-power``    |
++-------+------------------+
+
+The method returns the same success string even if it skips the EC
+write, so callers must read back the EC state to verify the change.
+
+EC state and notifications
+==========================
+
+HQWI provides no getter; the active mode is read from EC method
+``FUNR(0x16)`` (which reads ``STNM`` via ``ECRD``). Profile changes made
+with ``Fn+K`` are reported through ``bitland-mifs-wmi`` (``HID_EVENT20``,
+event ID ``0x16``).
+
+Reverse-Engineering
+===================
+
+.. warning:: Invoking undocumented HQWI or EC methods may modify BIOS
+             settings or cause unwanted side effects.
+
+Method behavior, EC dependencies, and mode values were determined by
+disassembling the ACPI DSDT and SSDT tables with ACPICA (``iasl``).
diff --git a/MAINTAINERS b/MAINTAINERS
index 87a84141d7f..24717e88d1f 100644
--- a/MAINTAINERS
+++ b/MAINTAINERS
@@ -12349,6 +12349,13 @@ L:	linux-hwmon@vger.kernel.org
 S:	Maintained
 F:	drivers/hwmon/htu31.c
 
+HUAQIN HQWI PLATFORM PROFILE DRIVER
+M:	Miqi Zhang <tsubakui39@gmail.com>
+L:	platform-driver-x86@vger.kernel.org
+S:	Maintained
+F:	Documentation/wmi/devices/huaqin-hqwi-wmi.rst
+F:	drivers/platform/x86/huaqin-hqwi-wmi.c
+
 HUAWEI ETHERNET DRIVER
 M:	Cai Huoqing <cai.huoqing@linux.dev>
 L:	netdev@vger.kernel.org
diff --git a/drivers/platform/x86/Kconfig b/drivers/platform/x86/Kconfig
index 78e39cafea9..1155c484f89 100644
--- a/drivers/platform/x86/Kconfig
+++ b/drivers/platform/x86/Kconfig
@@ -129,6 +129,20 @@ config BITLAND_MIFS_WMI
 	  To compile this driver as a module, choose M here: the module will
           be called bitland-mifs-wmi.
 
+config HUAQIN_HQWI_WMI
+	tristate "Huaqin HQWI platform profile driver"
+	depends on ACPI_EC
+	depends on ACPI_WMI
+	depends on BITLAND_MIFS_WMI
+	depends on DMI
+	select ACPI_PLATFORM_PROFILE
+	help
+	  Say Y here to control the platform profile on supported laptops
+	  with the Huaqin HQWI interface and report changes made with Fn+K.
+
+	  To compile this driver as a module, choose M here: the module
+	  will be called huaqin-hqwi-wmi.
+
 config ACERHDF
 	tristate "Acer Aspire One temperature and fan driver"
 	depends on ACPI_EC && THERMAL
diff --git a/drivers/platform/x86/Makefile b/drivers/platform/x86/Makefile
index 405e487a458..44569607a4c 100644
--- a/drivers/platform/x86/Makefile
+++ b/drivers/platform/x86/Makefile
@@ -12,6 +12,7 @@ obj-$(CONFIG_XIAOMI_WMI)		+= xiaomi-wmi.o
 obj-$(CONFIG_XIAOMI_WMI_KEYS)		+= xiaomi-wmi-keys.o
 obj-$(CONFIG_GIGABYTE_WMI)		+= gigabyte-wmi.o
 obj-$(CONFIG_BITLAND_MIFS_WMI)		+= bitland-mifs-wmi.o
+obj-$(CONFIG_HUAQIN_HQWI_WMI)		+= huaqin-hqwi-wmi.o
 
 # Acer
 obj-$(CONFIG_ACERHDF)		+= acerhdf.o
diff --git a/drivers/platform/x86/huaqin-hqwi-wmi.c b/drivers/platform/x86/huaqin-hqwi-wmi.c
new file mode 100644
index 00000000000..0ca39ea23a6
--- /dev/null
+++ b/drivers/platform/x86/huaqin-hqwi-wmi.c
@@ -0,0 +1,211 @@
+// SPDX-License-Identifier: GPL-2.0-or-later
+/*
+ * Huaqin HQWI platform profile driver
+ *
+ * Copyright (C) 2026 Miqi Zhang <tsubakui39@gmail.com>
+ */
+
+#include <linux/acpi.h>
+#include <linux/array_size.h>
+#include <linux/bitops.h>
+#include <linux/container_of.h>
+#include <linux/device.h>
+#include <linux/device/devres.h>
+#include <linux/dmi.h>
+#include <linux/err.h>
+#include <linux/errno.h>
+#include <linux/module.h>
+#include <linux/notifier.h>
+#include <linux/overflow.h>
+#include <linux/platform_profile.h>
+#include <linux/slab.h>
+#include <linux/types.h>
+#include <linux/wmi.h>
+
+#include "bitland-mifs-wmi.h"
+
+#define DRV_NAME			"huaqin-hqwi-wmi"
+#define HQWI_GUID			"657B6048-310C-4A90-A211-10A17922A0AF"
+#define HQWI_SET_PERFORMANCE_MODE	0x09
+#define EC_FUNR_PERFORMANCE_MODE	0x16
+
+struct hqwi_data {
+	struct wmi_device *wdev;
+	acpi_handle ec;
+	struct device *pp_dev;
+	struct notifier_block notifier;
+};
+
+/* The HQWI GUID alone does not identify the supported methods or mode values. */
+static const struct dmi_system_id hqwi_dmi_table[] = {
+	{
+		.matches = {
+			DMI_EXACT_MATCH(DMI_SYS_VENDOR, "TIMI"),
+			DMI_EXACT_MATCH(DMI_PRODUCT_NAME, "A29R"),
+			DMI_EXACT_MATCH(DMI_BOARD_NAME, "TM2127"),
+		},
+	},
+	{}
+};
+
+static const enum platform_profile_option hqwi_profiles[] = {
+	PLATFORM_PROFILE_PERFORMANCE,
+	PLATFORM_PROFILE_BALANCED,
+	PLATFORM_PROFILE_LOW_POWER,
+};
+
+/*
+ * HQWI has no getter. Read the mode from the EC as the Fn+K handler does.
+ * The event reports performance as 3, but the EC stores it as 0.
+ */
+static int hqwi_get_mode(struct hqwi_data *data)
+{
+	union acpi_object arg = {
+		.integer.type = ACPI_TYPE_INTEGER,
+		.integer.value = EC_FUNR_PERFORMANCE_MODE,
+	};
+	struct acpi_object_list args = { .count = 1, .pointer = &arg };
+	unsigned long long mode;
+	acpi_status status;
+
+	status = acpi_evaluate_integer(data->ec, "FUNR", &args, &mode);
+	if (ACPI_FAILURE(status))
+		return -EIO;
+	if (mode >= ARRAY_SIZE(hqwi_profiles))
+		return -EPROTO;
+
+	return mode;
+}
+
+static int hqwi_set_mode(struct hqwi_data *data, int mode)
+{
+	DEFINE_RAW_FLEX(struct wmi_string, str, chars, 2);
+	struct wmi_buffer in = { .data = str, .length = __struct_size(str) };
+	struct wmi_buffer out;
+	u8 digit = '0' + mode;
+	int ret;
+
+	ret = wmi_string_from_utf8s(str, 2, &digit, 1);
+	if (ret < 0)
+		return ret;
+
+	ret = wmidev_invoke_method(data->wdev, 0, HQWI_SET_PERFORMANCE_MODE,
+				   &in, &out, sizeof(struct wmi_string));
+	if (ret)
+		return ret;
+	kfree(out.data);
+
+	/* WM01 returns the same success string even if it skips the EC write. */
+	ret = hqwi_get_mode(data);
+	if (ret < 0)
+		return ret;
+
+	return ret == mode ? 0 : -EIO;
+}
+
+static int hqwi_profile_get(struct device *dev, enum platform_profile_option *profile)
+{
+	struct hqwi_data *data = dev_get_drvdata(dev);
+	int mode;
+
+	mode = hqwi_get_mode(data);
+	if (mode < 0)
+		return mode;
+
+	*profile = hqwi_profiles[mode];
+	return 0;
+}
+
+static int hqwi_profile_set(struct device *dev, enum platform_profile_option profile)
+{
+	struct hqwi_data *data = dev_get_drvdata(dev);
+	int mode;
+
+	for (mode = 0; mode < ARRAY_SIZE(hqwi_profiles); mode++) {
+		if (hqwi_profiles[mode] == profile)
+			return hqwi_set_mode(data, mode);
+	}
+
+	return -EOPNOTSUPP;
+}
+
+static int hqwi_profile_probe(void *drvdata, unsigned long *choices)
+{
+	int i, ret;
+
+	ret = hqwi_get_mode(drvdata);
+	if (ret < 0)
+		return ret;
+
+	for (i = 0; i < ARRAY_SIZE(hqwi_profiles); i++)
+		set_bit(hqwi_profiles[i], choices);
+
+	return 0;
+}
+
+static const struct platform_profile_ops hqwi_profile_ops = {
+	.probe = hqwi_profile_probe,
+	.profile_get = hqwi_profile_get,
+	.profile_set = hqwi_profile_set,
+};
+
+static int hqwi_profile_notify(struct notifier_block *nb, unsigned long action, void *unused)
+{
+	struct hqwi_data *data = container_of(nb, struct hqwi_data, notifier);
+
+	if (action != BITLAND_NOTIFY_PLATFORM_PROFILE)
+		return NOTIFY_DONE;
+
+	platform_profile_notify(data->pp_dev);
+	return NOTIFY_OK;
+}
+
+static int hqwi_probe(struct wmi_device *wdev, const void *context)
+{
+	struct device *dev = &wdev->dev;
+	struct hqwi_data *data;
+	acpi_handle ec;
+
+	if (!dmi_first_match(hqwi_dmi_table))
+		return -ENODEV;
+
+	ec = ec_get_handle();
+	if (!ec || !acpi_has_method(ec, "ECRD") || !acpi_has_method(ec, "ECWT") ||
+	    !acpi_has_method(ec, "FUNR") || !acpi_has_method(ec, "NTDP"))
+		return -ENODEV;
+
+	data = devm_kzalloc_obj(dev, *data);
+	if (!data)
+		return -ENOMEM;
+
+	data->wdev = wdev;
+	data->ec = ec;
+	data->pp_dev = devm_platform_profile_register(dev, DRV_NAME, data, &hqwi_profile_ops);
+	if (IS_ERR(data->pp_dev))
+		return PTR_ERR(data->pp_dev);
+
+	data->notifier.notifier_call = hqwi_profile_notify;
+	return devm_bitland_mifs_register_notifier(dev, &data->notifier);
+}
+
+static const struct wmi_device_id hqwi_id_table[] = {
+	{ HQWI_GUID },
+	{}
+};
+MODULE_DEVICE_TABLE(wmi, hqwi_id_table);
+
+static struct wmi_driver hqwi_driver = {
+	.no_singleton = true,
+	.driver = {
+		.name = DRV_NAME,
+		.probe_type = PROBE_PREFER_ASYNCHRONOUS,
+	},
+	.id_table = hqwi_id_table,
+	.probe = hqwi_probe,
+};
+module_wmi_driver(hqwi_driver);
+
+MODULE_AUTHOR("Miqi Zhang <tsubakui39@gmail.com>");
+MODULE_DESCRIPTION("Huaqin HQWI platform profile driver");
+MODULE_LICENSE("GPL");
+MODULE_IMPORT_NS("BITLAND_MIFS_WMI");

-- 
2.56.1

