From: Jiatao Shen <qq2524715857@gmail.com>
Date: Fri, 01 Jan 2027 04:00:14 +0800
Subject: [PATCH v2 2/3] platform/x86: bitland-mifs-wmi: use EC/ACPI thermal
 profile backend on TM2107
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270101-b4-tm2107-v2-v2-2-61f924defe97@gmail.com>
References: <20270101-b4-tm2107-v2-v2-0-61f924defe97@gmail.com>
In-Reply-To: <20270101-b4-tm2107-v2-v2-0-61f924defe97@gmail.com>
To: Mingyou Chen <qby140326@gmail.com>, 
 Ilya Gladyshev <ilya.gladyshev@linux.dev>, Hans de Goede <hansg@kernel.org>, 
 =?utf-8?q?Ilpo_J=C3=A4rvinen?= <ilpo.jarvinen@linux.intel.com>
Cc: Matias Civadda <matias.civadda2342001@gmail.com>, 
 platform-driver-x86@vger.kernel.org, Jiatao Shen <qq2524715857@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798747212; l=10917;
 i=qq2524715857@gmail.com; s=20261231; h=from:subject:message-id;
 bh=r1KI/jqLLId2+/mic408CJ1LYdebxLCtnq3KDs1e7Uo=;
 b=X/vLZpxb1UtXdn+6TFcNTfitSV5GcNnSmLjNWO55BrtjSCeNPBb1d//hJCiQHJ8uruH2xR3Lh
 lOWEztxApYqA7/HPlbOvnLtKVdAtJS+yRrR9QJUPLQPOah8Mrl6z1Wr
X-Developer-Key: i=qq2524715857@gmail.com; a=ed25519;
 pk=k8NTtf5jd3wGCxmLoIfVpRGejbu2lFbrCMZrMtodEDY=
