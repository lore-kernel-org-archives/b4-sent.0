From: Mayank Raut <msingh2127@gmail.com>
Date: Wed, 16 Dec 2026 13:44:38 +0000
Subject: [PATCH] wifi: rtw88: listen to every beacon in LPS without
 firmware beacon filter
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261216-rtw88-lps-beacons-v1-1-ccdc9afee64f@gmail.com>
X-B4-Tracking: v=1; b=H4sIAMWVImsC/yXMTQqEMAxA4atI1gZs/EHmKoOLWuMYkSqNMwri3
 a3O8lu8d4ByEFZ4JQcE/onK7CNMmoAbrP8wShcNlFFlyFQY1q2ucVoUW7Zu9orWUEEl52VvHcR
 uCdzL/jzfzd/6bUd26z2C87wAUqrMf3UAAAA=
X-Change-ID: 20261216-rtw88-lps-beacons-a12425e35fac
To: Ping-Ke Shih <pkshih@realtek.com>
Cc: linux-wireless@vger.kernel.org, Mayank Raut <msingh2127@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797428679; l=2522;
 i=msingh2127@gmail.com; s=20261216; h=from:subject:message-id;
 bh=H7UOJNCQ51zF7h0NhaEbKjQXOXGTioR39NsGxRWLhrU=;
 b=eNWd1mRS9j6mWJYhJMef3ua+Dcz2s9/r7BLU7iPYv/uFtGiMPJ3muxIXleGOVFn45bUsdvwv0
 6hF/BAHgKxvAUMfAnXrBSxHBcsUWHTrIg6hUGZ3OTbZZayF9nOgnRpb
X-Developer-Key: i=msingh2127@gmail.com; a=ed25519;
 pk=ovdfAebwOSneWpC4XMCc7d3WfD6+yQ/WxX4HXjHzoWc=
X-Endpoint-Received: by B4 Relay for msingh2127@gmail.com/20261216 with auth_id=1898
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

rtw88 enters LPS with rlbm 1, so the firmware wakes up for the DTIM beacons
only. When the firmware has the beacon filter (FW_FEATURE_BCN_FILTER) it
watches the connection itself and mac80211 is told so with
IEEE80211_VIF_BEACON_FILTER. Without it, mac80211 monitors the connection
with the received beacons and declares beacon loss after 7 missing beacon
intervals. With a DTIM period of 2 or more too few beacons get through,
mac80211 keeps probing the AP and sometimes gives up and disconnects
(reason 3, locally generated).

RTL8822ES with a firmware without the beacon filter, AP with beacon
interval 100 TU and DTIM period 2, idle with power save on:

                          rlbm 1        rlbm 0
  beacons in 30 s         166 of 293    178 of 293
  beacon loss in 30 s     9             0
  disconnects in 20 min   19            0

Use rlbm 0 (listen to every beacon, still sleeping in between) when the
firmware has no beacon filter. Chips with the beacon filter keep rlbm 1.

Signed-off-by: Mayank Raut <msingh2127@gmail.com>
---
The measurements are from an RTL8822ES (support for it is not upstream
yet). Of the firmware in linux-firmware only the RTL8822C one has the
beacon filter, so this changes RTL8822B, RTL8821C, RTL8814A and the
8051-based chips; the RTL8822C keeps rlbm 1.

Developed with the help of an AI coding assistant (Claude); I reviewed
the change and tested it on a Jio JMSC200A (Amlogic S905X4) with the
RTL8822ES.
---
 drivers/net/wireless/realtek/rtw88/ps.c | 6 +++++-
 1 file changed, 5 insertions(+), 1 deletion(-)

diff --git a/drivers/net/wireless/realtek/rtw88/ps.c b/drivers/net/wireless/realtek/rtw88/ps.c
index 908d2ea35726..fe2b6cc9b8ff 100644
--- a/drivers/net/wireless/realtek/rtw88/ps.c
+++ b/drivers/net/wireless/realtek/rtw88/ps.c
@@ -241,7 +241,11 @@ static void rtw_enter_lps_core(struct rtw_dev *rtwdev)
 
 	conf->state = RTW_RF_OFF;
 	conf->awake_interval = 1;
-	conf->rlbm = 1;
+	/* Without the beacon filter of the firmware mac80211 monitors the
+	 * connection with the received beacons. Listen to every beacon then:
+	 * waking up only for DTIM beacons lets too few of them through.
+	 */
+	conf->rlbm = rtw_fw_feature_check(&rtwdev->fw, FW_FEATURE_BCN_FILTER) ? 1 : 0;
 	conf->smart_ps = 2;
 
 	rtw_coex_lps_notify(rtwdev, COEX_LPS_ENABLE);

---
base-commit: 6c17058df51333bde765894cdb421862187d8c9d
change-id: 20261216-rtw88-lps-beacons-a12425e35fac

Best regards,
--  
Mayank Raut <msingh2127@gmail.com>

