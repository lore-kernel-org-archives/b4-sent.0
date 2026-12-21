From: Kristian Pios <kristianism@pm.me>
Date: Tue, 22 Dec 2026 01:33:56 +0800
Subject: [PATCH v2] platform/x86: lenovo-wmi-hotkey-utilities: Add quirk
 for 83AY mic-mute LED
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261222-yoga-13irp8-micmute-led-v2-1-c99ac79ae83b@pm.me>
X-B4-Tracking: v=1; b=H4sIAANjKWsC/yXMyw6CMBBG4Vchs3YSmVqjvophQctfHCOXtGA0h
 Hen6PJbnLNQQlQkuhULRbw16dBnyKEg/6j7FqxNNslRzqWI8Hdoay6NxvHCnfpunsAvNAxrgrX
 OXF04Ua7HiKCf3/le/Z1m94Sf9h2t6wbJlxGTewAAAA==
X-Change-ID: 20261222-yoga-13irp8-micmute-led-e53f55b39bf4
To: Jackie Dong <xy-jackie@139.com>, 
 Mark Pearson <mpearson-lenovo@squebb.ca>, 
 "Derek J. Clark" <derekjohn.clark@gmail.com>, Rong Zhang <i@rong.moe>
Cc: Hans de Goede <hansg@kernel.org>, 
 =?utf-8?q?Ilpo_J=C3=A4rvinen?= <ilpo.jarvinen@linux.intel.com>, 
 platform-driver-x86@vger.kernel.org, linux-kernel@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797874435; l=5414;
 i=kristianism@pm.me; s=default; h=from:subject:message-id;
 bh=JRqm+qZUY+Nq/lwLgL5NLjGIU3VAwSkstwl7GNtqu7c=;
 b=G0HjIJ/7YASerp6kiWpZ1m2hhwKWFxoibINF4f4kb9mHRr48/ftcLVYqs9hxA7y+qR+IOoUWr
 556fd20w4fBDEvZxF7O0kCC+r9rSGQqWZ0TGNHvz4xqCNPMsrjJG5T+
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

Co-developed-by: Rong Zhang <i@rong.moe>
Signed-off-by: Rong Zhang <i@rong.moe>
Signed-off-by: Kristian Pios <kristianism@pm.me>
---
Thanks for the review, Rong. Changes in v2:
- Add the LENOVO driver maintainers to To/Cc.
- Use Kristian Pios as the full sign-off name.
- Include linux/bits.h for BIT().
- Rework force_led_version handling and reverse-xmas-tree ordering.
- Add Rong Zhang's Co-developed-by tag.
- Add in-kernel runtime test results.

Testing:
- Tested on Lenovo Yoga Slim 7 Carbon 13IRP8 (DMI 83AY), BIOS LDCN22WW,
  Linux 7.0.0-44-generic, with Secure Boot enabled and the MOK signing
  key enrolled. The test build uses the 7.0 devm_kzalloc equivalent
  because the running headers predate devm_kzalloc_obj.
- Loaded the patched module over the stock driver: platform::micmute was
  registered, PipeWire mute/unmute toggled the LED through ALSA numid 42
  and the audio-micmute trigger, and dmesg showed no ACPI/WMI errors.
- Ran an s2idle suspend/resume cycle with rtcwake: LED state survived,
  and mute/unmute still updated the LED afterward.
- Restored the stock module after testing.

Link: https://lore.kernel.org/all/20261218-yoga-13irp8-micmute-led-v1-1-e1994feb72f2@pm.me/
---
 drivers/platform/x86/lenovo/wmi-hotkey-utilities.c | 33 +++++++++++++++++++++-
 1 file changed, 32 insertions(+), 1 deletion(-)

diff --git a/drivers/platform/x86/lenovo/wmi-hotkey-utilities.c b/drivers/platform/x86/lenovo/wmi-hotkey-utilities.c
index b3a2549..b48c1da 100644
--- a/drivers/platform/x86/lenovo/wmi-hotkey-utilities.c
+++ b/drivers/platform/x86/lenovo/wmi-hotkey-utilities.c
@@ -5,9 +5,11 @@
  *  Copyright (C) 2025	Lenovo
  */
 
+#include <linux/bits.h>
 #include <linux/cleanup.h>
 #include <linux/dev_printk.h>
 #include <linux/device.h>
+#include <linux/dmi.h>
 #include <linux/leds.h>
 #include <linux/module.h>
 #include <linux/wmi.h>
@@ -42,9 +44,29 @@ enum hotkey_set_feature {
 
 #define LSH_ACPI_LED_MAX 2
 
+/*
+ * The Lenovo Yoga Slim 7 Carbon 13IRP8 (83AY) implements the mic-mute LED
+ * through the WMI SET_FEATURE command, but returns 0 from GET_SUPPORT for
+ * the mic-mute LED version query.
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
@@ -100,6 +122,7 @@ static int lenovo_super_hotkey_wmi_led_init(enum mute_led_type led_type, struct
 	struct lenovo_super_hotkey_wmi_private *wpriv = dev_get_drvdata(dev);
 	struct acpi_buffer output = { ACPI_ALLOCATE_BUFFER, NULL };
 	struct acpi_buffer input;
+	int force_led_version = 0;
 	int led_version, err = 0;
 	unsigned int wmiarg;
 	acpi_status status;
@@ -107,6 +130,8 @@ static int lenovo_super_hotkey_wmi_led_init(enum mute_led_type led_type, struct
 	switch (led_type) {
 	case MIC_MUTE:
 		wmiarg = WMI_LUD_GET_MICMUTE_LED_VER;
+		if (wpriv->quirks & LSH_QUIRK_MICMUTE_LED)
+			force_led_version = WMI_LUD_SUPPORT_MICMUTE_LED_VER;
 		break;
 	case AUDIO_MUTE:
 		wmiarg = WMI_LUD_GET_AUDIOMUTE_LED_VER;
@@ -131,10 +156,11 @@ static int lenovo_super_hotkey_wmi_led_init(enum mute_led_type led_type, struct
 	 * Output parameters define: 0 means mute LED is not supported, Non-zero means
 	 * mute LED can be supported.
 	 */
+	if (led_version == 0)
+		led_version = force_led_version;
 	if (led_version == 0)
 		return 0;
 
-
 	switch (led_type) {
 	case MIC_MUTE:
 		if (led_version != WMI_LUD_SUPPORT_MICMUTE_LED_VER) {
@@ -190,11 +216,16 @@ static int lenovo_super_hotkey_wmi_leds_setup(struct device *dev)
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
base-commit: b066eaaed50ccb04e93a71a1e5015d50a3fd8fbf
change-id: 20261222-yoga-13irp8-micmute-led-e53f55b39bf4

Best regards,
--  
Kristian Pios <kristianism@pm.me>