X-Endpoint-Received: by B4 Relay for qq2524715857@gmail.com/20261231 with auth_id=2067
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Commit da028623c2a7 ("platform/x86: bitland-mifs-wmi: Fix TM2107 profile
handling") fixed MIFS return_code_at_end parsing on the TIMI Redmi Book
Pro 14 2022 (TM2107), allowing WMI function 0x0800
(WMI_FN_SYSTEM_PER_MODE) to return 0x8000 instead of -EIO.

However, live power measurements and inspection of the official
RMARB4B0P1111 BIOS SMM modules and ACPI tables show that WMI 0x0800 does
not actually control runtime thermal/power limits on this firmware:
- In OemWMISmmCallback.efi, 0xFB00/0x0800 writes 0/1/2 to offset 0x24F
  of the UEFI Setup NVRAM variable (causing unnecessary SPI flash writes
  on every toggle), calls OemOdmSmmService[+0x60], ignores its return
  status, and unconditionally returns 0x8000.
- In OemODMSmmServiceDriver.efi (protocol GUID
  d6ca51d1-6e56-4359-9aca-663a247d39cd), +0x60 (and +0x68..+0x88) are
  stubbed to return EFI_UNSUPPORTED.
- Consequently, changing profiles via WMI leaves the real APU wattage
  unchanged and out of sync with Fn+K.

In DSDT and SSDT7 (XMCC2107), runtime thermal profiles are implemented
via EC RAM offset 0x7E (ERAM.STNM, a dedicated 8-bit field) and ACPI
\_SB.PCI0.LPC0.EC0.HPTC():
- 2 = low-power   (HAC1 -> SDTP: STPL 15W, SPPT 20W, FPPT 35W)
- 1 = balanced    (HAC1 -> SDTP: STPL 35W, SPPT 50W, FPPT 60W)
- 3 = performance (HAC1 -> SDTP: STPL 48W, SPPT 54W, FPPT 65W)
Pressing Fn+K (_Q24 -> EV20(0x16)) reads \_SB.PCI0.LPC0.EC0.FUNR(0x16)
(STNM), cycles STNM (3 -> 2 -> 1 -> 3), writes STNM directly in AML,
calls HPTC(), and emits WMI event 0x16 (WMI_EVENT_PERFORMANCE_PLAN_ALT).
Neither HPTC() nor any other ACPI method writes STNM, so updating the
profile requires ec_write() on STNM before calling HPTC().

Add a dedicated DMI entry for AMD Ryzen TM2107 variants above the
existing TM2107 entry (preserving existing behavior for non-RMARB4B0P
variants such as Intel RMAAD4B0P*), guarded by:
1. Exact DMI vendor/product/board match plus BIOS version prefix
   "RMARB4B0P";
2. acpi_has_method() checks for both FUNR and HPTC;
3. Probe-time consistency check verifying FUNR(0x16) == ec_read(0x7e) <= 3.
If the safety check fails, skip registering platform_profile rather than
writing to an unverified EC offset or wearing Setup NVRAM via WMI 0x0800.
Add the ACPI_EC Kconfig dependency required for ec_read()/ec_write().

Tested on TIMI Redmi Book Pro 14 2022 (Ryzen 7 6800H, TM2107, BIOS
RMARB4B0P1111):
- power-saver (STNM=2): ~11W APU, ~1.15 GHz CPU, 1209 MHz iGPU
- balanced    (STNM=1): 35W STPL / 60W boost, 2200 MHz iGPU
- performance (STNM=3): 44-53W APU, ~3.0 GHz CPU, 2200 MHz iGPU
- Fn+K cycles STNM and immediately synchronizes platform_profile,
  power-profiles-daemon, amd-pstate-epp, and KDE PowerDevil.

Note: Developed with Google Antigravity (Gemini) assistance (BIOS/ACPI
analysis, patch drafting, and review); all changes were reviewed, built,
and tested on hardware by the submitter.

Signed-off-by: Jiatao Shen <qq2524715857@gmail.com>
---
 drivers/platform/x86/Kconfig            |   1 +
 drivers/platform/x86/bitland-mifs-wmi.c | 144 ++++++++++++++++++++++++++++++--
 2 files changed, 139 insertions(+), 6 deletions(-)

diff --git a/drivers/platform/x86/Kconfig b/drivers/platform/x86/Kconfig
index 8097f51..e30ef9a 100644
--- a/drivers/platform/x86/Kconfig
+++ b/drivers/platform/x86/Kconfig
@@ -111,6 +111,7 @@ config GIGABYTE_WMI
 
 config BITLAND_MIFS_WMI
 	tristate "Bitland MIFS (MiInterface) WMI driver"
+	depends on ACPI_EC
 	depends on ACPI_WMI
 	depends on HWMON
 	depends on INPUT
diff --git a/drivers/platform/x86/bitland-mifs-wmi.c b/drivers/platform/x86/bitland-mifs-wmi.c
index bdd14b2..af8b738 100644
--- a/drivers/platform/x86/bitland-mifs-wmi.c
+++ b/drivers/platform/x86/bitland-mifs-wmi.c
@@ -10,6 +10,7 @@
 #include <linux/acpi.h>
 #include <linux/array_size.h>
 #include <linux/bits.h>
+#include <linux/cleanup.h>
 #include <linux/container_of.h>
 #include <linux/dev_printk.h>
 #include <linux/dmi.h>
@@ -23,6 +24,7 @@
 #include <linux/input/sparse-keymap.h>
 #include <linux/kernel.h>
 #include <linux/leds.h>
+#include <linux/limits.h>
 #include <linux/module.h>
 #include <linux/notifier.h>
 #include <linux/platform_profile.h>
@@ -45,6 +47,15 @@
 #define BITLAND_MIFS_GUID	"B60BFB48-3E5B-49E4-A0E9-8CFFE1B3434B"
 #define BITLAND_EVENT_GUID	"46C93E13-EE9B-4262-8488-563BCA757FEF"
 
+#define TM2107_EC_STNM_REG	0x7e
+#define TM2107_FUNR_STNM	0x16
+#define TM2107_STNM_DEFAULT	0
+#define TM2107_STNM_BALANCED	1
+#define TM2107_STNM_LOW_POWER	2
+#define TM2107_STNM_PERFORMANCE	3
+#define TM2107_ACPI_FUNR	"\\_SB.PCI0.LPC0.EC0.FUNR"
+#define TM2107_ACPI_HPTC	"\\_SB.PCI0.LPC0.EC0.HPTC"
+
 enum bitland_mifs_operation {
 	WMI_METHOD_GET	= 0xFA00,
 	WMI_METHOD_SET	= 0xFB00,
@@ -100,6 +111,7 @@ struct bitland_mifs_quirks {
 
 	bool return_code_at_end;
 	bool skip_ac_type_check;
+	bool ec_acpi_profile;
 };
 
 static const struct bitland_profile_entry default_profile_entries[] = {
@@ -127,6 +139,21 @@ static const struct bitland_mifs_quirks tm2107_quirks = {
 	.skip_ac_type_check = true,
 };
 
+static const struct bitland_profile_entry tm2107_amd_profile_entries[] = {
+	{ PLATFORM_PROFILE_LOW_POWER,   TM2107_STNM_LOW_POWER },
+	{ PLATFORM_PROFILE_BALANCED,    TM2107_STNM_BALANCED },
+	{ PLATFORM_PROFILE_BALANCED,    TM2107_STNM_DEFAULT, .no_set = true },
+	{ PLATFORM_PROFILE_PERFORMANCE, TM2107_STNM_PERFORMANCE },
+};
+
+static const struct bitland_mifs_quirks tm2107_amd_quirks = {
+	.profile_entries = tm2107_amd_profile_entries,
+	.num_profile_entries = ARRAY_SIZE(tm2107_amd_profile_entries),
+	.return_code_at_end = true,
+	.skip_ac_type_check = true,
+	.ec_acpi_profile = true,
+};
+
 static const struct bitland_profile_entry tm2135_profile_entries[] = {
 	{ PLATFORM_PROFILE_LOW_POWER,		0x02 },
 	{ PLATFORM_PROFILE_BALANCED,		0x01 },
@@ -170,6 +197,15 @@ static const struct bitland_mifs_quirks tm2424_quirks = {
 };
 
 static const struct dmi_system_id bitland_mifs_dmi_table[] = {
+	{
+		.matches = {
+			DMI_EXACT_MATCH(DMI_SYS_VENDOR, "TIMI"),
+			DMI_EXACT_MATCH(DMI_PRODUCT_NAME, "Redmi Book Pro 14 2022"),
+			DMI_EXACT_MATCH(DMI_BOARD_NAME, "TM2107"),
+			DMI_MATCH(DMI_BIOS_VERSION, "RMARB4B0P"),
+		},
+		.driver_data = (void *)&tm2107_amd_quirks,
+	},
 	{
 		.matches = {
 			DMI_EXACT_MATCH(DMI_SYS_VENDOR, "TIMI"),
@@ -292,7 +328,7 @@ struct bitland_fan_notify_data {
 
 struct bitland_mifs_wmi_data {
 	struct wmi_device *wdev;
-	struct mutex lock;		/* Protects WMI calls */
+	struct mutex lock;		/* Protects WMI and EC/ACPI calls */
 	struct mutex profile_lock;	/* Serializes profile changes */
 	struct led_classdev kbd_led;
 	struct notifier_block notifier;
@@ -309,6 +345,7 @@ struct bitland_mifs_wmi_data {
 	bool has_gpu_mode;
 	bool has_kb_mode;
 	bool has_fan_boost;
+	bool use_ec_profile;
 };
 
 static int bitland_mifs_wmi_call(struct bitland_mifs_wmi_data *data,
@@ -378,6 +415,81 @@ static bool bitland_mifs_fn_supported(struct bitland_mifs_wmi_data *data,
 	return bitland_mifs_wmi_call(data, &input, NULL) == 0;
 }
 
+static int tm2107_ec_funr_get(u8 *val)
+{
+	union acpi_object arg = {
+		.integer = {
+			.type = ACPI_TYPE_INTEGER,
+			.value = TM2107_FUNR_STNM,
+		},
+	};
+	struct acpi_object_list args = {
+		.count = 1,
+		.pointer = &arg,
+	};
+	unsigned long long res;
+	acpi_status status;
+
+	status = acpi_evaluate_integer(NULL, TM2107_ACPI_FUNR, &args, &res);
+	if (ACPI_FAILURE(status) || res > U8_MAX)
+		return -EIO;
+
+	*val = (u8)res;
+	return 0;
+}
+
+static bool tm2107_ec_profile_supported(void)
+{
+	u8 funr_val, ec_val;
+
+	if (!acpi_has_method(NULL, TM2107_ACPI_FUNR) ||
+	    !acpi_has_method(NULL, TM2107_ACPI_HPTC))
+		return false;
+
+	if (tm2107_ec_funr_get(&funr_val))
+		return false;
+
+	if (ec_read(TM2107_EC_STNM_REG, &ec_val))
+		return false;
+
+	return funr_val == ec_val && ec_val <= TM2107_STNM_PERFORMANCE;
+}
+
+static int tm2107_ec_profile_get(struct bitland_mifs_wmi_data *data, u8 *val)
+{
+	guard(mutex)(&data->lock);
+
+	return tm2107_ec_funr_get(val);
+}
+
+static int tm2107_ec_profile_set(struct bitland_mifs_wmi_data *data, u8 val)
+{
+	union acpi_object arg = {
+		.integer = {
+			.type = ACPI_TYPE_INTEGER,
+			.value = val,
+		},
+	};
+	struct acpi_object_list args = {
+		.count = 1,
+		.pointer = &arg,
+	};
+	acpi_status status;
+	int ret;
+
+	guard(mutex)(&data->lock);
+
+	ret = ec_write(TM2107_EC_STNM_REG, val);
+	if (ret)
+		return ret;
+
+	status = acpi_evaluate_object(NULL, TM2107_ACPI_HPTC, &args, NULL);
+	if (ACPI_FAILURE(status))
+		return -EIO;
+
+	return 0;
+}
+
 static int laptop_profile_get(struct device *dev,
 			      enum platform_profile_option *profile)
 {
@@ -388,15 +500,23 @@ static int laptop_profile_get(struct device *dev,
 		.function = cpu_to_le16(WMI_FN_SYSTEM_PER_MODE),
 	};
 	struct bitland_mifs_output_head_rc result;
+	u8 mode_val;
 	size_t i;
 	int ret;
 
-	ret = bitland_mifs_wmi_call(data, &input, &result);
-	if (ret)
-		return ret;
+	if (data->use_ec_profile) {
+		ret = tm2107_ec_profile_get(data, &mode_val);
+		if (ret)
+			return ret;
+	} else {
+		ret = bitland_mifs_wmi_call(data, &input, &result);
+		if (ret)
+			return ret;
+		mode_val = result.data[0];
+	}
 
 	for (i = 0; i < quirks->num_profile_entries; i++) {
-		if (quirks->profile_entries[i].wmi_val == result.data[0]) {
+		if (quirks->profile_entries[i].wmi_val == mode_val) {
 			*profile = quirks->profile_entries[i].profile;
 			return 0;
 		}
@@ -473,6 +593,9 @@ static int bitland_profile_set(struct bitland_mifs_wmi_data *data,
 	if (!entry)
 		return -EOPNOTSUPP;
 
+	if (data->use_ec_profile)
+		return tm2107_ec_profile_set(data, entry->wmi_val);
+
 	if (!entry->battery &&
 	    (profile == PLATFORM_PROFILE_PERFORMANCE ||
 	     profile == PLATFORM_PROFILE_BALANCED_PERFORMANCE)) {
@@ -1069,8 +1192,17 @@ static int bitland_mifs_wmi_probe(struct wmi_device *wdev, const void *context)
 	drv_data->has_fan_boost = drv_data->has_fan_speeds ||
 				  bitland_mifs_fn_supported(drv_data, WMI_FN_MAX_FAN_SWITCH);
 
+	if (drv_data->quirks->ec_acpi_profile) {
+		drv_data->use_ec_profile = tm2107_ec_profile_supported();
+		if (!drv_data->use_ec_profile)
+			dev_warn(&wdev->dev,
+				 "TM2107 EC/ACPI profile check failed, skipping\n");
+	}
+
 	/* Register platform profile only when supported by firmware */
-	if (bitland_mifs_fn_supported(drv_data, WMI_FN_SYSTEM_PER_MODE)) {
+	if (drv_data->use_ec_profile ||
+	    (!drv_data->quirks->ec_acpi_profile &&
+	     bitland_mifs_fn_supported(drv_data, WMI_FN_SYSTEM_PER_MODE))) {
 		drv_data->pp_dev = devm_platform_profile_register(&wdev->dev, DRV_NAME,
 								  drv_data,
 								  &laptop_profile_ops);

-- 
2.98.0

