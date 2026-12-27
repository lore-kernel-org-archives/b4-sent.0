From: Peter Favrholdt <linux@how.dk>
Date: Sun, 27 Dec 2026 16:21:19 +0100
Subject: [PATCH 3/6] platform/lenovo: wmi-other: Add IDEA4003 to battery
 hook deconfliction list
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261227-lenovo-arm64-83sr-v1-3-8e873b6646fc@how.dk>
References: <20261227-lenovo-arm64-83sr-v1-0-8e873b6646fc@how.dk>
In-Reply-To: <20261227-lenovo-arm64-83sr-v1-0-8e873b6646fc@how.dk>
To: Sergio Melas <sergiomelas@gmail.com>, 
 Guenter Roeck <linux@roeck-us.net>, Jonathan Corbet <corbet@lwn.net>, 
 Shuah Khan <skhan@linuxfoundation.org>, 
 Randy Dunlap <rdunlap@infradead.org>, 
 Mark Pearson <mpearson-lenovo@squebb.ca>, 
 "Derek J. Clark" <derekjohn.clark@gmail.com>, Rong Zhang <i@rong.moe>, 
 Hans de Goede <hansg@kernel.org>, 
 =?utf-8?q?Ilpo_J=C3=A4rvinen?= <ilpo.jarvinen@linux.intel.com>, 
 Ike Panhc <ikepanhc@gmail.com>, 
 Henrique de Moraes Holschuh <hmh@hmh.eng.br>, 
 Jackie Dong <xy-jackie@139.com>, Dave Carey <carvsdriver@gmail.com>
Cc: linux-hwmon@vger.kernel.org, linux-doc@vger.kernel.org, 
 linux-kernel@vger.kernel.org, platform-driver-x86@vger.kernel.org, 
 ibm-acpi-devel@lists.sourceforge.net, Peter Favrholdt <linux@how.dk>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798384877; l=1249;
 i=linux@how.dk; s=20261224; h=from:subject:message-id;
 bh=Tfn9QBV0mHZBGNzCgUmmeTK67tGWxF6hOY1iLb5dUvY=;
 b=8kLlNPGqdI0U9tYId6JCR0Wg0ejwWeaH4qTJrT0ivmBUIgArv4AVHbGKMlJNL6PPYFNf9ZBLV
 3u/WvFOk3qXBW3XKu8KGubKxobJLA3tgR6k+KJdInt0PXbwswVITvQG
X-Developer-Key: i=linux@how.dk; a=ed25519;
 pk=cbkfs6tFdODedO7bUx/BY9J8nSjRKU9ajNzIcwblsC8=
X-Endpoint-Received: by B4 Relay for linux@how.dk/20261224 with auth_id=1987
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Arm64 Lenovo laptops with IDEA4003 implement GBMD/SBMC battery
conservation mode via ideapad-laptop just like VPC2004 systems. Without
IDEA4003 in lwmi_psy_deconflict_list[], lenovo-wmi-other also tries to
register a battery extension on BAT0 and fails at boot with:

  ACPI: battery: hook failed to load: Lenovo WMI Other Battery Extension

Add IDEA4003 alongside VPC2004 in lwmi_psy_deconflict_list[] so
lenovo-wmi-other yields battery hook registration to ideapad-laptop.

Signed-off-by: Peter Favrholdt <linux@how.dk>
---
 drivers/platform/lenovo/wmi-other.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/drivers/platform/lenovo/wmi-other.c b/drivers/platform/lenovo/wmi-other.c
index a1ed4885bf..498be0a103 100644
--- a/drivers/platform/lenovo/wmi-other.c
+++ b/drivers/platform/lenovo/wmi-other.c
@@ -970,7 +970,7 @@ struct lwmi_psy_deconflict {
 static const struct lwmi_psy_deconflict lwmi_psy_deconflict_list[] = {
 #if IS_ENABLED(CONFIG_IDEAPAD_LAPTOP)
 	{
-		.hids = LWMI_PSY_DECONFLICT_STRS("VPC2004"),
+		.hids = LWMI_PSY_DECONFLICT_STRS("VPC2004", "IDEA4003"),
 		.methods = LWMI_PSY_DECONFLICT_STRS("GBMD", "SBMC"),
 	},
 #endif /* IS_ENABLED(CONFIG_IDEAPAD_LAPTOP) */

-- 
2.55.0

