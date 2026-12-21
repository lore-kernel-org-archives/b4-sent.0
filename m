From: Alex Knop <alexknoptech@protonmail.com>
Date: Sun, 20 Dec 2026 19:01:38 -0500
Subject: [PATCH] ACPI: video: Fix dark panel after cold boot on Razer Blade
 15 (2022)
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261220-master-v1-1-211a0831e907@protonmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/6tWKk4tykwtVrJSqFYqSi3LLM7MzwNyDHUUlJIzE
 vPSU3UzU4B8JSMDIzNDIyMD3dzE4pLUIl2z1JQUS6PEZFMLE1MloOKCotS0zAqwQdGxtbUAe/j
 fL1gAAAA=
X-Change-ID: 20261220-master-6edd92ac5845
To: "Rafael J. Wysocki" <rafael@kernel.org>, Len Brown <lenb@kernel.org>
Cc: linux-acpi@vger.kernel.org, platform-driver-x86@vger.kernel.org, 
 ddadap@nvidia.com, Alex Knop <alexknoptech@protonmail.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=openpgp-sha256; l=5022;
 i=alexknoptech@protonmail.com; h=from:subject:message-id;
 bh=4jp6hSckmIQq1tBvS2HvFPpaU+g30NCvwVN/eDV9tUE=;
 b=owGbwMvMwCVWdqXVolfr9V7G02pJDNkaOZmqcyVtly9itODTDGZ2fnBkg+EW81kTe1cLOsqHb
 WfQv8TeUcrCIMbFICumyPLmx0vmNxbeW3mc7l2HmcPKBDKEgYtTACaSf5rhN+uf82VVDQfbfe+t
 fNwjJMcgyVW5aWnvT5uzk7ojWUSmb2RkmJfsKrom+MSZpuYPd+/zb3uT8P7bbWO1K5tb41t4tny
 YxwMA
X-Developer-Key: i=alexknoptech@protonmail.com; a=openpgp;
 fpr=ECF8E903EC384BB50C42DED776D485388D2AEBBD
X-Endpoint-Received: by B4 Relay for alexknoptech@protonmail.com/default with auth_id=1945
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

On the Razer Blade 15 (2022) the internal panel goes dark during early
boot after a cold boot, as soon as the GPU driver loads, and stays dark
until userspace (systemd-backlight) restores a brightness level. With
i915 in the initramfs this hides the LUKS passphrase prompt. Warm
reboots are not affected.

The cause is the firmware's WMI brightness method (\_SB.PC00.AWMI.WMAA).
Querying the brightness source, which nvidia_wmi_ec_supported() does on
the first acpi_video_get_backlight_type() call, is not side-effect free:
the GET also switches the EC to EC brightness control:

    Case (0x02)
    {
        If ((MODF == Zero))
        {
            \_SB.PC00.LPCB.EC0.SCPS |= 0x40
            Return (0x02)
        }

After a cold boot the EC brightness level (EC0.PWMV) is still 0 at this
point, so the backlight turns off. After a warm reboot the EC keeps its
mode and level from the previous boot, so nothing visible happens.

Add a DMI quirk which, once the source query has reported EC control,
sets the EC brightness level to the maximum if it reads back as 0.
Userspace still restores its saved brightness level later as before.

Signed-off-by: Alex Knop <alexknoptech@protonmail.com>
---
Tested on a Razer Blade 15 (2022), BIOS 2.06, with a Fedora 7.3.9
kernel. The LUKS prompt is visible after cold boots, and the EC level
is still restored by systemd-backlight afterwards. ACPI dump and boot
logs available on request.
---
 drivers/acpi/video_detect.c | 71 ++++++++++++++++++++++++++++++++++++++++++++-
 1 file changed, 70 insertions(+), 1 deletion(-)

diff --git a/drivers/acpi/video_detect.c b/drivers/acpi/video_detect.c
index 2050b8ff5..6049a07d8 100644
--- a/drivers/acpi/video_detect.c
+++ b/drivers/acpi/video_detect.c
@@ -77,6 +77,49 @@ find_video(acpi_handle handle, u32 lvl, void *context, void **rv)
 	return AE_OK;
 }
 
