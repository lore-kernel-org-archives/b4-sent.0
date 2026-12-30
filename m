From: Sanju Sabu <sanjusabu@proton.me>
Date: Wed, 30 Dec 2026 21:40:31 +0530
Subject: [PATCH rtw-next] wifi: rtlwifi: btcoex: merge identical coex table
 cases
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261230-fix-coex-table-cases-v1-1-26005fe8e2c5@proton.me>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yWMywrCMBBFf6XM2oE2Plr8Felimlx1RFLJRA2U/
 rtRl4d7z1nIkBRGx2ahhJeazrFCt2nIXyVewBoqk2vdoXPbls9a2M8onGW6g70YjId+6IOXvds
 Foao+Eurvlz1Rym+OKJnG/2LP6Qafv1Va1w8gs6m9ggAAAA==
X-Change-ID: 20261230-fix-coex-table-cases-8787dca524da
To: Ping-Ke Shih <pkshih@realtek.com>
Cc: linux-wireless@vger.kernel.org, Sanju Sabu <sanjusabu@proton.me>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798647032; l=1698;
 i=sanjusabu@proton.me; s=20261227; h=from:subject:message-id;
 bh=gaW1vImGvfheul5ZrPpyz5yoV2Wh70BL8BZsljhdZ9Q=;
 b=NaW2WSlX22LivGByyghfKu39IN1tRtmXLPusZIdzf1EwyFods4NH94gAWRcpsGDW/BpAbfJJb
 xCoFQLarnMkAvGRvAqDHAql7S8+p+dykd2EqSwafZADqmfkfDgCqu0q
X-Developer-Key: i=sanjusabu@proton.me; a=ed25519;
 pk=lR2xornkxiR2/9RtB4kNKtBavW2pFguT+kNRkWjADec=
X-Endpoint-Received: by B4 Relay for sanjusabu@proton.me/20261227 with auth_id=2006
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

In btc8723b2ant_coex_table_with_type(), cases 7 to 12 use the
same coex table values. Let them share one body.

No functional change intended. Compile tested only.

Signed-off-by: Sanju Sabu <sanjusabu@proton.me>
---
 .../wireless/realtek/rtlwifi/btcoexist/halbtc8723b2ant.c  | 15 ---------------
 1 file changed, 15 deletions(-)

diff --git a/drivers/net/wireless/realtek/rtlwifi/btcoexist/halbtc8723b2ant.c b/drivers/net/wireless/realtek/rtlwifi/btcoexist/halbtc8723b2ant.c
index dac0568f6..ab385a109 100644
--- a/drivers/net/wireless/realtek/rtlwifi/btcoexist/halbtc8723b2ant.c
+++ b/drivers/net/wireless/realtek/rtlwifi/btcoexist/halbtc8723b2ant.c
@@ -942,25 +942,10 @@ static void btc8723b2ant_coex_table_with_type(struct btc_coexist *btcoexist,
 					0x5a5a5a5a, 0xffffff, 0x3);
 		break;
 	case 7:
-		btc8723b2ant_coex_table(btcoexist, force_exec, 0x55dd55dd,
-					0x5ada5ada, 0xffffff, 0x3);
-		break;
 	case 8:
-		btc8723b2ant_coex_table(btcoexist, force_exec, 0x55dd55dd,
-					0x5ada5ada, 0xffffff, 0x3);
-		break;
 	case 9:
-		btc8723b2ant_coex_table(btcoexist, force_exec, 0x55dd55dd,
-					0x5ada5ada, 0xffffff, 0x3);
-		break;
 	case 10:
-		btc8723b2ant_coex_table(btcoexist, force_exec, 0x55dd55dd,
-					0x5ada5ada, 0xffffff, 0x3);
-		break;
 	case 11:
-		btc8723b2ant_coex_table(btcoexist, force_exec, 0x55dd55dd,
-					0x5ada5ada, 0xffffff, 0x3);
-		break;
 	case 12:
 		btc8723b2ant_coex_table(btcoexist, force_exec, 0x55dd55dd,
 					0x5ada5ada, 0xffffff, 0x3);

---
base-commit: ce5f3ec3f7a011efd8c840e40d880b1cb47cda6a
change-id: 20261230-fix-coex-table-cases-8787dca524da

Best regards,
--  
Sanju Sabu <sanjusabu@proton.me>

