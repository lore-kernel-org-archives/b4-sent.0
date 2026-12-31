From: Jiatao Shen <qq2524715857@gmail.com>
Date: Fri, 01 Jan 2027 04:00:15 +0800
Subject: [PATCH v2 3/3] platform/x86: bitland-mifs-wmi: add EC keyboard
 backlight support on TM2107
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270101-b4-tm2107-v2-v2-3-61f924defe97@gmail.com>
References: <20270101-b4-tm2107-v2-v2-0-61f924defe97@gmail.com>
In-Reply-To: <20270101-b4-tm2107-v2-v2-0-61f924defe97@gmail.com>
To: Mingyou Chen <qby140326@gmail.com>, 
 Ilya Gladyshev <ilya.gladyshev@linux.dev>, Hans de Goede <hansg@kernel.org>, 
 =?utf-8?q?Ilpo_J=C3=A4rvinen?= <ilpo.jarvinen@linux.intel.com>
Cc: Matias Civadda <matias.civadda2342001@gmail.com>, 
 platform-driver-x86@vger.kernel.org, Jiatao Shen <qq2524715857@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798747212; l=14071;
 i=qq2524715857@gmail.com; s=20261231; h=from:subject:message-id;
 bh=gWsas/repWS9w/cJBQePS2TsBVJK/hv8Kb0CAgE5TWE=;
 b=cgabRurzISWoiHWcLhXG+6kha+76l/gxnQCZiQ3iABkcfsOZmMHC/p59wqCYh8U3ucP80CMDp
 nAfHb1j4KsdDaSuAQ/M46SDmKMxamS1aZaop26TcU11gOXaEcVZss/C
X-Developer-Key: i=qq2524715857@gmail.com; a=ed25519;
 pk=k8NTtf5jd3wGCxmLoIfVpRGejbu2lFbrCMZrMtodEDY=
X-Endpoint-Received: by B4 Relay for qq2524715857@gmail.com/20261231 with auth_id=2067
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

On the AMD TIMI Redmi Book Pro 14 2022 (TM2107, BIOS RMARB4B0P*), MIFS
WMI function 0x1200 (WMI_FN_RGB_KB_BRIGHTNESS) is not implemented by
the firmware, so no keyboard backlight LED is registered, and the F10
backlight key only produces WMI event 0x05.

The backlight level lives in the low nibble of EC RAM offset 0x12,
declared in the DSDT EC0 ERAM OperationRegion as KBBL (4 bits, followed
by KBPM, KBRV and KBMD in the same byte). Disassembly of the EC firmware
(A28S_P_111) shows:
- KBBL (bits 0..3) drives the backlight PWM:
  - 0x08: off
  - 0x02: low (50% duty)
  - 0x04: high (100% duty)
  - 0x01: auto (EC follows the ambient light sensor)
- F10 cycles auto -> low -> high -> off in KBBL (preserving bits 4..7)
  and raises WMI event 0x05, whose payload SSDT7 derives from KBBL
  (0x80, 0x05, 0x0a, 0x00).
- KBPM (bit 4) and KBRV (bits 5..6) are unused in both DSDT and EC
  firmware; KBMD (bit 7) is only read at runtime by the EC (to skip the
  backlight idle timeout while on AC) and never modified by the EC
  after initialization, so preserving bits 4..7 on ec_read()/ec_write()
  does not race with runtime EC updates.

