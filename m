From: =?utf-8?q?Kutluk_Ka=C4=9Fan_T=C3=BCrkay?= <qaghan@proton.me>
Date: Wed, 16 Dec 2026 19:26:28 +0300
Subject: [PATCH] platform/x86: acer-wmi-battery: Add Predator PHN16-73 to
 health mode table
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
Message-Id: <20261216-phn16-73-acer-wmi-battery-v1-1-25bda1318cb2@proton.me>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMwQrCMBCE4Vcpe3bBpFitryIekjixKxjLJmpL6
 bsb9TLwHeZfKEMFmY7NQoqXZHmkCrNpKAwuXcFyqSa7tZ2xpuNxSHX3LbsA5fdd2LtSoDP72Ia
 D6XfofaT6HxVRpl/7dP47P/0NoXyDtK4fOgct/X0AAAA=
X-Change-ID: 20261216-phn16-73-acer-wmi-battery-bf3c8195e9bf
To: Hans de Goede <hansg@kernel.org>, 
 =?utf-8?q?Ilpo_J=C3=A4rvinen?= <ilpo.jarvinen@linux.intel.com>
Cc: platform-driver-x86@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Frederik Harwath <frederik@harwath.name>, 
 Jelle van der Waa <jelle@vdwaa.nl>, 
 =?utf-8?q?Kutluk_Ka=C4=9Fan_T=C3=BCrkay?= <qaghan@proton.me>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=1180; i=qaghan@proton.me;
 h=from:subject:message-id; bh=UjHl42x6+dTjM/QOdsOO+BFilLzKyLOqSbIQimKdT+U=;
 b=owGbwMvMwCWm+1L2RKR8znbG02pJDNlKu1/eYZvDKGcuH3bx5lzhYAGRR5mVx87d/c15yMJ+7
 X5VmxXZHaUsDGJcDLJiiizWOZ9P9STN+tbNss8DZg4rE8gQBi5OAZjIQ12G/45Joqlb4m+7fEmJ
 Srkv6MboLlSlExfl1qCe9v78P36nRQz/9Gau2uLScMHTILbdn7N6j4wBzyP7zcqMe0T7b17N05r
 ECQA=
X-Developer-Key: i=qaghan@proton.me; a=openpgp;
 fpr=3B6CF3CA8C629AF68B04BE482DE91DC8591F6CB7
X-Endpoint-Received: by B4 Relay for qaghan@proton.me/default with auth_id=1900
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add the Acer Predator PHN16-73 to the DMI table for the battery health mode
to work without the force module parameter.

Tested on a PHN16-73 (BIOS V1.28): switching between Long_Life and
Standard stops and resumes charging above 80% as expected.

Signed-off-by: Kutluk Kağan Türkay <qaghan@proton.me>
---
 drivers/platform/x86/acer-wmi-battery.c | 6 ++++++
 1 file changed, 6 insertions(+)

diff --git a/drivers/platform/x86/acer-wmi-battery.c b/drivers/platform/x86/acer-wmi-battery.c
index f49e85a66..f74d516e2 100644
--- a/drivers/platform/x86/acer-wmi-battery.c
+++ b/drivers/platform/x86/acer-wmi-battery.c
@@ -381,6 +381,12 @@ static const struct dmi_system_id acer_wmi_battery_health_mode_table[] __initcon
 			DMI_MATCH(DMI_PRODUCT_NAME, "Predator PHN16-71"),
 		},
 	},
+	{
+		.matches = {
+			DMI_MATCH(DMI_SYS_VENDOR, "Acer"),
+			DMI_MATCH(DMI_PRODUCT_NAME, "Predator PHN16-73"),
+		},
+	},
 	{
 		.matches = {
 			DMI_MATCH(DMI_SYS_VENDOR, "Acer"),

---
base-commit: e3a6a03b2eae1417a60aaf995e16191c47390ac5
change-id: 20261216-phn16-73-acer-wmi-battery-bf3c8195e9bf

Best regards,
--  
Kutluk Kağan Türkay <qaghan@proton.me>

