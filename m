From: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
Date: Tue, 01 Dec 2026 02:55:45 +0400
Subject: [PATCH wireless-next] wifi: wlcore: Fix runtime PM put after
 failed resume in sta_statistics
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261201-s2p-c07-v1-1-0f6a0fffa96d@mbzuai.ac.ae>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yWM0QqCQBBFf0XmuQF3pRX7lejBxmuNyCY7WoL47
 235eDiHs5EhKYwuxUYJbzV9xQzuVJA82/gAa5eZfOmDc75h8xNLWXNVhdoFaVrpzpTrKaHX9X+
 60kcTRphxxDrT7dC23AfI/LvRvn8BYxkEJ3oAAAA=
X-Change-ID: 20261129-s2p-c07-336716c9acd5
To: Minghao Chi <chi.minghao@zte.com.cn>, Kalle Valo <kvalo@kernel.org>
Cc: linux-wireless@vger.kernel.org, 
 Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796079346; l=1574;
 i=arina.kharlamova@mbzuai.ac.ae; s=20261123; h=from:subject:message-id;
 bh=ePpQn9U7pBuZU/wRxHqQb6ipXeZQm9Abf7qo229mukM=;
 b=9/vqcE7IqD/DMisFSE/ONueK22s4k1fdiJBS+YBxz461OAE6CiJHKojzlaYCCkQlG2vTobgc8
 j31ceXbQdgEDIaH7UzH1uhabTCwH3UuMv1uhUPA3EywHSVHrmd/PjbY
X-Developer-Key: i=arina.kharlamova@mbzuai.ac.ae; a=ed25519;
 pk=DzQWwMpUtJvSDuzprqvRdbrC72n4Sq8dW6cq3NRt2Mk=
X-Endpoint-Received: by B4 Relay for arina.kharlamova@mbzuai.ac.ae/20261123 with auth_id=1625
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When the resume fails, wlcore_op_sta_statistics() jumps to out_sleep,
which calls pm_runtime_put_autosuspend(). The usage count was never
taken, so this drops a count that belongs to someone else.

The bug came with the switch to runtime PM: the error path then called
pm_runtime_put_noidle() and still jumped to out_sleep, so the count was
dropped twice. The later conversion to pm_runtime_resume_and_get()
removed the put_noidle() but kept the jump.

Jump to out instead, like the other callers in this file.

Fixes: fa2648a34e73 ("wlcore: Add support for runtime PM")
Signed-off-by: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
---
Found by checks derived from the spec2patch kernel API specifications,
with the help of an AI coding assistant (Claude); I reviewed the
analysis and the fix.
---
 drivers/net/wireless/ti/wlcore/main.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/drivers/net/wireless/ti/wlcore/main.c b/drivers/net/wireless/ti/wlcore/main.c
index 26aabf4ea127..94ad11b8d74e 100644
--- a/drivers/net/wireless/ti/wlcore/main.c
+++ b/drivers/net/wireless/ti/wlcore/main.c
@@ -5811,7 +5811,7 @@ static void wlcore_op_sta_statistics(struct ieee80211_hw *hw,
 
 	ret = pm_runtime_resume_and_get(wl->dev);
 	if (ret < 0)
-		goto out_sleep;
+		goto out;
 
 	ret = wlcore_acx_average_rssi(wl, wlvif, &rssi_dbm);
 	if (ret < 0)

---
base-commit: 25faec9ce61c01fb45abf812a222c5b43c3cd5c5
change-id: 20261129-s2p-c07-336716c9acd5

Best regards,
--  
Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>

