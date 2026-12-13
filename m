From: Slava Birin <slavabirin1@yandex.ru>
Date: Sun, 13 Dec 2026 17:49:17 +0100
Subject: [PATCH v2 2/2] platform/asus: asus-wmi: Restore battery charge
 threshold after hibernation
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-asus-wmi-restore-charge-threshold-v2-2-0d87da032862@yandex.ru>
References: <20261213-asus-wmi-restore-charge-threshold-v2-0-0d87da032862@yandex.ru>
In-Reply-To: <20261213-asus-wmi-restore-charge-threshold-v2-0-0d87da032862@yandex.ru>
To: Corentin Chary <corentin.chary@gmail.com>, 
 "Luke D. Jones" <luke@ljones.dev>, Denis Benato <denis.benato@linux.dev>
Cc: platform-driver-x86@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Slava Birin <slavabirin1@yandex.ru>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797180555; l=2042;
 i=slavabirin1@yandex.ru; s=20261208; h=from:subject:message-id;
 bh=HtUhIT5mRGMCLSVSz0tYsCH7s4jfBAHa3iF6qX2ehFY=;
 b=4UWGZOIWU5qqT2KcbeMBBsVOuOOJ7R6dSZjsgXRv859eCNzNC6saAHEPHf5b4qWcJ0YmRR7j0
 Sf+LeVwA3PrDs/w8o5T86VEv7SHXfuE3c3/b9C+rodqi3t1Qh0kSdFP
X-Developer-Key: i=slavabirin1@yandex.ru; a=ed25519;
 pk=lCMJTKIqpFN0JekBqI0LyzjdOZEYZxVJ4VIx403ESMA=
X-Endpoint-Received: by B4 Relay for slavabirin1@yandex.ru/20261208 with auth_id=1794
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

On the ASUS Vivobook 15 M1502YA, the firmware resets the battery charge
control threshold (ASUS_WMI_DEVID_RSOC) across a hibernation (S4) cycle
(normal suspend and poweroff retain it). After resuming from hibernation,
the sysfs attribute charge_control_end_threshold still reports the cached
value, but the battery resumes charging past that threshold until
userspace writes the value again.

Initialize charge_end_threshold to -1 (matching the existing >= 0 check
in charge_control_end_threshold_show()) and re-apply it to
ASUS_WMI_DEVID_RSOC in asus_wmi_restore() when battery_rsoc_available
is set and a valid threshold has been configured.

Tested on an ASUS Vivobook 15 M1502YA: with charge_control_end_threshold
set to 60 at 68% battery on AC power, the battery now remains
"Not charging" after resuming from hibernation instead of switching back
to "Charging".

Signed-off-by: Slava Birin <slavabirin1@yandex.ru>
---
 drivers/platform/asus/asus-wmi.c | 7 ++++++-
 1 file changed, 6 insertions(+), 1 deletion(-)

diff --git a/drivers/platform/asus/asus-wmi.c b/drivers/platform/asus/asus-wmi.c
index f5b6d4927..5b7f3e54d 100644
--- a/drivers/platform/asus/asus-wmi.c
+++ b/drivers/platform/asus/asus-wmi.c
@@ -1596,7 +1596,7 @@ static DEVICE_ATTR_RW(mcu_powersave);
 /* Battery ********************************************************************/
 
 /* The battery maximum charging percentage */
-static int charge_end_threshold;
+static int charge_end_threshold = -1;
 
 static ssize_t charge_control_end_threshold_store(struct device *dev,
 						  struct device_attribute *attr,
@@ -5482,6 +5482,11 @@ static int asus_wmi_restore(struct device *device)
 	if (asus_wmi_has_fnlock_key(asus))
 		asus_wmi_fnlock_update(asus);
 
+	if (asus->battery_rsoc_available &&
+	    charge_end_threshold >= 0 && charge_end_threshold <= 100)
+		asus_wmi_set_devstate(ASUS_WMI_DEVID_RSOC,
+				      charge_end_threshold, NULL);
+
 	asus_wmi_tablet_mode_get_state(asus);
 	return 0;
 }

-- 
2.56.1

