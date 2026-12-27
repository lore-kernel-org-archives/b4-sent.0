From: Sanju Sabu <sanjusabu@proton.me>
Date: Sun, 27 Dec 2026 14:41:18 +0530
Subject: [PATCH 2/2] wifi: rtlwifi: btcoex: merge identical cur_ps_tdma
 branches
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261227-rtlwifi-cleanup-2-v1-2-29a4763e4ecd@proton.me>
References: <20261227-rtlwifi-cleanup-2-v1-0-29a4763e4ecd@proton.me>
In-Reply-To: <20261227-rtlwifi-cleanup-2-v1-0-29a4763e4ecd@proton.me>
To: Ping-Ke Shih <pkshih@realtek.com>
Cc: linux-wireless@vger.kernel.org, Sanju Sabu <sanjusabu@proton.me>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798362874; l=1540;
 i=sanjusabu@proton.me; s=20261227; h=from:subject:message-id;
 bh=J1HR7cSZy1+7GuIqqe7WUwkWmpI53v1UtCVxeIcbC14=;
 b=3hGUZ0LkLETl2YnL1yeEs66LkO9HVOoXxW7eBheIZtzFDM3cZSXdMy16vMw2TWqDGnfqgZgLF
 oPIkX/ps4ThADO3yoqDl9nEfZabPbFQPVzjA3YaRfaxTy0zFrB41pkx
X-Developer-Key: i=sanjusabu@proton.me; a=ed25519;
 pk=lR2xornkxiR2/9RtB4kNKtBavW2pFguT+kNRkWjADec=
X-Endpoint-Received: by B4 Relay for sanjusabu@proton.me/20261227 with auth_id=2006
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

In btc8821a2ant_tdma_duration_adjust(), the branches for
cur_ps_tdma values 12, 11 and 10 have identical bodies.
Combine them into a single condition.

No functional change intended. Not tested on hardware.

Signed-off-by: Sanju Sabu <sanjusabu@proton.me>
---
 .../wireless/realtek/rtlwifi/btcoexist/halbtc8821a2ant.c | 16 +++-------------
 1 file changed, 3 insertions(+), 13 deletions(-)

diff --git a/drivers/net/wireless/realtek/rtlwifi/btcoexist/halbtc8821a2ant.c b/drivers/net/wireless/realtek/rtlwifi/btcoexist/halbtc8821a2ant.c
index e9045551e..5e3d866d2 100644
--- a/drivers/net/wireless/realtek/rtlwifi/btcoexist/halbtc8821a2ant.c
+++ b/drivers/net/wireless/realtek/rtlwifi/btcoexist/halbtc8821a2ant.c
@@ -2541,19 +2541,9 @@ static void btc8821a2ant_tdma_duration_adjust(struct btc_coexist *btcoexist,
 							true, 3);
 						coex_dm->ps_tdma_du_adj_type =
 							3;
-					} else if (coex_dm->cur_ps_tdma == 12) {
-						btc8821a2ant_ps_tdma(
-							btcoexist, NORMAL_EXEC,
-							true, 11);
-						coex_dm->ps_tdma_du_adj_type =
-							11;
-					} else if (coex_dm->cur_ps_tdma == 11) {
-						btc8821a2ant_ps_tdma(
-							btcoexist, NORMAL_EXEC,
-							true, 11);
-						coex_dm->ps_tdma_du_adj_type =
-							11;
-					} else if (coex_dm->cur_ps_tdma == 10) {
+					} else if (coex_dm->cur_ps_tdma == 12 ||
+						   coex_dm->cur_ps_tdma == 11 ||
+						   coex_dm->cur_ps_tdma == 10) {
 						btc8821a2ant_ps_tdma(
 							btcoexist, NORMAL_EXEC,
 							true, 11);

-- 
2.98.0

