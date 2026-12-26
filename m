From: Bin Kong <0x200kb@gmail.com>
Date: Sun, 27 Dec 2026 02:09:55 +0800
Subject: [PATCH 2/2] wifi: wcn36xx: Initialize vif_list before opening SMD
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261227-lumia-09-wcn36xx-smd-init-v1-2-f4c5d8bae3fc@gmail.com>
References: <20261227-lumia-09-wcn36xx-smd-init-v1-0-f4c5d8bae3fc@gmail.com>
In-Reply-To: <20261227-lumia-09-wcn36xx-smd-init-v1-0-f4c5d8bae3fc@gmail.com>
To: Loic Poulain <loic.poulain@oss.qualcomm.com>, 
 Jeff Johnson <jjohnson@kernel.org>
Cc: linux-wireless@vger.kernel.org, wcn36xx@lists.infradead.org, 
 linux-kernel@vger.kernel.org, stable@vger.kernel.org, 
 Bin Kong <0x200kb@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798308595; l=1448;
 i=0x200kb@gmail.com; s=lumia-b4; h=from:subject:message-id;
 bh=rS3Xh9WOEQsugSs9Gy0UJqi+LMQ9FINTUx3KR/ii598=;
 b=9+NVH7p6hWvLAfqViGZ5AFzGZZa1VIBB3B7EPFls7RPaPw0s5XE/d4h77W1kpD1GPUH8qnKPU
 /wfhceuihOkDLkQuN5xJctas2558EQlNiY1dmDz6qiJVVAs0CrjsBKh
X-Developer-Key: i=0x200kb@gmail.com; a=ed25519;
 pk=JxrXstI7t0Ch0PtgQy9T7B6frkqCxfLPD8H4RK9kxxU=
X-Endpoint-Received: by B4 Relay for 0x200kb@gmail.com/lumia-b4 with auth_id=1779
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

wcn36xx_start() initializes wcn->vif_list at the very end of the
function, after wcn36xx_smd_open() has already enabled the indication
workqueue. Several indication handlers (such as
wcn36xx_smd_missed_beacon_ind() and
wcn36xx_smd_delete_sta_context_ind()) iterate wcn->vif_list, so an
indication arriving during start can dereference an uninitialized list
head.

Initialize wcn->vif_list before calling wcn36xx_smd_open().

Tested on Nokia Lumia 1020 (MSM8960 / WCN3660).

Fixes: 8e84c2582169 ("wcn36xx: mac80211 driver for Qualcomm WCN3660/WCN3680 hardware")
Cc: stable@vger.kernel.org
Signed-off-by: Bin Kong <0x200kb@gmail.com>
---
 drivers/net/wireless/ath/wcn36xx/main.c | 3 ++-
 1 file changed, 2 insertions(+), 1 deletion(-)

diff --git a/drivers/net/wireless/ath/wcn36xx/main.c b/drivers/net/wireless/ath/wcn36xx/main.c
index 56afbd451..b3cfcb6ca 100644
--- a/drivers/net/wireless/ath/wcn36xx/main.c
+++ b/drivers/net/wireless/ath/wcn36xx/main.c
@@ -211,6 +211,8 @@ static int wcn36xx_start(struct ieee80211_hw *hw)
 
 	wcn36xx_dbg(WCN36XX_DBG_MAC, "mac start\n");
 
+	INIT_LIST_HEAD(&wcn->vif_list);
+
 	/* SMD initialization */
 	ret = wcn36xx_smd_open(wcn);
 	if (ret) {
@@ -260,7 +262,6 @@ static int wcn36xx_start(struct ieee80211_hw *hw)
 
 	wcn36xx_debugfs_init(wcn);
 
-	INIT_LIST_HEAD(&wcn->vif_list);
 	spin_lock_init(&wcn->dxe_lock);
 	spin_lock_init(&wcn->survey_lock);
 

-- 
2.52.1

