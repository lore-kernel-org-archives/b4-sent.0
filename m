From: Kristian <kristianism@pm.me>
Date: Fri, 18 Dec 2026 17:47:17 +0800
Subject: [PATCH] platform/x86: lenovo-wmi-hotkey-utilities: Add quirk for
 83AY mic-mute LED
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261218-yoga-13irp8-micmute-led-v1-1-e1994feb72f2@pm.me>
X-B4-Tracking: v=1; b=H4sIACUBJWsC/yXMTQqDMBBA4avIrDvQiShTryJdpMlop9QfEi2Ke
 HejXX6L9zaIElQiVNkGQX4adegT6JaBe9u+FVSfDOZuSjLEuA6tRco1jIydum6eBL/ikRz7gos
 HebaQ6jFIo8t1rp9/x/n1ETedO9j3A77lqIF7AAAA
X-Change-ID: 20261218-yoga-13irp8-micmute-led-1c8d58591d8a
To: Jackie Dong <xy-jackie@139.com>
Cc: Hans de Goede <hansg@kernel.org>, 
 =?utf-8?q?Ilpo_J=C3=A4rvinen?= <ilpo.jarvinen@linux.intel.com>, 
 platform-driver-x86@vger.kernel.org, linux-kernel@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797587237; l=4799;
 i=kristianism@pm.me; s=default; h=from:subject:message-id;
 bh=xh1mJgfmeX1YnldoO+8BqtzKHAsqtkk5tWL9Wz+rJHU=;
 b=1SxPPKIXJTQAAvLihhN95/3ybZPaSgiEyB804nOEt2jHxgQQV4QQYjNUkM41kFl9nqc+JLQT1
 yUb8XeAxckCCVbjk/dYga0Raw+yhn7Z5Sd9f33YqJzquREJC69quPtS
X-Developer-Key: i=kristianism@pm.me; a=ed25519;
 pk=oREU8V9BgqmHD83SZ3Lr1E/NVgJpglUX5IWjxIkgBjo=
X-Endpoint-Received: by B4 Relay for kristianism@pm.me/default with auth_id=1922
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The Lenovo Yoga Slim 7 Carbon 13IRP8 (DMI product name 83AY) has a
microphone mute LED controlled through the Lenovo Utility Data WMI
SET_FEATURE command. The ACPI WMSK method implements SET_FEATURE ids
1 and 2 as SGOV(0x09070015, 0) and SGOV(0x09070015, 1), which drive
PCH GPIO line 661 (pin IMGCLKOUT_2, active low).

However, the firmware's GET_SUPPORT response for the mic-mute LED
version query (20) is 0, so the driver treats the LED as unsupported
and does not register platform::micmute. Toggling the GPIO directly
confirms that it drives the mic-mute LED.

Add a DMI quirk for 83AY to register the mic-mute LED despite the
zero version response. The existing SET_FEATURE path then lets the
audio-micmute LED trigger control the hardware.

Signed-off-by: Kristian <kristianism@pm.me>
---
Add a DMI quirk for the Lenovo Yoga Slim 7 Carbon 13IRP8 (83AY) so the
mic-mute LED is registered even though the firmware returns 0 from the
mic-mute LED version GET_SUPPORT query.

Testing notes:
- Verified on Lenovo Yoga Slim 7 Carbon 13IRP8, BIOS LDCN22WW,
  Linux 7.0.0-44-generic.
- The LED is on PCH GPIO 661 (pin IMGCLKOUT_2). Exporting gpio661 and
  writing 0 lit the LED; writing 1 turned it off. The pin was restored
  to value 1.
- PipeWire source mute toggles ALSA numid 42 (Dmic0 Capture Switch),
  which /sys/class/sound/ctl-led/mic/card0/list binds to the
  audio-micmute trigger.
- The patched module path was not executed in-kernel because Secure
  Boot lockdown rejects unsigned modules on this machine. The change
  was compile-tested against the running 7.0 headers and passes
  checkpatch.
---
 drivers/platform/x86/lenovo/wmi-hotkey-utilities.c | 36 ++++++++++++++++++++--
 1 file changed, 33 insertions(+), 3 deletions(-)

