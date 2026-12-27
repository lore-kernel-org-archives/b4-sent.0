From: Sanju Sabu <sanjusabu@proton.me>
Date: Sun, 27 Dec 2026 14:41:17 +0530
Subject: [PATCH 1/2] wifi: rtlwifi: btcoex: remove redundant max_interval
 branches
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261227-rtlwifi-cleanup-2-v1-1-29a4763e4ecd@proton.me>
References: <20261227-rtlwifi-cleanup-2-v1-0-29a4763e4ecd@proton.me>
In-Reply-To: <20261227-rtlwifi-cleanup-2-v1-0-29a4763e4ecd@proton.me>
To: Ping-Ke Shih <pkshih@realtek.com>
Cc: linux-wireless@vger.kernel.org, Sanju Sabu <sanjusabu@proton.me>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798362874; l=2451;
 i=sanjusabu@proton.me; s=20261227; h=from:subject:message-id;
 bh=t7zwPlOoZpZme/2ewCNs9Ziqnj9S2UULbaH/zX/2nkg=;
 b=fFK+cDLiQhrRV6JffkSOTA4PV8EceVHHdgXeW0korf1uaq9Ibfa76xJPrDtTKE2PYGqpH7eaj
 qhrT1px2RTKDo+Z5ecMVQYkR0VxKUE1+zX4z451WfGJnoyA4r1C8meP
X-Developer-Key: i=sanjusabu@proton.me; a=ed25519;
 pk=lR2xornkxiR2/9RtB4kNKtBavW2pFguT+kNRkWjADec=
X-Endpoint-Received: by B4 Relay for sanjusabu@proton.me/20261227 with auth_id=2006
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The max_interval == 3 branches in
btc8723b2ant_tdma_duration_adjust() are redundant.
Remove them.

No functional change intended. Not tested on hardware.

Signed-off-by: Sanju Sabu <sanjusabu@proton.me>
---
 .../realtek/rtlwifi/btcoexist/halbtc8723b2ant.c      | 20 --------------------
 1 file changed, 20 deletions(-)

diff --git a/drivers/net/wireless/realtek/rtlwifi/btcoexist/halbtc8723b2ant.c b/drivers/net/wireless/realtek/rtlwifi/btcoexist/halbtc8723b2ant.c
index dac0568f6..44b58e0fc 100644
--- a/drivers/net/wireless/realtek/rtlwifi/btcoexist/halbtc8723b2ant.c
+++ b/drivers/net/wireless/realtek/rtlwifi/btcoexist/halbtc8723b2ant.c
@@ -1805,11 +1805,6 @@ static void btc8723b2ant_tdma_duration_adjust(struct btc_coexist *btcoexist,
 							     NORMAL_EXEC,
 							     true, 14);
 					coex_dm->ps_tdma_du_adj_type = 14;
-				} else if (max_interval == 3) {
-					btc8723b2ant_ps_tdma(btcoexist,
-							     NORMAL_EXEC,
-							     true, 15);
-					coex_dm->ps_tdma_du_adj_type = 15;
 				} else {
 					btc8723b2ant_ps_tdma(btcoexist,
 							     NORMAL_EXEC,
@@ -1827,11 +1822,6 @@ static void btc8723b2ant_tdma_duration_adjust(struct btc_coexist *btcoexist,
 							     NORMAL_EXEC,
 							     true, 10);
 					coex_dm->ps_tdma_du_adj_type = 10;
-				} else if (max_interval == 3) {
-					btc8723b2ant_ps_tdma(btcoexist,
-							     NORMAL_EXEC,
-						     true, 11);
-					coex_dm->ps_tdma_du_adj_type = 11;
 				} else {
 					btc8723b2ant_ps_tdma(btcoexist,
 							     NORMAL_EXEC,
@@ -1851,11 +1841,6 @@ static void btc8723b2ant_tdma_duration_adjust(struct btc_coexist *btcoexist,
 							     NORMAL_EXEC,
 							     true, 6);
 					coex_dm->ps_tdma_du_adj_type = 6;
-				} else if (max_interval == 3) {
-					btc8723b2ant_ps_tdma(btcoexist,
-							     NORMAL_EXEC,
-							     true, 7);
-					coex_dm->ps_tdma_du_adj_type = 7;
 				} else {
 					btc8723b2ant_ps_tdma(btcoexist,
 							     NORMAL_EXEC,
@@ -1873,11 +1858,6 @@ static void btc8723b2ant_tdma_duration_adjust(struct btc_coexist *btcoexist,
 							     NORMAL_EXEC,
 							     true, 2);
 					coex_dm->ps_tdma_du_adj_type = 2;
-				} else if (max_interval == 3) {
-					btc8723b2ant_ps_tdma(btcoexist,
-							     NORMAL_EXEC,
-							     true, 3);
-					coex_dm->ps_tdma_du_adj_type = 3;
 				} else {
 					btc8723b2ant_ps_tdma(btcoexist,
 							     NORMAL_EXEC,

-- 
2.98.0

