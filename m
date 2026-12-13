From: Slava Birin <slavabirin1@yandex.ru>
Date: Sun, 13 Dec 2026 17:49:16 +0100
Subject: [PATCH v2 1/2] platform/asus: asus-wmi: Rename asus_hotk_* PM
 callbacks to asus_wmi_*
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-asus-wmi-restore-charge-threshold-v2-1-0d87da032862@yandex.ru>
References: <20261213-asus-wmi-restore-charge-threshold-v2-0-0d87da032862@yandex.ru>
In-Reply-To: <20261213-asus-wmi-restore-charge-threshold-v2-0-0d87da032862@yandex.ru>
To: Corentin Chary <corentin.chary@gmail.com>, 
 "Luke D. Jones" <luke@ljones.dev>, Denis Benato <denis.benato@linux.dev>
Cc: platform-driver-x86@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Slava Birin <slavabirin1@yandex.ru>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797180555; l=2599;
 i=slavabirin1@yandex.ru; s=20261208; h=from:subject:message-id;
 bh=0/GpA9Nxpq2Ejac8J7kjBOk+FbRFnRIDkMfwrgtf0kM=;
 b=sphERhAlUWPG9+gI2KbQQ4tAcpx6+MQDLQ4LO/Cuu9rQSeXoCNFsHQOUbQSq+ENtGZCFFEydA
 2VbpyJmb+w7DlNZLzL7nIpkJ0/cXJ4fEgorLNntcz6tToO/YlyDcHnL
X-Developer-Key: i=slavabirin1@yandex.ru; a=ed25519;
 pk=lCMJTKIqpFN0JekBqI0LyzjdOZEYZxVJ4VIx403ESMA=
X-Endpoint-Received: by B4 Relay for slavabirin1@yandex.ru/20261208 with auth_id=1794
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The dev_pm_ops callbacks in asus-wmi (asus_hotk_thaw(), asus_hotk_resume(),
asus_hotk_restore(), and asus_hotk_prepare()) still carry the legacy
"hotk" prefix, even though they manage power management for the entire
asus-wmi platform driver (rfkill devices, keyboard backlight, OOBE state,
tablet mode, Ally MCU hack, etc.) and have little to do with hotkeys.

Rename them to asus_wmi_{thaw,resume,restore,prepare}() to match the rest
of the driver. No functional change intended.

Suggested-by: Denis Benato <denis.benato@linux.dev>
Signed-off-by: Slava Birin <slavabirin1@yandex.ru>
---
 drivers/platform/asus/asus-wmi.c | 16 ++++++++--------
 1 file changed, 8 insertions(+), 8 deletions(-)

diff --git a/drivers/platform/asus/asus-wmi.c b/drivers/platform/asus/asus-wmi.c
index c57908e6c..f5b6d4927 100644
--- a/drivers/platform/asus/asus-wmi.c
+++ b/drivers/platform/asus/asus-wmi.c
@@ -5405,7 +5405,7 @@ static void asus_wmi_remove(struct platform_device *device)
 
 /* Platform driver - hibernate/resume callbacks *******************************/
 
-static int asus_hotk_thaw(struct device *device)
+static int asus_wmi_thaw(struct device *device)
 {
 	struct asus_wmi *asus = dev_get_drvdata(device);
 
@@ -5424,7 +5424,7 @@ static int asus_hotk_thaw(struct device *device)
 	return 0;
 }
 
-static int asus_hotk_resume(struct device *device)
+static int asus_wmi_resume(struct device *device)
 {
 	struct asus_wmi *asus = dev_get_drvdata(device);
 
@@ -5439,7 +5439,7 @@ static int asus_hotk_resume(struct device *device)
 	return 0;
 }
 
-static int asus_hotk_restore(struct device *device)
+static int asus_wmi_restore(struct device *device)
 {
 	struct asus_wmi *asus = dev_get_drvdata(device);
 	int bl;
@@ -5486,7 +5486,7 @@ static int asus_hotk_restore(struct device *device)
 	return 0;
 }
 
-static int asus_hotk_prepare(struct device *device)
+static int asus_wmi_prepare(struct device *device)
 {
 	if (use_ally_mcu_hack == ASUS_WMI_ALLY_MCU_HACK_ENABLED) {
 		acpi_execute_simple_method(NULL, ASUS_USB0_PWR_EC0_CSEE,
@@ -5530,10 +5530,10 @@ static void asus_s2idle_check_unregister(void) {}
 #endif /* CONFIG_SUSPEND */
 
 static const struct dev_pm_ops asus_pm_ops = {
-	.thaw = asus_hotk_thaw,
-	.restore = asus_hotk_restore,
-	.resume = asus_hotk_resume,
-	.prepare = asus_hotk_prepare,
+	.thaw = asus_wmi_thaw,
+	.restore = asus_wmi_restore,
+	.resume = asus_wmi_resume,
+	.prepare = asus_wmi_prepare,
 };
 
 /* Registration ***************************************************************/

-- 
2.56.1