diff --git a/drivers/platform/x86/lenovo/wmi-hotkey-utilities.c b/drivers/platform/x86/lenovo/wmi-hotkey-utilities.c
index b3a2549..2967eb0 100644
--- a/drivers/platform/x86/lenovo/wmi-hotkey-utilities.c
+++ b/drivers/platform/x86/lenovo/wmi-hotkey-utilities.c
@@ -8,6 +8,7 @@
 #include <linux/cleanup.h>
 #include <linux/dev_printk.h>
 #include <linux/device.h>
+#include <linux/dmi.h>
 #include <linux/leds.h>
 #include <linux/module.h>
 #include <linux/wmi.h>
@@ -42,9 +43,29 @@ enum hotkey_set_feature {
 
 #define LSH_ACPI_LED_MAX 2
 
+/*
+ * Firmware on some Ideapad models implements the mic-mute LED through the
+ * WMI SET_FEATURE command, but returns 0 from GET_SUPPORT for the mic-mute
+ * LED version query.
+ */
+#define LSH_QUIRK_MICMUTE_LED	BIT(0)
+
+static const struct dmi_system_id lsh_wmi_dmi_quirks[] = {
+	{
+		/* Lenovo Yoga Slim 7 Carbon 13IRP8 */
+		.matches = {
+			DMI_MATCH(DMI_SYS_VENDOR, "LENOVO"),
+			DMI_MATCH(DMI_PRODUCT_NAME, "83AY"),
+		},
+		.driver_data = (void *)LSH_QUIRK_MICMUTE_LED,
+	},
+	{}
+};
+
 struct lenovo_super_hotkey_wmi_private {
 	struct led_classdev cdev[LSH_ACPI_LED_MAX];
 	struct wmi_device *led_wdev;
+	unsigned long quirks;
 };
 
 enum mute_led_type {
@@ -102,6 +123,7 @@ static int lenovo_super_hotkey_wmi_led_init(enum mute_led_type led_type, struct
 	struct acpi_buffer input;
 	int led_version, err = 0;
 	unsigned int wmiarg;
+	bool force_micmute_led;
 	acpi_status status;
 
 	switch (led_type) {
@@ -131,13 +153,16 @@ static int lenovo_super_hotkey_wmi_led_init(enum mute_led_type led_type, struct
 	 * Output parameters define: 0 means mute LED is not supported, Non-zero means
 	 * mute LED can be supported.
 	 */
-	if (led_version == 0)
-		return 0;
+	force_micmute_led = led_type == MIC_MUTE && led_version == 0 &&
+			    (wpriv->quirks & LSH_QUIRK_MICMUTE_LED);
 
+	if (led_version == 0 && !force_micmute_led)
+		return 0;
 
 	switch (led_type) {
 	case MIC_MUTE:
-		if (led_version != WMI_LUD_SUPPORT_MICMUTE_LED_VER) {
+		if (led_version != WMI_LUD_SUPPORT_MICMUTE_LED_VER &&
+		    !force_micmute_led) {
 			pr_warn("The MIC_MUTE LED of this device isn't supported.\n");
 			return 0;
 		}
@@ -190,11 +215,16 @@ static int lenovo_super_hotkey_wmi_leds_setup(struct device *dev)
 static int lenovo_super_hotkey_wmi_probe(struct wmi_device *wdev, const void *context)
 {
 	struct lenovo_super_hotkey_wmi_private *wpriv;
+	const struct dmi_system_id *dmi_id;
 
 	wpriv = devm_kzalloc_obj(&wdev->dev, *wpriv);
 	if (!wpriv)
 		return -ENOMEM;
 
+	dmi_id = dmi_first_match(lsh_wmi_dmi_quirks);
+	if (dmi_id)
+		wpriv->quirks = (unsigned long)dmi_id->driver_data;
+
 	dev_set_drvdata(&wdev->dev, wpriv);
 	wpriv->led_wdev = wdev;
 	return lenovo_super_hotkey_wmi_leds_setup(&wdev->dev);

---
base-commit: 93204efc930bd7e1d6c4ac323e77b7d1bd856023
change-id: 20261218-yoga-13irp8-micmute-led-1c8d58591d8a

Best regards,
--  
Kristian <kristianism@pm.me>

