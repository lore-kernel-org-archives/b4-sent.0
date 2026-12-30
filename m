From: Sanju Sabu <sanjusabu@proton.me>
Date: Wed, 30 Dec 2026 21:08:02 +0530
Subject: [PATCH rtw-next] wifi: rtlwifi: btcoex: fix unreachable
 a2dp_bit_pool check
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261230-fix-btcoexist-conditions-v1-1-40d0bc1addc5@proton.me>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yWMQQ7CMAwEv1L5jKUmRaDyFcQhSV0whwTFLkSq+
 ndMOY52Z1YQqkwCl26FSm8WLtnAHTpIj5DvhDwZg+/9yfmhx5kbRk2FGotiKnliNUcwnqMPwQ/
 uOI5g+quSfff0Fap+MFNTuP0XWeKTkv7KsG1f97pftoYAAAA=
X-Change-ID: 20261230-fix-btcoexist-conditions-b7b2aa231499
To: Ping-Ke Shih <pkshih@realtek.com>
Cc: linux-wireless@vger.kernel.org, Sanju Sabu <sanjusabu@proton.me>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798645083; l=2019;
 i=sanjusabu@proton.me; s=20261227; h=from:subject:message-id;
 bh=3bGtn6nyk3KM+GYwPNBD3q1SCFV6MFByz8sd8uqPsAA=;
 b=kp7JnlzKrUWw92vMtNCXyYR4ghnj2tfoQi7SatsOBdGtZvybViRqMBk0Ojr/6iSa4r8eQFmEs
 4/Lclim0kgXCtLeHijlje0SAtbyqxskxi6okswikXhXizRMRx8KqHuA
X-Developer-Key: i=sanjusabu@proton.me; a=ed25519;
 pk=lR2xornkxiR2/9RtB4kNKtBavW2pFguT+kNRkWjADec=
X-Endpoint-Received: by B4 Relay for sanjusabu@proton.me/20261227 with auth_id=2006
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

In halbtc8723b1ant_ps_tdma(), a2dp_bit_pool >= 35 is tested before
>= 45, so the >= 45 branch can never be taken. Test the higher
threshold first, so that a bit pool of 45 or more sets
wifi_duration_adjust to -15 instead of -10.

Compile tested only.

Fixes: 0d4ae1422622 ("rtlwifi: btcoex: 23b 1ant: adjust wifi duration for bt a2dp")
Signed-off-by: Sanju Sabu <sanjusabu@proton.me>
---
 .../net/wireless/realtek/rtlwifi/btcoexist/halbtc8723b1ant.c | 12 ++++++------
 1 file changed, 6 insertions(+), 6 deletions(-)

diff --git a/drivers/net/wireless/realtek/rtlwifi/btcoexist/halbtc8723b1ant.c b/drivers/net/wireless/realtek/rtlwifi/btcoexist/halbtc8723b1ant.c
index 379193b24..e012cf512 100644
--- a/drivers/net/wireless/realtek/rtlwifi/btcoexist/halbtc8723b1ant.c
+++ b/drivers/net/wireless/realtek/rtlwifi/btcoexist/halbtc8723b1ant.c
@@ -1056,10 +1056,10 @@ static void halbtc8723b1ant_ps_tdma(struct btc_coexist *btcoexist,
 	if (coex_sta->scan_ap_num <= 5) {
 		wifi_duration_adjust = 5;
 
-		if (coex_sta->a2dp_bit_pool >= 35)
-			wifi_duration_adjust = -10;
-		else if (coex_sta->a2dp_bit_pool >= 45)
+		if (coex_sta->a2dp_bit_pool >= 45)
 			wifi_duration_adjust = -15;
+		else if (coex_sta->a2dp_bit_pool >= 35)
+			wifi_duration_adjust = -10;
 	} else if (coex_sta->scan_ap_num >= 40) {
 		wifi_duration_adjust = -15;
 
@@ -1075,10 +1075,10 @@ static void halbtc8723b1ant_ps_tdma(struct btc_coexist *btcoexist,
 	} else {
 		wifi_duration_adjust = 0;
 
-		if (coex_sta->a2dp_bit_pool >= 35)
-			wifi_duration_adjust = -10;
-		else if (coex_sta->a2dp_bit_pool >= 45)
+		if (coex_sta->a2dp_bit_pool >= 45)
 			wifi_duration_adjust = -15;
+		else if (coex_sta->a2dp_bit_pool >= 35)
+			wifi_duration_adjust = -10;
 	}
 
 	if ((type == 1) || (type == 2) || (type == 9) || (type == 11) ||

---
base-commit: ce5f3ec3f7a011efd8c840e40d880b1cb47cda6a
change-id: 20261230-fix-btcoexist-conditions-b7b2aa231499

Best regards,
--  
Sanju Sabu <sanjusabu@proton.me>

