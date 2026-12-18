From: Bryam Vargas <hexlabsecurity@proton.me>
Date: Fri, 18 Dec 2026 14:02:43 -0500
Subject: [PATCH wireless 3/3] wifi: cfg80211: remove a sched scan request
 whose stop fails at close
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261218-b4-disp-7d662483-v1-3-c7f5badeed9b@proton.me>
References: <20261218-b4-disp-7d662483-v1-0-c7f5badeed9b@proton.me>
In-Reply-To: <20261218-b4-disp-7d662483-v1-0-c7f5badeed9b@proton.me>
To: Johannes Berg <johannes@sipsolutions.net>
Cc: Luciano Coelho <coelho@ti.com>, Eliad Peller <eliad@wizery.com>, 
 "John W. Linville" <linville@tuxdriver.com>, linux-wireless@vger.kernel.org, 
 linux-kernel@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797620561; l=2940;
 i=hexlabsecurity@proton.me; s=default; h=from:subject:message-id;
 bh=OKEpaUvfbf3+0Og/oJwJPIPBu6K8sKFcvODbQWYwi48=;
 b=1NOYwX6sSO67kwFdDwcRNGqheviuO1LsB/l1MSaaqbRs4zJfEUo0bAK6mO5yHCCbsy8GEw4bp
 NWSSVa3Tq3LAenHT+SDET81A6pRi9D+DA3uHX1MS0e1GgwSItmlNmLX
X-Developer-Key: i=hexlabsecurity@proton.me; a=ed25519;
 pk=xw1AhCtQdvuoQc+bOQIYy9o8G++cp4/VniI2G/tc3G8=
X-Endpoint-Received: by B4 Relay for hexlabsecurity@proton.me/default with auth_id=893
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

At NETDEV_DOWN, a scheduled scan request that still points to the
netdev gets a WARN_ON and a stop. If that stop fails, the request stays
on the list with req->dev pointing to the netdev, which is freed when
the interface is deleted. A later stop request or a results event then
reads freed memory.

If the stop fails, remove the request anyway. Look it up again by its
id first: the driver may have removed it during the failed stop. The
WARN_ON stays. With "wifi: mac80211: end a scheduled scan when its
interface is stopped", mac80211 ends the scan before NETDEV_DOWN. So a
driver reaches the removal only if it does not use mac80211 and its
stop op fails both at NETDEV_GOING_DOWN and at NETDEV_DOWN.

Fixes: 807f8a8c3004 ("cfg80211/nl80211: add support for scheduled scans")
Signed-off-by: Bryam Vargas <hexlabsecurity@proton.me>
---
The same model and kernel as 1/3, with 2/3 and this patch but without
1/3. The run is the failed-stop case in 1/3: a station whose stop
fails. At NETDEV_DOWN the WARN_ON and
"Failed check-sdata-in-driver check" fire, and the request is removed:
a later stop gets -ENOENT, with no report. In a second run, a probe
response received after the delete still reads mac80211's pointer
("BUG: KASAN: use-after-free in ieee80211_scan_accept_presp").
So on mac80211 this patch needs 1/3: without 1/3, that read stays.

With the whole series, a mac80211 driver does not reach the removal.
The removal is for a driver whose stop fails at NETDEV_GOING_DOWN and
again at NETDEV_DOWN. By reading, I found no such driver in the tree.
The removal ran only in the run above (mac80211 without 1/3). The
lookup that finds the request already gone was not run. cfg80211's own
read of req->dev was not reached in these runs: mac80211's read comes
first.

The WARN_ON is not new, and this patch does not change when it fires.
The patch adds only the removal, after the WARN_ON.
---
 net/wireless/core.c | 15 +++++++++++++--
 1 file changed, 13 insertions(+), 2 deletions(-)

diff --git a/net/wireless/core.c b/net/wireless/core.c
index 2cd15881dd7d..fc4fa08c4ea7 100644
--- a/net/wireless/core.c
+++ b/net/wireless/core.c
@@ -1863,8 +1863,19 @@ static int cfg80211_netdev_notifier_call(struct notifier_block *nb,
 
 		list_for_each_entry_safe(pos, tmp,
 					 &rdev->sched_scan_req_list, list) {
-			if (WARN_ON(pos->dev == wdev->netdev))
-				cfg80211_stop_sched_scan_req(rdev, pos, false);
+			u64 reqid = pos->reqid;
+
+			if (!WARN_ON(pos->dev == wdev->netdev))
+				continue;
+
+			/*
+			 * The request points to this netdev and cannot stay.
+			 * If the driver does not stop it, remove it anyway.
+			 * Look it up again by id: the driver may have removed
+			 * it during the failed stop.
+			 */
+			if (cfg80211_stop_sched_scan_req(rdev, pos, false))
+				__cfg80211_stop_sched_scan(rdev, reqid, true);
 		}
 
 		rdev->opencount--;

-- 
2.56.1

