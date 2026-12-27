From: Sanju Sabu <sanjusabu@proton.me>
Date: Sun, 27 Dec 2026 14:05:30 +0530
Subject: [PATCH] wifi: rtlwifi: btcoex: remove redundant branch in
 btc8723b2ant_ps_tdma
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261227-rtlwifi-cleanup-v1-1-91e31b875ef8@proton.me>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMTQ5AMBBA4avIrDXRikpcRSxGOxiRktZfIu6uW
 H6L9y4I5JkCVMkFnnYOPLsImSZgBnQ9CbbRoDKlpVKl8Ot0cMfCTIRuW4TGXGJBGq3NIVaLp47
 P71g3v8PWjmTWdwP3/QCMgq+QcwAAAA==
X-Change-ID: 20261227-rtlwifi-cleanup-6a31a5e6add3
To: Ping-Ke Shih <pkshih@realtek.com>
Cc: linux-wireless@vger.kernel.org, Sanju Sabu <sanjusabu@proton.me>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798360546; l=1214;
 i=sanjusabu@proton.me; s=20261227; h=from:subject:message-id;
 bh=Z7bBzThXrjy8ybGYfqiCJyDD0FO3O/jNSsDr1ghv4AQ=;
 b=ahUv3IpotyGrY+Ixl/dgvN2xxiRjpRL8ccx+j87iOmagD2WcOkXjeNO2UJa/yC4bOFp0DedRP
 bo1SpC0BJGFDORY6Q1Jo01qBMIu7ZWLl+HNF9HAIgFnX49qaCx/TEtJ
X-Developer-Key: i=sanjusabu@proton.me; a=ed25519;
 pk=lR2xornkxiR2/9RtB4kNKtBavW2pFguT+kNRkWjADec=
X-Endpoint-Received: by B4 Relay for sanjusabu@proton.me/20261227 with auth_id=2006
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Both the "a2dp_bit_pool >= 35" branch and the final else branch
set wifi_duration_adjust to -10. Remove the redundant condition.

No functional change. Not tested on hardware.

Signed-off-by: Sanju Sabu <sanjusabu@proton.me>
---
Remove a redundant else-if branch in the 8723b2ant code.
---
 drivers/net/wireless/realtek/rtlwifi/btcoexist/halbtc8723b2ant.c | 2 --
 1 file changed, 2 deletions(-)

diff --git a/drivers/net/wireless/realtek/rtlwifi/btcoexist/halbtc8723b2ant.c b/drivers/net/wireless/realtek/rtlwifi/btcoexist/halbtc8723b2ant.c
index dac0568f6..61728a057 100644
--- a/drivers/net/wireless/realtek/rtlwifi/btcoexist/halbtc8723b2ant.c
+++ b/drivers/net/wireless/realtek/rtlwifi/btcoexist/halbtc8723b2ant.c
@@ -1273,8 +1273,6 @@ static void btc8723b2ant_ps_tdma(struct btc_coexist *btcoexist, bool force_exec,
 	} else {
 		if (coex_sta->a2dp_bit_pool >= 45)
 			wifi_duration_adjust = -15;
-		else if (coex_sta->a2dp_bit_pool >= 35)
-			wifi_duration_adjust = -10;
 		else
 			wifi_duration_adjust = -10;
 	}

---
base-commit: 73726e7bf8e67ff0c71e4034a23d16afb6412304
change-id: 20261227-rtlwifi-cleanup-6a31a5e6add3

Best regards,
--  
Sanju Sabu <sanjusabu@proton.me>

