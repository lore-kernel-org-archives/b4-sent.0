From: Tom Fitzhenry <tom@tom-fitzhenry.me.uk>
Date: Tue, 29 Dec 2026 02:42:20 +1100
Subject: [PATCH] hwmon: (dell-smm) Add support for Dell OptiPlex 7070
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261229-dell-smm-optiplex-7070-v1-1-9ffc4795b47b@tom-fitzhenry.me.uk>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQqDMBBA0avIrDsQB0mkVyldVJ3oSNSQURHEu
 zety7f4/wTlJKzwLE5IvIvKMmeUjwLa4TP3jNJlAxmyJVGNHYeAOk24xFVi4AOdcQat99ZXtq4
 acpDjmNjL8R+/3rd1a0Zu198NrusL/vMIEXoAAAA=
X-Change-ID: 20261228-dell-smm-optiplex-7070-6ff6f4684b27
To: =?utf-8?q?Pali_Roh=C3=A1r?= <pali@kernel.org>, 
 Guenter Roeck <linux@roeck-us.net>
Cc: linux-hwmon@vger.kernel.org, Tom Fitzhenry <tom@tom-fitzhenry.me.uk>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openssh-sha256; t=1798472553; l=1095;
 i=tom@tom-fitzhenry.me.uk; h=from:subject:message-id;
 bh=XePexJoT3Czdj1plG5jKE+stU8SEOocP/i2wjnfNn/k=;
 b=U1NIU0lHAAAAAQAAAEoAAAAac2stc3NoLWVkMjU1MTlAb3BlbnNzaC5jb20AAAAgDXehCuTKA
 LHgb0dV4iN0i0u2llSZLYgKMx+YPQY94aMAAAAEc3NoOgAAAAZwYXRhdHQAAAAAAAAABnNoYTUx
 MgAAAGcAAAAac2stc3NoLWVkMjU1MTlAb3BlbnNzaC5jb20AAABAibffp3Eo2xDqGnyknrofgxU
 RkWX7OQIFG9b8jwAHqTd2P4vTDxMDF4rcwhH84D4XhlRX3vJc2KN5YRF7DYr9AAEAAPMQ
X-Developer-Key: i=tom@tom-fitzhenry.me.uk; a=openssh;
 fpr=SHA256:iW7ZhkItpYkdkVqq2vhEns5lEAcinyFe0f7Wyyt9NdA
X-Endpoint-Received: by B4 Relay for tom@tom-fitzhenry.me.uk/default with auth_id=2025
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add OptiPlex 7070 to i8k_dmi_table so the driver loads without
ignore_dmi=1.

Signed-off-by: Tom Fitzhenry <tom@tom-fitzhenry.me.uk>
---
Drafted and staged with AI assistance (Antigravity); reviewed and tested
on a Dell OptiPlex 7070.
---
 drivers/hwmon/dell-smm-hwmon.c | 7 +++++++
 1 file changed, 7 insertions(+)

diff --git a/drivers/hwmon/dell-smm-hwmon.c b/drivers/hwmon/dell-smm-hwmon.c
index 5963f908972f..38cd60af1fcb 100644
--- a/drivers/hwmon/dell-smm-hwmon.c
+++ b/drivers/hwmon/dell-smm-hwmon.c
@@ -1326,6 +1326,13 @@ static const struct dmi_system_id i8k_dmi_table[] __initconst = {
 			DMI_EXACT_MATCH(DMI_PRODUCT_NAME, "OptiPlex 7080"),
 		},
 	},
+	{
+		.ident = "Dell OptiPlex 7070",
+		.matches = {
+			DMI_MATCH(DMI_SYS_VENDOR, "Dell Inc."),
+			DMI_EXACT_MATCH(DMI_PRODUCT_NAME, "OptiPlex 7070"),
+		},
+	},
 	{
 		.ident = "Dell OptiPlex 7060",
 		.matches = {

---
base-commit: 87b69755cfd30f028f8f8822a7f1ea88036f7d88
change-id: 20261228-dell-smm-optiplex-7070-6ff6f4684b27

Best regards,
--  
Tom Fitzhenry <tom@tom-fitzhenry.me.uk>

