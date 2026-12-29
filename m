From: =?utf-8?q?Eren_=C3=96zen?= <erenozen@protonmail.com>
Date: Tue, 29 Dec 2026 16:09:08 +0300
Subject: [PATCH rtw-next 4/5] wifi: rtw88: stop a running scan before
 starting an AP
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
Message-Id: <20261229-rtw88-hw-scan-fixes-v1-4-d74a1b17213c@protonmail.com>
References: <20261229-rtw88-hw-scan-fixes-v1-0-d74a1b17213c@protonmail.com>
In-Reply-To: <20261229-rtw88-hw-scan-fixes-v1-0-d74a1b17213c@protonmail.com>
To: Ping-Ke Shih <pkshih@realtek.com>
Cc: linux-wireless@vger.kernel.org, stable@vger.kernel.org, 
 =?utf-8?q?Eren_=C3=96zen?= <erenozen@protonmail.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798549745; l=1745;
 i=erenozen@protonmail.com; s=20261110; h=from:subject:message-id;
 bh=7TmIiGOIsIHV/VN5o54iu9n3mCIchadge6kidZsPcA8=;
 b=etmuy668XAntEMoWNmkqVgpQpd4cBjGTRiHhDtVjGJftXB7WIsOrKEp4SgZ+MM8ue14CZtQXR
 zn1ksVjRcs9CTvuo80cjp43wKVgAT2fteRmrTbg60uAnK40Sh/jvTAa
X-Developer-Key: i=erenozen@protonmail.com; a=ed25519;
 pk=tPAwfVmIbYF3QziJ3LcoTIZDU12BsjVK+EkAB9nN1gA=
X-Endpoint-Received: by B4 Relay for erenozen@protonmail.com/20261110 with auth_id=1479
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

If an AP is started during a firmware scan and the station isn't
connected, the scan goes on and leaves the radio on the last scanned
channel. The driver and mac80211 think that the AP is on its own channel,
but its beacons go out on the wrong one.

If the station is connected, the firmware goes back by itself, but
rtw_ops_start_ap() can save the channel being scanned as the operating
channel. This is only from reading the code, not tested.

Abort the scan and set the channel again before starting the AP.

Found with the help of an AI assistant. Tested on RTL8822CE by starting an
AP on channel 1 after "iw scan trigger", while not connected. Read
through a debug parameter, the RF chip was still on channel 140 in 4 of 4
tries. With this patch it was on channel 1 in 4 of 4.

Fixes: 96fbb84de4ff ("wifi: rtw88: handle station mode concurrent scan with AP mode")
Cc: stable@vger.kernel.org
Signed-off-by: Eren Özen <erenozen@protonmail.com>
---
 drivers/net/wireless/realtek/rtw88/mac80211.c | 4 ++++
 1 file changed, 4 insertions(+)

diff --git a/drivers/net/wireless/realtek/rtw88/mac80211.c b/drivers/net/wireless/realtek/rtw88/mac80211.c
index 0349fc5bc..9fb37525f 100644
--- a/drivers/net/wireless/realtek/rtw88/mac80211.c
+++ b/drivers/net/wireless/realtek/rtw88/mac80211.c
@@ -514,6 +514,10 @@ static int rtw_ops_start_ap(struct ieee80211_hw *hw,
 	const struct rtw_chip_info *chip = rtwdev->chip;
 
 	mutex_lock(&rtwdev->mutex);
+	if (test_bit(RTW_FLAG_SCANNING, rtwdev->flags)) {
+		rtw_hw_scan_abort(rtwdev);
+		rtw_set_channel(rtwdev);
+	}
 	rtw_write32_set(rtwdev, REG_TCR, BIT_TCR_UPDATE_HGQMD);
 	rtw_write16(rtwdev, REG_ATIMWND, ATIMWND_AP);
 	rtwdev->ap_active = true;

-- 
2.56.1

