From: Efe Can Kara <kr.efecan@gmail.com>
Date: Mon, 21 Dec 2026 20:01:47 +0300
Subject: [PATCH] platform/x86: acer-wmi: Add quirk for Nitro AN515-45
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261221-an515-45-quirk-v1-1-cdf08f119d03@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/x3MQQqDMBAF0KsMf52BJDVCchVxEXVah0KqCUpBv
 Huh7wDvQpOq0pDoQpVTm34KEjlDmNdcXsK6IBG89b3z3nEuwQXuAu+H1jfHR+zmSaKdlgxD2Ko
 89fsPh/G+f5Gs9zBgAAAA
X-Change-ID: 20261221-an515-45-quirk-9394cbe90bda
To: Hans de Goede <hansg@kernel.org>, 
 =?utf-8?q?Ilpo_J=C3=A4rvinen?= <ilpo.jarvinen@linux.intel.com>, 
 Chun-Yi Lee <jlee@suse.com>
Cc: platform-driver-x86@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Efe Can Kara <kr.efecan@gmail.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797872521; l=1835;
 i=kr.efecan@gmail.com; s=20261221; h=from:subject:message-id;
 bh=FyyCu5Vcc6wKbHRB5/uAn+EDf3Qw+RnDbcGulPMMH0g=;
 b=8vJEYuy9/iDoMjdTYE2GM64q74OJRlPpVZdHn6256b1E1zN57XjXZnyDtexQO1OYx8+HfiQJ8
 271Eu500CeiBb3ugjOOEnHvLysyWXoeQLzl4VV6lurinagRDKSxamTk
X-Developer-Key: i=kr.efecan@gmail.com; a=ed25519;
 pk=Wl2762+Joj+qQ6GngOZLSvr+Xe/7I4VIgpqEf3gKJoA=
X-Endpoint-Received: by B4 Relay for kr.efecan@gmail.com/20261221 with auth_id=1949
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add a DMI quirk for the Acer Nitro AN515-45 (Scala_CAS) to enable hwmon
temperature and fan speed readings as well as PWM fan control.

Do not enable platform_profile because GetGamingMiscSetting queries for
supported profiles (0x0A) and platform profile (0x0B) return status 0x01
on BIOS V1.13, causing -EIO errors on profile reads. The model also does
not use the WMI turbo button/LED interface.

Tested on an Acer Nitro AN515-45 (BIOS V1.13) with CPU/GPU temperature
and fan RPM readings and auto, custom, and turbo PWM fan control on both
fans.

Signed-off-by: Efe Can Kara <kr.efecan@gmail.com>
---
 drivers/platform/x86/acer-wmi.c | 14 ++++++++++++++
 1 file changed, 14 insertions(+)

diff --git a/drivers/platform/x86/acer-wmi.c b/drivers/platform/x86/acer-wmi.c
index 59badc0b3..354767980 100644
--- a/drivers/platform/x86/acer-wmi.c
+++ b/drivers/platform/x86/acer-wmi.c
@@ -473,6 +473,11 @@ static struct quirk_entry quirk_acer_travelmate_2490 = {
 	.mailled = 1,
 };
 
+static struct quirk_entry quirk_acer_nitro_an515_45 = {
+	.hwmon = true,
+	.pwm = true,
+};
+
 static struct quirk_entry quirk_acer_nitro_an515_58 = {
 	.hwmon = true,
 	.platform_profile = true,
@@ -736,6 +741,15 @@ static const struct dmi_system_id acer_quirks[] __initconst = {
 		},
 		.driver_data = &quirk_acer_nitro_an515_58,
 	},
+	{
+		.callback = dmi_matched,
+		.ident = "Acer Nitro AN515-45",
+		.matches = {
+			DMI_MATCH(DMI_SYS_VENDOR, "Acer"),
+			DMI_MATCH(DMI_PRODUCT_NAME, "Nitro AN515-45"),
+		},
+		.driver_data = &quirk_acer_nitro_an515_45,
+	},
 	{
 		.callback = dmi_matched,
 		.ident = "Acer Nitro AN515-58",

---
base-commit: eab8db4c8fd6cf14372469c2103d80e13bb2327b
change-id: 20261221-an515-45-quirk-9394cbe90bda

Best regards,
-- 
Efe Can Kara <kr.efecan@gmail.com>