Expose it the way thinkpad_acpi exposes its keyboard backlight since
commit 98cb5733b225 ("platform/x86: thinkpad_acpi: Add a keyboard
backlight auto-mode trigger"):
- an LED class device with max_brightness 2 (off, low, high);
- the auto mode as a private hardware-control trigger,
  "bitland-kbd-auto": while it is active, reading brightness returns
  -ENODATA, and writing a brightness leaves auto mode;
- on WMI event 0x05, read KBBL back, report the new level through
  brightness_hw_changed and, with CONFIG_LEDS_TRIGGERS_HW_CHANGED,
  switch the trigger in or out when F10 enters or leaves auto mode;
- if the EC is already in auto mode at probe, make the trigger the
  default one.

Only the ACPI-declared EC region is accessed, through ec_read() and
ec_write(), and bits 4..7 are preserved. The backend is used only with
the RMARB4B0P DMI entry, and only after a probe-time consistency check
verifies that \_SB.PCI0.LPC0.EC0.KBBL exists, matches
ec_read(0x12) & 0x0f, and holds one of the four known levels; otherwise
the WMI path is kept.

Do not set LED_CORE_SUSPENDRESUME for this backend: the LED core would
write brightness 0 on suspend and the cached brightness on resume,
silently leaving auto mode while the trigger stays attached. Restore the
cached EC level on resume instead, as thinkpad_acpi does.

Select LEDS_TRIGGERS in Kconfig for the auto-mode trigger.

Tested on TIMI Redmi Book Pro 14 2022 (Ryzen 7 6800H, TM2107, BIOS
RMARB4B0P1111, EC 1.17):
- probe-time ACPI KBBL vs ec_read(0x12) consistency check succeeds;
- brightness 0/1/2 writes KBBL 0x08/0x02/0x04, the upper bits (0x80)
  stay intact; larger values are clamped to 2 by the LED core;
- writing "bitland-kbd-auto" to trigger writes KBBL 0x01 and brightness
  reads return -ENODATA; writing a brightness or "none" leaves auto mode;
- F10 cycling: brightness_hw_changed follows (1, 2, 0), and the trigger
  switches to bitland-kbd-auto when the EC enters auto mode and back to
  none when it leaves it (CONFIG_LEDS_TRIGGERS_HW_CHANGED=y);
- loading the driver with the EC already in auto mode selects the
  trigger by default;
- s2idle suspend/resume (rtcwake -m mem): both manual brightness 2
  (KBBL 0x04) and auto mode (KBBL 0x01, trigger [bitland-kbd-auto])
  are preserved intact across suspend and resume;
- platform_profile and the WMI hotkeys are unaffected.

Note: Developed with Google Antigravity (Gemini) assistance (ACPI/EC
firmware analysis, patch drafting, and review); all changes were
reviewed, built, and tested on hardware by the submitter.

Signed-off-by: Jiatao Shen <qq2524715857@gmail.com>
---
 drivers/platform/x86/Kconfig            |   1 +
 drivers/platform/x86/bitland-mifs-wmi.c | 250 +++++++++++++++++++++++++++++++-
 2 files changed, 249 insertions(+), 2 deletions(-)

diff --git a/drivers/platform/x86/Kconfig b/drivers/platform/x86/Kconfig
index e30ef9a..1f3ddf4 100644
--- a/drivers/platform/x86/Kconfig
+++ b/drivers/platform/x86/Kconfig
@@ -118,6 +118,7 @@ config BITLAND_MIFS_WMI
 	depends on LEDS_CLASS
 	depends on POWER_SUPPLY
 	default REDMI_WMI if REDMI_WMI
+	select LEDS_TRIGGERS
 	select PLATFORM_PROFILE
 	select INPUT_SPARSEKMAP
 	help
diff --git a/drivers/platform/x86/bitland-mifs-wmi.c b/drivers/platform/x86/bitland-mifs-wmi.c
index af8b738..686672e 100644
--- a/drivers/platform/x86/bitland-mifs-wmi.c
+++ b/drivers/platform/x86/bitland-mifs-wmi.c
@@ -25,6 +25,7 @@
 #include <linux/kernel.h>
 #include <linux/leds.h>
 #include <linux/limits.h>
+#include <linux/lockdep.h>
 #include <linux/module.h>
 #include <linux/notifier.h>
 #include <linux/platform_profile.h>
@@ -47,7 +48,18 @@
 #define BITLAND_MIFS_GUID	"B60BFB48-3E5B-49E4-A0E9-8CFFE1B3434B"
 #define BITLAND_EVENT_GUID	"46C93E13-EE9B-4262-8488-563BCA757FEF"
 
+#define TM2107_EC_KBBL_REG	0x12
 #define TM2107_EC_STNM_REG	0x7e
+
+/* Keyboard backlight levels in the low nibble of ERAM.KBBL */
+#define TM2107_KBBL_MASK	GENMASK(3, 0)
+#define TM2107_KBBL_AUTO	0x01
+#define TM2107_KBBL_LOW		0x02
+#define TM2107_KBBL_HIGH	0x04
+#define TM2107_KBBL_OFF		0x08
+
+#define TM2107_KBD_AUTO_TRIGGER	"bitland-kbd-auto"
+#define TM2107_ACPI_KBBL	"\\_SB.PCI0.LPC0.EC0.KBBL"
 #define TM2107_FUNR_STNM	0x16
 #define TM2107_STNM_DEFAULT	0
 #define TM2107_STNM_BALANCED	1
@@ -112,6 +124,7 @@ struct bitland_mifs_quirks {
 	bool return_code_at_end;
 	bool skip_ac_type_check;
 	bool ec_acpi_profile;
+	bool ec_kbd_backlight;
 };
 
 static const struct bitland_profile_entry default_profile_entries[] = {
@@ -152,6 +165,7 @@ static const struct bitland_mifs_quirks tm2107_amd_quirks = {
 	.return_code_at_end = true,
 	.skip_ac_type_check = true,
 	.ec_acpi_profile = true,
+	.ec_kbd_backlight = true,
 };
 
 static const struct bitland_profile_entry tm2135_profile_entries[] = {
@@ -346,6 +360,9 @@ struct bitland_mifs_wmi_data {
 	bool has_kb_mode;
 	bool has_fan_boost;
 	bool use_ec_profile;
+	bool use_ec_kbd_led;
+	u8 kbd_ec_level;		/* Cached KBBL level, protected by lock */
+	struct led_trigger kbd_auto_trigger;
 };
 
 static int bitland_mifs_wmi_call(struct bitland_mifs_wmi_data *data,
@@ -490,6 +507,218 @@ static int tm2107_ec_profile_set(struct bitland_mifs_wmi_data *data, u8 val)
 	return 0;
 }
 
+static bool tm2107_kbbl_level_valid(u8 level)
+{
+	switch (level) {
+	case TM2107_KBBL_AUTO:
+	case TM2107_KBBL_LOW:
+	case TM2107_KBBL_HIGH:
+	case TM2107_KBBL_OFF:
+		return true;
+	default:
+		return false;
+	}
+}
+
+static int tm2107_ec_kbd_get_level(u8 *level)
+{
+	u8 val;
+	int ret;
+
+	ret = ec_read(TM2107_EC_KBBL_REG, &val);
+	if (ret)
+		return ret;
+
+	val &= TM2107_KBBL_MASK;
+	if (!tm2107_kbbl_level_valid(val))
+		return -EPROTO;
+
+	*level = val;
+	return 0;
+}
+
+static bool tm2107_ec_kbd_supported(u8 *level)
+{
+	unsigned long long acpi_val;
+	acpi_handle handle;
+	u8 ec_val;
+
+	if (ACPI_FAILURE(acpi_get_handle(NULL, TM2107_ACPI_KBBL, &handle)))
+		return false;
+
+	if (ACPI_FAILURE(acpi_evaluate_integer(handle, NULL, NULL, &acpi_val)))
+		return false;
+
+	if (tm2107_ec_kbd_get_level(&ec_val))
+		return false;
+
+	if (acpi_val != ec_val)
+		return false;
+
+	*level = ec_val;
+	return true;
+}
+
+static int tm2107_ec_kbd_set_level(struct bitland_mifs_wmi_data *data, u8 level)
+{
+	u8 val;
+	int ret;
+
+	lockdep_assert_held(&data->lock);
+
+	/* KBBL shares its byte with KBPM, KBRV and KBMD; preserve them */
+	ret = ec_read(TM2107_EC_KBBL_REG, &val);
+	if (ret)
+		return ret;
+
+	ret = ec_write(TM2107_EC_KBBL_REG, (val & ~TM2107_KBBL_MASK) | level);
+	if (ret)
+		return ret;
+
+	data->kbd_ec_level = level;
+	return 0;
+}
+
+/* LED brightness 0, 1, 2 -> KBBL level */
+static const u8 tm2107_kbbl_levels[] = {
+	TM2107_KBBL_OFF,
+	TM2107_KBBL_LOW,
+	TM2107_KBBL_HIGH,
+};
+
+static enum led_brightness tm2107_kbbl_to_brightness(u8 level)
+{
+	switch (level) {
+	case TM2107_KBBL_LOW:
+		return 1;
+	case TM2107_KBBL_HIGH:
+		return 2;
+	default:
+		/* Auto mode is not a brightness level; report it as off. */
+		return LED_OFF;
+	}
+}
+
+static int tm2107_kbd_led_set(struct led_classdev *led_cdev,
+			      enum led_brightness value)
+{
+	struct bitland_mifs_wmi_data *data =
+		container_of(led_cdev, struct bitland_mifs_wmi_data, kbd_led);
+	unsigned int idx = value;
+
+	if (idx >= ARRAY_SIZE(tm2107_kbbl_levels))
+		return -EINVAL;
+
+	guard(mutex)(&data->lock);
+
+	return tm2107_ec_kbd_set_level(data, tm2107_kbbl_levels[idx]);
+}
+
+static enum led_brightness tm2107_kbd_led_get(struct led_classdev *led_cdev)
+{
+	struct bitland_mifs_wmi_data *data =
+		container_of(led_cdev, struct bitland_mifs_wmi_data, kbd_led);
+	u8 level;
+
+	guard(mutex)(&data->lock);
+
+	if (tm2107_ec_kbd_get_level(&level))
+		return LED_OFF;
+
+	return tm2107_kbbl_to_brightness(level);
+}
+
+static struct led_hw_trigger_type tm2107_kbd_auto_trigger_type;
+
+static int tm2107_kbd_auto_trigger_activate(struct led_classdev *led_cdev)
+{
+	struct bitland_mifs_wmi_data *data =
+		container_of(led_cdev, struct bitland_mifs_wmi_data, kbd_led);
+
+	guard(mutex)(&data->lock);
+
+	return tm2107_ec_kbd_set_level(data, TM2107_KBBL_AUTO);
+}
+
+static bool tm2107_kbd_auto_trigger_hw_offloaded(struct led_classdev *led_cdev)
+{
+	struct bitland_mifs_wmi_data *data =
+		container_of(led_cdev, struct bitland_mifs_wmi_data, kbd_led);
+
+	guard(mutex)(&data->lock);
+
+	return data->kbd_ec_level == TM2107_KBBL_AUTO;
+}
+
+/* Called on WMI_EVENT_KBD_BRIGHTNESS, after the EC has changed KBBL */
+static void tm2107_kbd_notify_change(struct bitland_mifs_wmi_data *data)
+{
+	struct led_classdev *led_cdev = &data->kbd_led;
+	bool was_auto, is_auto;
+	u8 level;
+
+	guard(mutex)(&data->lock);
+
+	if (tm2107_ec_kbd_get_level(&level))
+		return;
+
+	/* Ignore events that do not change the level */
+	if (level == data->kbd_ec_level)
+		return;
+
+	was_auto = data->kbd_ec_level == TM2107_KBBL_AUTO;
+	is_auto = level == TM2107_KBBL_AUTO;
+	data->kbd_ec_level = level;
+
+	if (is_auto != was_auto && led_cdev->hw_control_trigger)
+		led_trigger_notify_hw_control_changed(led_cdev, is_auto);
+
+	led_classdev_notify_brightness_hw_changed(led_cdev,
+						  tm2107_kbbl_to_brightness(level));
+}
+
+static int tm2107_kbd_led_register(struct bitland_mifs_wmi_data *data,
+				   struct led_init_data *init_data)
+{
+	struct led_classdev *led_cdev = &data->kbd_led;
+	struct device *dev = &data->wdev->dev;
+	int ret;
+
+	led_cdev->max_brightness = ARRAY_SIZE(tm2107_kbbl_levels) - 1;
+	led_cdev->brightness_set_blocking = tm2107_kbd_led_set;
+	led_cdev->brightness_get = tm2107_kbd_led_get;
+	led_cdev->brightness = tm2107_kbbl_to_brightness(data->kbd_ec_level);
+	/*
+	 * No LED_CORE_SUSPENDRESUME: the LED core would write brightness 0
+	 * on suspend and the cached brightness on resume, silently leaving
+	 * auto mode with the trigger still attached. The cached EC level is
+	 * restored on resume instead.
+	 */
+	led_cdev->flags = LED_BRIGHT_HW_CHANGED | LED_REJECT_NAME_CONFLICT;
+
+	data->kbd_auto_trigger.name = TM2107_KBD_AUTO_TRIGGER;
+	data->kbd_auto_trigger.trigger_type = &tm2107_kbd_auto_trigger_type;
+	data->kbd_auto_trigger.activate = tm2107_kbd_auto_trigger_activate;
+	data->kbd_auto_trigger.hw_offloaded = tm2107_kbd_auto_trigger_hw_offloaded;
+
+	ret = devm_led_trigger_register(dev, &data->kbd_auto_trigger);
+	if (ret) {
+		/* Basic backlight control keeps working without auto mode */
+		dev_warn(dev, "keyboard backlight auto-mode trigger unavailable: %d\n",
+			 ret);
+	} else {
+		led_cdev->flags |= LED_TRIG_HW_CHANGED;
+		led_cdev->trigger_type = &tm2107_kbd_auto_trigger_type;
+		led_cdev->hw_control_trigger = data->kbd_auto_trigger.name;
+
+		/* F10 also works before the driver is loaded */
+		if (data->kbd_ec_level == TM2107_KBBL_AUTO)
+			led_cdev->default_trigger = data->kbd_auto_trigger.name;
+	}
+
+	return devm_led_classdev_register_ext(dev, led_cdev, init_data);
+}
+
 static int laptop_profile_get(struct device *dev,
 			      enum platform_profile_option *profile)
 {
@@ -703,6 +932,14 @@ static int bitland_mifs_wmi_resume(struct device *dev)
 	struct bitland_mifs_wmi_data *data = dev_get_drvdata(dev);
 	int ret;
 
+	if (data->use_ec_kbd_led) {
+		guard(mutex)(&data->lock);
+
+		ret = tm2107_ec_kbd_set_level(data, data->kbd_ec_level);
+		if (ret)
+			dev_warn(dev, "Failed to restore keyboard backlight: %d\n", ret);
+	}
+
 	/* Skip event device, or nothing was saved on suspend */
 	if (!data->pp_dev || !data->profile_saved)
 		return 0;
@@ -1100,7 +1337,9 @@ static int bitland_notifier_callback(struct notifier_block *nb,
 
 	switch (action) {
 	case BITLAND_NOTIFY_KBD_BRIGHTNESS:
-		if (data_ctx->kbd_led.dev) {
+		if (data_ctx->use_ec_kbd_led) {
+			tm2107_kbd_notify_change(data_ctx);
+		} else if (data_ctx->kbd_led.dev) {
 			brightness = data;
 			led_classdev_notify_brightness_hw_changed(&data_ctx->kbd_led,
 								  *brightness);
@@ -1235,7 +1474,14 @@ static int bitland_mifs_wmi_probe(struct wmi_device *wdev, const void *context)
 	}
 
 	/* Register keyboard LED only when supported by firmware */
-	if (bitland_mifs_fn_supported(drv_data, WMI_FN_RGB_KB_BRIGHTNESS)) {
+	if (drv_data->quirks->ec_kbd_backlight &&
+	    tm2107_ec_kbd_supported(&drv_data->kbd_ec_level)) {
+		ret = tm2107_kbd_led_register(drv_data, &init_data);
+		if (ret)
+			return ret;
+
+		drv_data->use_ec_kbd_led = true;
+	} else if (bitland_mifs_fn_supported(drv_data, WMI_FN_RGB_KB_BRIGHTNESS)) {
 		drv_data->kbd_led.max_brightness = 3;
 		drv_data->kbd_led.brightness_set_blocking = laptop_kbd_led_set;
 		drv_data->kbd_led.brightness_get = laptop_kbd_led_get;

-- 
2.98.0

