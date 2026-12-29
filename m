From: =?utf-8?q?Eren_=C3=96zen?= <erenozen@protonmail.com>
Date: Tue, 29 Dec 2026 16:09:07 +0300
Subject: [PATCH rtw-next 3/5] wifi: rtw88: limit hw_scan to two SSIDs with
 4-page probe requests
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
Message-Id: <20261229-rtw88-hw-scan-fixes-v1-3-d74a1b17213c@protonmail.com>
References: <20261229-rtw88-hw-scan-fixes-v1-0-d74a1b17213c@protonmail.com>
In-Reply-To: <20261229-rtw88-hw-scan-fixes-v1-0-d74a1b17213c@protonmail.com>
To: Ping-Ke Shih <pkshih@realtek.com>
Cc: linux-wireless@vger.kernel.org, stable@vger.kernel.org, 
 =?utf-8?q?Eren_=C3=96zen?= <erenozen@protonmail.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798549745; l=1963;
 i=erenozen@protonmail.com; s=20261110; h=from:subject:message-id;
 bh=x/5DpBY+SaazcrO5OxvXoX3iZ/pgKnxYqqjgdlW1ZLQ=;
 b=zUTFciV65CiUpUYm9NLxQiAPhhuzY/7K3LDBdXuidgXPoRyMWEyU+3EYQhGZRXBp/wOl/ELZP
 TDckNgmTf1ICcdPgosnMfumOM5BBh9I+YVtpR1hNyzd0/X93tO7FdfN
X-Developer-Key: i=erenozen@protonmail.com; a=ed25519;
 pk=tPAwfVmIbYF3QziJ3LcoTIZDU12BsjVK+EkAB9nN1gA=
X-Endpoint-Received: by B4 Relay for erenozen@protonmail.com/20261110 with auth_id=1479
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

RTL8822C firmware 9.9.13 and newer uses 4 pages per probe request, and
every SSID needs one probe request per band. Only 24 pages are reserved
for them and the channel list. With four SSIDs the channel list is written
into the H2C queue, where H2C commands can overwrite it.

On RTL8822CE with the Fedora 7.3.10 kernel, "iw scan ssid" with four SSIDs
found nothing in 3 of 3 tries while not connected. The firmware reported
channel 255 and the driver warned in rtw_get_channel_group(). While
connected, four SSIDs worked in 3 of 3 tries. wpa_supplicant sends such a
scan when three hidden networks are saved.

Three SSIDs worked in my tests, but they need more than 24 pages too, so
allow two. nl80211 now rejects requests with more. wpa_supplicant reads
the limit and used two scans instead of one, without warnings.

Found with the help of an AI assistant.

Fixes: d2eb7cb97c7d ("wifi: rtw88: 8822c: extend supported probe request size")
Cc: stable@vger.kernel.org
Signed-off-by: Eren Özen <erenozen@protonmail.com>
---
 drivers/net/wireless/realtek/rtw88/main.c | 4 ++++
 1 file changed, 4 insertions(+)

diff --git a/drivers/net/wireless/realtek/rtw88/main.c b/drivers/net/wireless/realtek/rtw88/main.c
index e0aee595e..0f2026091 100644
--- a/drivers/net/wireless/realtek/rtw88/main.c
+++ b/drivers/net/wireless/realtek/rtw88/main.c
@@ -2317,6 +2317,10 @@ int rtw_register_hw(struct rtw_dev *rtwdev, struct ieee80211_hw *hw)
 
 	hw->wiphy->features |= NL80211_FEATURE_SCAN_RANDOM_MAC_ADDR;
 	hw->wiphy->max_scan_ssids = RTW_SCAN_MAX_SSIDS;
+	/* the reserved pages only fit 4-page probe requests for two SSIDs */
+	if (rtw_fw_feature_check(&rtwdev->fw, FW_FEATURE_SCAN_OFFLOAD) &&
+	    !rtw_fw_feature_ext_check(&rtwdev->fw, FW_FEATURE_EXT_OLD_PAGE_NUM))
+		hw->wiphy->max_scan_ssids = 2;
 	hw->wiphy->max_scan_ie_len = rtw_get_max_scan_ie_len(rtwdev);
 
 	if (rtwdev->chip->id == RTW_CHIP_TYPE_8822C) {

-- 
2.56.1

