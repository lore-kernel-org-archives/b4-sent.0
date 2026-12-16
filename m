From: =?utf-8?q?Kutluk_Ka=C4=9Fan_T=C3=BCrkay?= <qaghan@proton.me>
Date: Wed, 16 Dec 2026 19:09:12 +0300
Subject: [PATCH] platform/x86: acer-wmi: Add quirk for Predator PHN16-73
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
Message-Id: <20261216-phn16-73-quirks-v1-1-e48580262616@proton.me>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQ5AMBCF4avIrDXRaipxFbHQGgxJ0UEk4u6Kz
 Uu+xfsvYAyEDGVyQcCDmGYfIdME3ND4HgW10aAyZaSSRiyDj1vkYt0pTCyslkVuOm2c1RBfS8C
 Ozq9Y1b95tyO67c3AfT+MvhQicwAAAA==
X-Change-ID: 20261216-phn16-73-quirks-b41736f46cb4
To: "Lee, Chun-Yi" <jlee@suse.com>, Hans de Goede <hansg@kernel.org>, 
 =?utf-8?q?Ilpo_J=C3=A4rvinen?= <ilpo.jarvinen@linux.intel.com>
Cc: platform-driver-x86@vger.kernel.org, linux-kernel@vger.kernel.org, 
 =?utf-8?q?Kutluk_Ka=C4=9Fan_T=C3=BCrkay?= <qaghan@proton.me>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=1311; i=qaghan@proton.me;
 h=from:subject:message-id; bh=QqS+P0jFrHiOrW2uUhy7Bno4iind+Ci4G+858PEsdw0=;
 b=owGbwMvMwCWm+1L2RKR8znbG02pJDNlK2zeplzp2JFy+4H3yosfmexLCnW4/wnuO7vLx2Lbue
 p+x267PHaUsDGJcDLJiiizWOZ9P9STN+tbNss8DZg4rE8gQBi5OAZiI9lyG//FRYVPiZwWGpKhk
 p7S6LXuc9cR46d4ZLazhoqz/c/qFtBj+SgrXy5jxbm3Y/5Jv8UPpBtubkppK4Z233nUcYr5iPE2
 RGQA=
X-Developer-Key: i=qaghan@proton.me; a=openpgp;
 fpr=3B6CF3CA8C629AF68B04BE482DE91DC8591F6CB7
X-Endpoint-Received: by B4 Relay for qaghan@proton.me/default with auth_id=1900
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add a DMI entry for the Acer Predator PHN16-73 to enable platform profiles,
hwmon sensors, and PWM fan control. Reuse quirk_acer_nitro_an515_58
since the model does not use the WMI turbo button/LED interface.

Tested on a PHN16-73 (BIOS V1.28) with platform profiles, fan/temp
readings, and manual/auto/turbo PWM control.

Signed-off-by: Kutluk Kağan Türkay <qaghan@proton.me>
---
 drivers/platform/x86/acer-wmi.c | 9 +++++++++
 1 file changed, 9 insertions(+)

diff --git a/drivers/platform/x86/acer-wmi.c b/drivers/platform/x86/acer-wmi.c
index 24dbd71fe..59badc0b3 100644
--- a/drivers/platform/x86/acer-wmi.c
+++ b/drivers/platform/x86/acer-wmi.c
@@ -808,6 +808,15 @@ static const struct dmi_system_id acer_quirks[] __initconst = {
 		},
 		.driver_data = &quirk_acer_predator_ph16_72,
 	},
+	{
+		.callback = dmi_matched,
+		.ident = "Acer Predator PHN16-73",
+		.matches = {
+			DMI_MATCH(DMI_SYS_VENDOR, "Acer"),
+			DMI_MATCH(DMI_PRODUCT_NAME, "Predator PHN16-73"),
+		},
+		.driver_data = &quirk_acer_nitro_an515_58,
+	},
 	{
 		.callback = dmi_matched,
 		.ident = "Acer Predator PH18-71",

---
base-commit: e3a6a03b2eae1417a60aaf995e16191c47390ac5
change-id: 20261216-phn16-73-quirks-b41736f46cb4

Best regards,
--  
Kutluk Kağan Türkay <qaghan@proton.me>