+static bool nvidia_wmi_ec_init_level;
+
+static acpi_status nvidia_wmi_ec_level_call(enum wmi_brightness_mode mode,
+					    u32 val, u32 *ret)
+{
+	struct wmi_brightness_args args = {
+		.mode = mode,
+		.val = val,
+	};
+	struct acpi_buffer buf = { (acpi_size)sizeof(args), &args };
+	acpi_status status;
+
+	status = wmi_evaluate_method(WMI_BRIGHTNESS_GUID, 0,
+				     WMI_BRIGHTNESS_METHOD_LEVEL, &buf, &buf);
+	if (ACPI_SUCCESS(status) && ret)
+		*ret = args.ret;
+
+	return status;
+}
+
+/*
+ * On some models querying the brightness source switches the EC to EC
+ * brightness control, while after a cold boot the EC brightness level is
+ * still 0. This turns the panel backlight off until userspace restores a
+ * brightness level, hiding early boot output such as a disk unlock prompt.
+ * Set the level to the maximum when it is 0, as the backlight was on before.
+ */
+static void nvidia_wmi_ec_set_initial_level(void)
+{
+	u32 level, max;
+
+	if (ACPI_FAILURE(nvidia_wmi_ec_level_call(WMI_BRIGHTNESS_MODE_GET, 0,
+						  &level)) || level)
+		return;
+
+	if (ACPI_FAILURE(nvidia_wmi_ec_level_call(WMI_BRIGHTNESS_MODE_GET_MAX_LEVEL,
+						  0, &max)) || !max)
+		return;
+
+	pr_info("ACPI: video: EC backlight level is 0, setting it to %u\n", max);
+	nvidia_wmi_ec_level_call(WMI_BRIGHTNESS_MODE_SET, max, NULL);
+}
+
 static bool nvidia_wmi_ec_supported(void)
 {
 	struct wmi_brightness_args args = {
@@ -96,7 +139,13 @@ static bool nvidia_wmi_ec_supported(void)
 	 * If brightness is handled by the EC then nvidia-wmi-ec-backlight
 	 * should be used, else the GPU driver(s) should be used.
 	 */
-	return args.ret == WMI_BRIGHTNESS_SOURCE_EC;
+	if (args.ret != WMI_BRIGHTNESS_SOURCE_EC)
+		return false;
+
+	if (nvidia_wmi_ec_init_level)
+		nvidia_wmi_ec_set_initial_level();
+
+	return true;
 }
 
 /* Force to use vendor driver when the ACPI device is known to be
@@ -119,6 +168,12 @@ static int video_detect_force_native(const struct dmi_system_id *d)
 	return 0;
 }
 
+static int video_detect_nvidia_wmi_ec_init_level(const struct dmi_system_id *d)
+{
+	nvidia_wmi_ec_init_level = true;
+	return 0;
+}
+
 static int video_detect_portege_r100(const struct dmi_system_id *d)
 {
 	struct pci_dev *dev;
@@ -884,6 +939,20 @@ static const struct dmi_system_id video_detect_dmi_table[] = {
 		},
 	},
 
+	/*
+	 * Models where querying the nvidia-wmi-ec brightness source switches
+	 * the EC to EC brightness control while the EC level is still 0 after
+	 * a cold boot, turning the backlight off.
+	 */
+	{
+	 .callback = video_detect_nvidia_wmi_ec_init_level,
+	 /* Razer Blade 15 (2022) */
+	 .matches = {
+		DMI_MATCH(DMI_SYS_VENDOR, "Razer"),
+		DMI_MATCH(DMI_PRODUCT_NAME, "RZ09-0421"),
+		},
+	},
+
 	/*
 	 * Models which have nvidia-ec-wmi support, but should not use it.
 	 * Note this indicates a likely firmware bug on these models and should

---
base-commit: 87b69755cfd30f028f8f8822a7f1ea88036f7d88
change-id: 20261220-master-6edd92ac5845

Best regards,
-- 
Alex Knop <alexknoptech@protonmail.com>

