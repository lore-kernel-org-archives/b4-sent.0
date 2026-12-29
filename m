From: =?utf-8?q?Eren_=C3=96zen?= <erenozen@protonmail.com>
Date: Tue, 29 Dec 2026 16:09:09 +0300
Subject: [PATCH rtw-next 5/5] wifi: rtw88: keep receiving all beacons in
 monitor mode after a scan
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
Message-Id: <20261229-rtw88-hw-scan-fixes-v1-5-d74a1b17213c@protonmail.com>
References: <20261229-rtw88-hw-scan-fixes-v1-0-d74a1b17213c@protonmail.com>
In-Reply-To: <20261229-rtw88-hw-scan-fixes-v1-0-d74a1b17213c@protonmail.com>
To: Ping-Ke Shih <pkshih@realtek.com>
Cc: linux-wireless@vger.kernel.org, stable@vger.kernel.org, 
 =?utf-8?q?Eren_=C3=96zen?= <erenozen@protonmail.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798549745; l=1318;
 i=erenozen@protonmail.com; s=20261110; h=from:subject:message-id;
 bh=awXJgZmeu32R0wQGL5QF9uZqcLXnF6Gv+lgEy5rUULs=;
 b=HNF46NmZzHFBAFmQcUrMjgfnaZinAXUrhaD/AQ8FqZjgNJtyGKD3IwqZfkuwDZG2Pqof+/T1J
 /leTrcmOkwyApvkaBEFY6yjGm789/0Z+J1r+6qghW0E74oC3NU06SvA
X-Developer-Key: i=erenozen@protonmail.com; a=ed25519;
 pk=tPAwfVmIbYF3QziJ3LcoTIZDU12BsjVK+EkAB9nN1gA=
X-Endpoint-Received: by B4 Relay for erenozen@protonmail.com/20261110 with auth_id=1479
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The beacon filter (BIT_CBSSID_BCN) is turned off for a scan and always
turned on when the scan ends. A monitor interface needs it off, so after a
scan it no longer gets the beacons of other networks.

Don't turn the filter on while there is a monitor interface.

Found with the help of an AI assistant. Tested on RTL8822CE with tcpdump
on channel 1: 18 beacons in 3 seconds before a scan and 1 after it. With
this patch it was 19 before and 18 after.

Fixes: 10d162b2ed39 ("rtw88: 8822c: add ieee80211_ops::hw_scan")
Cc: stable@vger.kernel.org
Signed-off-by: Eren Özen <erenozen@protonmail.com>
---
 drivers/net/wireless/realtek/rtw88/fw.c | 3 ++-
 1 file changed, 2 insertions(+), 1 deletion(-)

diff --git a/drivers/net/wireless/realtek/rtw88/fw.c b/drivers/net/wireless/realtek/rtw88/fw.c
index d715b1ca2..e5cb42829 100644
--- a/drivers/net/wireless/realtek/rtw88/fw.c
+++ b/drivers/net/wireless/realtek/rtw88/fw.c
@@ -2431,7 +2431,8 @@ void rtw_hw_scan_complete(struct rtw_dev *rtwdev, struct ieee80211_vif *vif,
 	if (!vif)
 		return;
 
-	rtwdev->hal.rcr |= BIT_CBSSID_BCN;
+	if (!(rtwdev->hw->conf.flags & IEEE80211_CONF_MONITOR))
+		rtwdev->hal.rcr |= BIT_CBSSID_BCN;
 	rtw_write32(rtwdev, REG_RCR, rtwdev->hal.rcr);
 
 	rtw_core_scan_complete(rtwdev, vif, true);

-- 
2.56.1

