From: Maoyi Xie <maoyixie.tju@gmail.com>
Date: Sun, 13 Dec 2026 14:45:58 +0800
Subject: [PATCH rtw-next] wifi: rtlwifi: rtl8821ae: fix the thermal delta
 clamp
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-rtl8821ae-thermal-delta-v1-1-e5c11bce8f87@gmail.com>
X-B4-Tracking: v=1; b=H4sIACU/HmsC/3WNzQ7CIBCEX6XZs5sINoq+iumBn0UwiGZBbdL03
 QU9e5yZb2YWKMSRCpyGBZhescR7bkJsBrBB5wthdE2D3Mq9kGKHXJNSUmjCGohvOqGjVDU6ab3
 xo1OH4wit/WDycf4un4HrGzPNFaZfUp7mSrb24c4aXQgN62xDt/5ddAzW9QNQ0zCQtAAAAA==
X-Change-ID: 20261213-rtl8821ae-thermal-delta-d2cfbf4d8794
To: Ping-Ke Shih <pkshih@realtek.com>
Cc: Maoyi Xie <maoyixie.tju@gmail.com>, linux-wireless@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797144357; l=1654;
 i=maoyixie.tju@gmail.com; s=20261205; h=from:subject:message-id;
 bh=RLkL9Jz3E0vgSn5TxKAeFO75bQsoAG5aAxh2B1HLZAw=;
 b=g1ZmvAzdC81neodHbkaqqyAqt8Mq3nZklktvgCuP+UjKSiQ84Mt1uYUG75DXX0+E4F0drnkNy
 cmaqfaZTE5wADYJirs+WiyGLygvA1ZTXlhKy0Qyl9WWcHp27160/4hW
X-Developer-Key: i=maoyixie.tju@gmail.com; a=ed25519;
 pk=ydzJ0f1uQvj5L6EhJ06HNQgqdJc9AbK3VpVFt+TW8R8=
X-Endpoint-Received: by B4 Relay for maoyixie.tju@gmail.com/20261205 with auth_id=1755
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

rtl8821ae_dm_txpower_tracking_callback_thermalmeter() limits the
thermal delta to TXSCALE_TABLE_SIZE - 1 (36). The delta swing tables
it indexes have only TXPWR_TRACK_TABLE_SIZE (30) entries. A delta of
30 to 36 reads past the tables.

Use TXPWR_TRACK_TABLE_SIZE, as the RTL8812AE path does.

Found with a CodeQL-based static analysis tool that we are developing.
Reproduced in a userspace harness under AddressSanitizer. Not tested on
hardware.

Fixes: 21e4b0726dc6 ("rtlwifi: rtl8821ae: Move driver from staging to regular tree")
Signed-off-by: Maoyi Xie <maoyixie.tju@gmail.com>
---
I used an LLM to help write the harness and this patch.
---
 drivers/net/wireless/realtek/rtlwifi/rtl8821ae/dm.c | 4 ++--
 1 file changed, 2 insertions(+), 2 deletions(-)

diff --git a/drivers/net/wireless/realtek/rtlwifi/rtl8821ae/dm.c b/drivers/net/wireless/realtek/rtlwifi/rtl8821ae/dm.c
index 0e8547a29f0a..a2471b7e7450 100644
--- a/drivers/net/wireless/realtek/rtlwifi/rtl8821ae/dm.c
+++ b/drivers/net/wireless/realtek/rtlwifi/rtl8821ae/dm.c
@@ -2117,8 +2117,8 @@ void rtl8821ae_dm_txpower_tracking_callback_thermalmeter(
 			(thermal_value - rtlefuse->eeprom_thermalmeter) :
 			(rtlefuse->eeprom_thermalmeter - thermal_value);
 
-		if (delta >= TXSCALE_TABLE_SIZE)
-			delta = TXSCALE_TABLE_SIZE - 1;
+		if (delta >= TXPWR_TRACK_TABLE_SIZE)
+			delta = TXPWR_TRACK_TABLE_SIZE - 1;
 
 		/*7.1 The Final Power Index = BaseIndex + PowerIndexOffset*/
 

---
base-commit: b866fd20c9077c979a6269594f9cf7f77df09119
change-id: 20261213-rtl8821ae-thermal-delta-d2cfbf4d8794

Best regards,
-- 
Maoyi Xie <maoyixie.tju@gmail.com>

