From: Bin Kong <0x200kb@gmail.com>
Date: Sun, 27 Dec 2026 02:05:27 +0800
Subject: [PATCH] wifi: wcn36xx: Use v0 STA and BSS config for WCN3660 fw
 0.1.1.0
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261227-lumia-05-wcn36xx-v0-v1-1-92dd359fca5b@gmail.com>
X-B4-Tracking: v=1; b=H4sIAOYBMGsC/yXMyw6CMBBA0V8hs3aSPrQEfsWwKHWAMVBNy6MJ4
 d+tsDyLe3eIFJgi1MUOgVaO/PEZ8laAG6zvCfmVDUooI5UocVwmtigeuDmvTUq4ClTWaWm6e6V
 LDbn8Buo4nddnczku7Zvc/F/BcfwA9O9jhXcAAAA=
X-Change-ID: 20261207-lumia-05-wcn36xx-v0-2ac316f49373
To: Loic Poulain <loic.poulain@oss.qualcomm.com>, 
 Jeff Johnson <jjohnson@kernel.org>
Cc: linux-wireless@vger.kernel.org, linux-kernel@vger.kernel.org, 
 wcn36xx@lists.infradead.org, Bin Kong <0x200kb@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798308328; l=2946;
 i=0x200kb@gmail.com; s=lumia-b4; h=from:subject:message-id;
 bh=Kna6tEIWK6goBZt8q4Sn/bpfs2yUrYbl/UrJVjR6p10=;
 b=7VxS+JoWWeBxrb1TWuyh3ZD33n6uWDC2NiwGAtr8qpMbMDqpOmXHQB+ELokLdnQBZdr15eMMP
 qSap3Zt/EcxCf9S6k8ttuNmbgCSz1CHOc6bwtGz5g6yKREQanF886ml
X-Developer-Key: i=0x200kb@gmail.com; a=ed25519;
 pk=JxrXstI7t0Ch0PtgQy9T7B6frkqCxfLPD8H4RK9kxxU=
X-Endpoint-Received: by B4 Relay for 0x200kb@gmail.com/lumia-b4 with auth_id=1779
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

WCN3660 firmware 0.1.1.0 shipped on MSM8960 Nokia Lumia devices uses the
v0 HAL STA and BSS configuration message layout rather than v1. Sending v1
messages causes STA/BSS configuration to fail during association.

Select the v0 STA and BSS helpers when RF_IRIS_WCN3660 is running firmware
0.1.1.0, in addition to firmware 1.2.2.24.

Tested on Nokia Lumia 1020 (MSM8960 / WCN3660 fw 0.1.1.0): 5 GHz WPA2
association and 48 MiB download with zero SHA-256 errors.

Signed-off-by: Bin Kong <0x200kb@gmail.com>
---
Base: linux-next (next-20261221)

Note: wcn36xx_smd_missed_beacon_ind() also special-cases fw 1.2.2.24, but
was left unchanged as missed-beacon indication format on fw 0.1.1.0 has
not been verified.

Tool disclosure: an AI coding assistant assisted with debugging the
association failure and drafting this patch; the fix was verified on real
WCN3660 hardware (Nokia Lumia 1020 RM-875) running Linux 6.12 and rebased
onto linux-next (next-20261221).
---
 drivers/net/wireless/ath/wcn36xx/smd.c | 19 +++++++++++++------
 1 file changed, 13 insertions(+), 6 deletions(-)

diff --git a/drivers/net/wireless/ath/wcn36xx/smd.c b/drivers/net/wireless/ath/wcn36xx/smd.c
index 32dec45db..317c55bf3 100644
--- a/drivers/net/wireless/ath/wcn36xx/smd.c
+++ b/drivers/net/wireless/ath/wcn36xx/smd.c
@@ -1494,6 +1494,13 @@ static int wcn36xx_smd_config_sta_v0(struct wcn36xx *wcn,
 	return wcn36xx_smd_send_and_wait(wcn, msg.header.len);
 }
 
+static bool wcn36xx_uses_v0_sta_bss(struct wcn36xx *wcn)
+{
+	return wcn36xx_is_fw_version(wcn, 1, 2, 2, 24) ||
+	       (wcn->rf_id == RF_IRIS_WCN3660 &&
+		wcn36xx_is_fw_version(wcn, 0, 1, 1, 0));
+}
+
 int wcn36xx_smd_config_sta(struct wcn36xx *wcn, struct ieee80211_vif *vif,
 			   struct ieee80211_sta *sta)
 {
@@ -1501,10 +1508,10 @@ int wcn36xx_smd_config_sta(struct wcn36xx *wcn, struct ieee80211_vif *vif,
 
 	mutex_lock(&wcn->hal_mutex);
 
-	if (!wcn36xx_is_fw_version(wcn, 1, 2, 2, 24))
-		ret = wcn36xx_smd_config_sta_v1(wcn, vif, sta);
-	else
+	if (wcn36xx_uses_v0_sta_bss(wcn))
 		ret = wcn36xx_smd_config_sta_v0(wcn, vif, sta);
+	else
+		ret = wcn36xx_smd_config_sta_v1(wcn, vif, sta);
 
 	if (ret) {
 		wcn36xx_err("Sending hal_config_sta failed\n");
@@ -1828,10 +1835,10 @@ int wcn36xx_smd_config_bss(struct wcn36xx *wcn, struct ieee80211_vif *vif,
 
 	mutex_lock(&wcn->hal_mutex);
 
-	if (!wcn36xx_is_fw_version(wcn, 1, 2, 2, 24))
-		ret = wcn36xx_smd_config_bss_v1(wcn, vif, sta, bssid, update);
-	else
+	if (wcn36xx_uses_v0_sta_bss(wcn))
 		ret = wcn36xx_smd_config_bss_v0(wcn, vif, sta, bssid, update);
+	else
+		ret = wcn36xx_smd_config_bss_v1(wcn, vif, sta, bssid, update);
 
 	if (ret) {
 		wcn36xx_err("Sending hal_config_bss failed\n");

---
base-commit: 742bc5bf1c12d4ca86de3d45fc3347781332dd54
change-id: 20261207-lumia-05-wcn36xx-v0-2ac316f49373

Best regards,
--  
Bin Kong <0x200kb@gmail.com>

