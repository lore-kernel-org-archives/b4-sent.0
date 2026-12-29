From: =?utf-8?q?Eren_=C3=96zen?= <erenozen@protonmail.com>
Date: Tue, 29 Dec 2026 16:09:05 +0300
Subject: [PATCH rtw-next 1/5] wifi: rtw88: don't lose the hw_scan error
 while an AP is active
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
Message-Id: <20261229-rtw88-hw-scan-fixes-v1-1-d74a1b17213c@protonmail.com>
References: <20261229-rtw88-hw-scan-fixes-v1-0-d74a1b17213c@protonmail.com>
In-Reply-To: <20261229-rtw88-hw-scan-fixes-v1-0-d74a1b17213c@protonmail.com>
To: Ping-Ke Shih <pkshih@realtek.com>
Cc: linux-wireless@vger.kernel.org, stable@vger.kernel.org, 
 =?utf-8?q?Eren_=C3=96zen?= <erenozen@protonmail.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798549745; l=1541;
 i=erenozen@protonmail.com; s=20261110; h=from:subject:message-id;
 bh=VCO9Bx1ACKX0futfzznlm3Io8CLeebSpFalKg80397E=;
 b=8OejG3hyTuFLJQt2BLNfLqftkTn3D2SwzgjugEM+HfgasbVuOOrrYDz7zUmHpF55mTLpCjObR
 9hDSGSomR57C6J/TvrdRTHL6H/c2vBGYcF2G93Rg7IY62O6o3l9PMqG
X-Developer-Key: i=erenozen@protonmail.com; a=ed25519;
 pk=tPAwfVmIbYF3QziJ3LcoTIZDU12BsjVK+EkAB9nN1gA=
X-Endpoint-Received: by B4 Relay for erenozen@protonmail.com/20261110 with auth_id=1479
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

If the scan setup fails while an AP is active, rtw_hw_scan_offload()
returns the result of the beacon download instead of the error. mac80211
then waits for a scan that never started. All TX queues stay stopped, so
the AP can't send to its clients, and new scans get -EBUSY until the scan
is aborted.

Return the error right away, so that rtw_ops_hw_scan() aborts the scan
and wakes the queues.

Found with the help of an AI assistant. Tested on RTL8822CE by making the
scan setup fail in a modified driver: the scan never finished and the next
one got -EBUSY. With this patch the error is returned and the next scan
works.

Fixes: 96fbb84de4ff ("wifi: rtw88: handle station mode concurrent scan with AP mode")
Cc: stable@vger.kernel.org
Signed-off-by: Eren Özen <erenozen@protonmail.com>
---
 drivers/net/wireless/realtek/rtw88/fw.c | 3 +--
 1 file changed, 1 insertion(+), 2 deletions(-)

diff --git a/drivers/net/wireless/realtek/rtw88/fw.c b/drivers/net/wireless/realtek/rtw88/fw.c
index f13c68e62..3e7d3faee 100644
--- a/drivers/net/wireless/realtek/rtw88/fw.c
+++ b/drivers/net/wireless/realtek/rtw88/fw.c
@@ -2493,10 +2493,9 @@ int rtw_hw_scan_offload(struct rtw_dev *rtwdev, struct ieee80211_vif *vif,
 	if (enable) {
 		ret = rtw_hw_scan_prehandle(rtwdev, rtwvif, &chan_list);
 		if (ret)
-			goto out;
+			return ret;
 	}
 	rtw_fw_set_scan_offload(rtwdev, &cs_option, rtwvif, &chan_list);
-out:
 	if (rtwdev->ap_active) {
 		ret = rtw_download_beacon(rtwdev, NULL);
 		if (ret)

-- 
2.56.1

