From: Slava Birin <slavabirin1@yandex.ru>
Date: Sat, 12 Dec 2026 00:19:32 +0100
Subject: [PATCH] platform/asus: asus-wmi: Cycle platform profile on Fn+F
 (0x9d)
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261212-asus-wmi-fn-f-profile-v1-1-59460d9fc2c3@yandex.ru>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMTQqDMBBA4avIrB1IAv60Vyku0jipUzRKRqsg3
 t1ol9/ivR2EIpPAM9sh0o+Fx5Cg8wxcZ8OHkNtkMMqU2miDVhbBdWD0AT1OcfTcE1YPW9TOKV1
 ZBamdInne7u+r+VuW95fcfM3gOE48fsj1eQAAAA==
X-Change-ID: 20261212-asus-wmi-fn-f-profile-79a58cc017a0
To: Corentin Chary <corentin.chary@gmail.com>, 
 "Luke D. Jones" <luke@ljones.dev>, Denis Benato <denis.benato@linux.dev>
Cc: platform-driver-x86@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Anton Khirnov <anton@khirnov.net>, Slava Birin <slavabirin1@yandex.ru>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797031175; l=2121;
 i=slavabirin1@yandex.ru; s=20261208; h=from:subject:message-id;
 bh=yUmB/iWOfNktAFN/ARNPxl4L1E2hqTvTFQjELCsOBeM=;
 b=YlZfMAG+casqcD/rmMMkxz8CGztzqLOu6NjW/DwkvA+9TvJO9P46DK73oxssHePTmIeH3ccTG
 y8MRnqt1VDTDZygC7hbgaDqph7VjrJPGJ7B2CN+74ZAPtoEPEfLHtp/
X-Developer-Key: i=slavabirin1@yandex.ru; a=ed25519;
 pk=lCMJTKIqpFN0JekBqI0LyzjdOZEYZxVJ4VIx403ESMA=
X-Endpoint-Received: by B4 Relay for slavabirin1@yandex.ru/20261208 with auth_id=1794
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

On the ASUS Vivobook 15 M1502YA, the Fn+F fan/performance hotkey emits
WMI event code 0x9d. Commit 3c75dc44ad11 ("platform/x86: asus-wmi: map
more keys on ExpertBook B9") mapped 0x9d to KEY_FN_F, so pressing it
only reports a key event without changing the platform profile.

Call platform_profile_cycle() on 0x9d when the system uses
ASUS_WMI_DEVID_THROTTLE_THERMAL_POLICY_VIVO, matching how asus-wmi
already intercepts 0x99 (KEY_PHONE) and 0xae (KEY_FN_F5; see
commit 601eb4c8e150 ("platform/x86: asus-wmi: Modify behaviour of Fn+F5
fan key")). Systems without Vivo thermal policy keep reporting
KEY_FN_F.

Tested on an ASUS Vivobook 15 M1502YA: Fn+F cycles platform_profile
between quiet, balanced, and performance.

The problem was diagnosed and the change drafted with the help of an AI
coding assistant (Gemini); I reviewed and tested the result.

Signed-off-by: Slava Birin <slavabirin1@yandex.ru>
---
 drivers/platform/asus/asus-wmi.c | 7 +++++++
 1 file changed, 7 insertions(+)

diff --git a/drivers/platform/asus/asus-wmi.c b/drivers/platform/asus/asus-wmi.c
index 552080ff5..6c5cfbb28 100644
--- a/drivers/platform/asus/asus-wmi.c
+++ b/drivers/platform/asus/asus-wmi.c
@@ -69,6 +69,7 @@ module_param(fnlock_default, bool, 0444);
 #define NOTIFY_KBD_BRTDWN		0xc5
 #define NOTIFY_KBD_BRTTOGGLE		0xc7
 #define NOTIFY_KBD_FBM			0x99
+#define NOTIFY_KBD_TTP_VIVO		0x9d
 #define NOTIFY_KBD_TTP			0xae
 #define NOTIFY_LID_FLIP			0xfa
 #define NOTIFY_LID_FLIP_ROG		0xbd
@@ -4769,6 +4770,12 @@ static void asus_wmi_handle_event_code(int code, struct asus_wmi *asus)
 		return;
 	}
 
+	if (code == NOTIFY_KBD_TTP_VIVO &&
+	    asus->throttle_thermal_policy_dev == ASUS_WMI_DEVID_THROTTLE_THERMAL_POLICY_VIVO) {
+		platform_profile_cycle();
+		return;
+	}
+
 	if (code == NOTIFY_KBD_FBM || code == NOTIFY_KBD_TTP) {
 		if (asus->fan_boost_mode_available)
 			fan_boost_mode_switch_next(asus);

---
base-commit: 651456dcd86b1c066076ab895490e8557e2dcf9e
change-id: 20261212-asus-wmi-fn-f-profile-79a58cc017a0

Best regards,
--  
Slava Birin <slavabirin1@yandex.ru>

