From: =?utf-8?q?Eren_=C3=96zen?= <erenozen@protonmail.com>
Date: Tue, 29 Dec 2026 16:09:06 +0300
Subject: [PATCH rtw-next 2/5] wifi: rtw88: turn the AP beacon back on after
 an aborted scan
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
Message-Id: <20261229-rtw88-hw-scan-fixes-v1-2-d74a1b17213c@protonmail.com>
References: <20261229-rtw88-hw-scan-fixes-v1-0-d74a1b17213c@protonmail.com>
In-Reply-To: <20261229-rtw88-hw-scan-fixes-v1-0-d74a1b17213c@protonmail.com>
To: Ping-Ke Shih <pkshih@realtek.com>
Cc: linux-wireless@vger.kernel.org, stable@vger.kernel.org, 
 =?utf-8?q?Eren_=C3=96zen?= <erenozen@protonmail.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798549745; l=1412;
 i=erenozen@protonmail.com; s=20261110; h=from:subject:message-id;
 bh=WCjAaiCPapt3xRvY0/SlvXO29FTIhxSlwwfD13Q7Um0=;
 b=SLNwSSSZXGzVlhFf3Nak94EWPcXQK094Ts3WBaGGEED2tCjKahfMaX5tcnnVlh95PfTLDcpsq
 99j+UmfXuUkDXUcipGPobTMbhmeXspuutDoyL9rcyEPpZfk2ChH0sTQ
X-Developer-Key: i=erenozen@protonmail.com; a=ed25519;
 pk=tPAwfVmIbYF3QziJ3LcoTIZDU12BsjVK+EkAB9nN1gA=
X-Endpoint-Received: by B4 Relay for erenozen@protonmail.com/20261110 with auth_id=1479
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The AP beacon is turned off and the high queue paused when a scan leaves
the operating channel. Both are undone when the firmware reports the
switch back. If the scan is aborted in between, that report is ignored and
the beacon stays off until a later scan.

Turn the beacon on when the scan completes.

Found with the help of an AI assistant. Tested on RTL8822CE with "iw scan
abort" at different times, reading the register through a debug parameter:
BIT_EN_BCN_FUNCTION was cleared after 3 of 5 aborts. With this patch it
was set after all 5.

Fixes: 96fbb84de4ff ("wifi: rtw88: handle station mode concurrent scan with AP mode")
Cc: stable@vger.kernel.org
Signed-off-by: Eren Özen <erenozen@protonmail.com>
---
 drivers/net/wireless/realtek/rtw88/fw.c | 1 +
 1 file changed, 1 insertion(+)

diff --git a/drivers/net/wireless/realtek/rtw88/fw.c b/drivers/net/wireless/realtek/rtw88/fw.c
index 3e7d3faee..d715b1ca2 100644
--- a/drivers/net/wireless/realtek/rtw88/fw.c
+++ b/drivers/net/wireless/realtek/rtw88/fw.c
@@ -2441,6 +2441,7 @@ void rtw_hw_scan_complete(struct rtw_dev *rtwdev, struct ieee80211_vif *vif,
 		rtw_store_op_chan(rtwdev, false);
 	rtw_phy_set_tx_power_level(rtwdev, hal->current_channel);
 	ieee80211_wake_queues(rtwdev->hw);
+	rtw_core_enable_beacon(rtwdev, true);
 	ieee80211_scan_completed(rtwdev->hw, &info);
 
 	rtwvif->scan_req = NULL;

-- 
2.56.1

