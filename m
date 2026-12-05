From: Farhan <khan.10.0412@gmail.com>
Date: Sat, 05 Dec 2026 13:10:50 +0500
Subject: [PATCH 2/3] platform/x86: uniwill-laptop: Add support for the
 Eluktronics RP-15
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261205-rp15-v1-2-ae8475100ed4@gmail.com>
References: <20261205-rp15-v1-0-ae8475100ed4@gmail.com>
In-Reply-To: <20261205-rp15-v1-0-ae8475100ed4@gmail.com>
To: Armin Wolf <W_Armin@gmx.de>, Hans de Goede <hansg@kernel.org>, 
 =?utf-8?q?Ilpo_J=C3=A4rvinen?= <ilpo.jarvinen@linux.intel.com>
Cc: platform-driver-x86@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Farhan <khan.10.0412@gmail.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796458248; l=2542;
 i=khan.10.0412@gmail.com; s=20261015; h=from:subject:message-id;
 bh=zimnm+Z54vWTw4N8h75H0ASjvInkShBJpfCjr35+YDE=;
 b=BmpG+Ac4b4TZPenRgzg7AcZPpSnaQSiTDqYW5X8hFhGhwDkXWwyUomcvbS60cPnqt9h7ku2GS
 PSKhAFnypOFDAQhjhAPaie81c21m764zvRHKlIMIX5LmW7SSHikNylx
X-Developer-Key: i=khan.10.0412@gmail.com; a=ed25519;
 pk=RYXGxEnc8JS0U9o2+L5ep74H0QzCy/meWJdVhjgwcQE=
X-Endpoint-Received: by B4 Relay for khan.10.0412@gmail.com/20261015 with auth_id=1749
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The Eluktronics RP-15 (Red Pill Gen 1, SKU RP-15 G1) is a Tongfang
barebone with an AMD Ryzen 7 4800H and an NVIDIA RTX 2060, similar to the
TUXEDO Polaris 15 Gen1 AMD. Its DMI board name is empty, so match on the
system vendor and product name instead.

The following features were tested on the device: Fn lock and the Super
key lock (including the WMI events), CPU and GPU temperatures and both
fan speeds (checked under load), and the RGB keyboard backlight with four
brightness levels.

The EC does not apply the brightness keys itself while the driver
controls it (see the previous patch), so set kbd_led_apply_level.

Battery charge modes and USB-C power priority are left out because they
could not be tested on this unit. NVIDIA cTGP control must not be
enabled: on this EC, the registers at 0x0743-0x0746 hold the manual fan
PWM levels used by the vendor software, not cTGP settings.

Assisted-by: LLM
Signed-off-by: Farhan <khan.10.0412@gmail.com>
---
 drivers/platform/x86/uniwill/uniwill-acpi.c | 21 +++++++++++++++++++++
 1 file changed, 21 insertions(+)

diff --git a/drivers/platform/x86/uniwill/uniwill-acpi.c b/drivers/platform/x86/uniwill/uniwill-acpi.c
index 1f1d62c39..18190a8a8 100644
--- a/drivers/platform/x86/uniwill/uniwill-acpi.c
+++ b/drivers/platform/x86/uniwill/uniwill-acpi.c
@@ -2903,6 +2903,19 @@ static struct uniwill_device_descriptor gkxmrxx_gkxnpxx_gkxnrxx_descriptor __ini
 	.kbd_led_max_brightness = 4,
 };
 
+static struct uniwill_device_descriptor eluktronics_rp15_descriptor __initdata = {
+	.features = UNIWILL_FEATURE_FN_LOCK |
+		    UNIWILL_FEATURE_SUPER_KEY |
+		    UNIWILL_FEATURE_CPU_TEMP |
+		    UNIWILL_FEATURE_GPU_TEMP |
+		    UNIWILL_FEATURE_PRIMARY_FAN |
+		    UNIWILL_FEATURE_SECONDARY_FAN |
+		    UNIWILL_FEATURE_KEYBOARD_BACKLIGHT,
+	.kbd_led_single_color = false,
+	.kbd_led_max_brightness = 4,
+	.kbd_led_apply_level = true,
+};
+
 static struct uniwill_device_descriptor gmxmpxx_descriptor __initdata = {
 	.features = UNIWILL_FEATURE_FN_LOCK |
 		    UNIWILL_FEATURE_SUPER_KEY |
@@ -3243,6 +3256,14 @@ static const struct dmi_system_id uniwill_dmi_table[] __initconst = {
 		},
 		.driver_data = &lapqc71a_lapqc71b_descriptor,
 	},
+	{
+		.ident = "Eluktronics RP-15",
+		.matches = {
+			DMI_EXACT_MATCH(DMI_SYS_VENDOR, "Eluktronics Inc."),
+			DMI_EXACT_MATCH(DMI_PRODUCT_NAME, "RP-15"),
+		},
+		.driver_data = &eluktronics_rp15_descriptor,
+	},
 	{
 		.ident = "Intel NUC x15",
 		.matches = {

-- 
2.53.0

