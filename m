From: Bryam Vargas <hexlabsecurity@proton.me>
Date: Fri, 18 Dec 2026 14:02:42 -0500
Subject: [PATCH wireless 2/3] wifi: cfg80211: stop scheduled scans of every
 interface type on leave
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261218-b4-disp-7d662483-v1-2-c7f5badeed9b@proton.me>
References: <20261218-b4-disp-7d662483-v1-0-c7f5badeed9b@proton.me>
In-Reply-To: <20261218-b4-disp-7d662483-v1-0-c7f5badeed9b@proton.me>
To: Johannes Berg <johannes@sipsolutions.net>
Cc: Luciano Coelho <coelho@ti.com>, Eliad Peller <eliad@wizery.com>, 
 "John W. Linville" <linville@tuxdriver.com>, linux-wireless@vger.kernel.org, 
 linux-kernel@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797620561; l=2829;
 i=hexlabsecurity@proton.me; s=default; h=from:subject:message-id;
 bh=cj/SZbeZHXn8R05CS2WwPX7xGFFaDEE91Onu5QeJQLw=;
 b=/Zm7Fq4zlKkfA6B9fhYqY6K7qoOaZdFnm+ICgOa7OBfG2R5lNZCUQgv9d4P43aUr4JsRh/+nN
 EZD40Xyp0epBkkJVmUnRDRi1uBGOnq++Guj2B3qHoIruxto63j0/6hq
X-Developer-Key: i=hexlabsecurity@proton.me; a=ed25519;
 pk=xw1AhCtQdvuoQc+bOQIYy9o8G++cp4/VniI2G/tc3G8=
X-Endpoint-Received: by B4 Relay for hexlabsecurity@proton.me/default with auth_id=893
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

cfg80211_leave_locked() stops scheduled scans only for stations and
P2P clients. A scheduled scan on any other interface type (AP, P2P GO,
mesh, IBSS, OCB) is still running when the interface is closed. At
NETDEV_DOWN, the WARN_ON in cfg80211_netdev_notifier_call() fires, and
the stop comes after the interface has left the driver. With mac80211,
that stop fails, and the request still points to the interface after
it is deleted.

Stop the interface's scheduled scans for every interface type, except
when only one link of an MLD leaves. The other callers of the leave
path now stop them too, as they already did for stations and P2P
clients: a type change, a regulatory leave, cfg80211_stop_iface() and
suspend without WoWLAN.

Fixes: 807f8a8c3004 ("cfg80211/nl80211: add support for scheduled scans")
Signed-off-by: Bryam Vargas <hexlabsecurity@proton.me>
---
The same model and kernel as 1/3. With this patch alone, the AP case in
1/3 has one stop at the close. The stop returns 0. There is no WARNING
and no report. A station whose stop fails still leaves mac80211's
pointer and cfg80211's request (KASAN as in 1/3): this patch does not
fix that case on its own.

A type change of an AP interface with a scheduled scan: mac80211
refuses it with -EBUSY, because mt7921u has no change_interface op. With
the series, the scan is stopped at the type change even though the
change fails. A later stop gets -ENOENT, with no report. Stations
already work this way. Without the series, the scan stays and the
later stop returns 0.
---
 net/wireless/core.c | 18 ++++++++++++------
 1 file changed, 12 insertions(+), 6 deletions(-)

diff --git a/net/wireless/core.c b/net/wireless/core.c
index 4e39db0c595c..2cd15881dd7d 100644
--- a/net/wireless/core.c
+++ b/net/wireless/core.c
@@ -1600,18 +1600,24 @@ void cfg80211_leave_locked(struct cfg80211_registered_device *rdev,
 	cfg80211_stop_radar_detection(wdev);
 	cfg80211_stop_background_radar_detection(wdev);
 
-	switch (wdev->iftype) {
-	case NL80211_IFTYPE_ADHOC:
-		cfg80211_leave_ibss(rdev, dev, true);
-		break;
-	case NL80211_IFTYPE_P2P_CLIENT:
-	case NL80211_IFTYPE_STATION:
+	/*
+	 * A scheduled scan can run on a netdev of any type. Stop it when the
+	 * interface stops operating, except when only one MLD link leaves.
+	 */
+	if (link_id < 0 || !wdev->valid_links) {
 		list_for_each_entry_safe(pos, tmp, &rdev->sched_scan_req_list,
 					 list) {
 			if (dev == pos->dev)
 				cfg80211_stop_sched_scan_req(rdev, pos, false);
 		}
+	}
 
+	switch (wdev->iftype) {
+	case NL80211_IFTYPE_ADHOC:
+		cfg80211_leave_ibss(rdev, dev, true);
+		break;
+	case NL80211_IFTYPE_P2P_CLIENT:
+	case NL80211_IFTYPE_STATION:
 #ifdef CONFIG_CFG80211_WEXT
 		kfree(wdev->wext.ie);
 		wdev->wext.ie = NULL;

-- 
2.56.1

