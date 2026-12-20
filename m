From: =?utf-8?q?Krzysztof_Soko=C5=82owski?= <krzysiek.sokolowski@gmail.com>
Date: Sun, 20 Dec 2026 15:19:15 +0100
Subject: [PATCH v2] wifi: rtl8xxxu: keep group keys in the default key
 slots
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
Message-Id: <20261220-rtw-next-v2-1-cd1e04506a1b@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/22NQQ6CMBBFr0JmbQ1TVMSV9zAs2mGAMVJMWxFDu
 LuAW5cvef/9CQJ74QCXZALPgwTp3QJ6lwC1xjWspFoYdKpPqLFQPr6V4zEqi4YyPKTWFBks+tN
 zLeOWupU/Di97Z4rrfjVaCbH3n+1rwNX7kx1QoaL8WBFZa/JzfW06I4899R2U8zx/AfGhKiiyA
 AAA
X-Change-ID: 20261219-rtw-next-b1ac3140ba93
To: Ping-Ke Shih <pkshih@realtek.com>, 
 Jes Sorensen <Jes.Sorensen@gmail.com>
Cc: linux-wireless@vger.kernel.org, 
 =?utf-8?q?Krzysztof_Soko=C5=82owski?= <krzysiek.sokolowski@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797776363; l=3646;
 i=krzysiek.sokolowski@gmail.com; s=20261028; h=from:subject:message-id;
 bh=cuHxJN1pZfdYiGrCeOu6cMseOGW5Nakrx5xyNDxfirE=;
 b=dt5YxXnBoclXdGX6R6tRaH8w23Ol1XEieJVssJZOw0AfXHxY4NSXbi7kY6osu5XhxivDv39N3
 LlJnnWkStquAgXtJmxl58Zy+qOfmYByfpVbpHS9GnIZUXVwDqCMGNZ0
X-Developer-Key: i=krzysiek.sokolowski@gmail.com; a=ed25519;
 pk=qeeCHf+lXP5Q+6LakjbiVVxxcDVYb7Op1WMfhoaK2T0=
X-Endpoint-Received: by B4 Relay for krzysiek.sokolowski@gmail.com/20261028 with auth_id=1343
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

rtl8xxxu_set_key() puts every key into the first free security CAM
entry. REG_SECURITY_CFG still sets SEC_CFG_RXBC_USE_DEFKEY,
so the chip decrypts broadcast and multicast frames with the default
key in the entry that matches the key index.

In station mode the group key (index 1) usually arrives first and lands
in entry 0, and the pairwise key then takes entry 1. Group-addressed
frames are decrypted with the pairwise key and dropped. Unicast still
works, but the station never sees broadcast ARP requests, so other
hosts can reach it only through a static ARP entry.

In station mode, store group keys in the entry of their key index, as
the driver did before commit b837f78fbffa, and allocate the other keys
from entry 4 upwards so they cannot take a default key entry. If the
entry is already in use, return -EOPNOTSUPP so mac80211 handles that key
in software.

Tested with an RTL8192EU (0bda:818b) in station mode on WPA2-PSK/CCMP:
the key debug output showed the group key in entry 0 and the pairwise
key in entry 1, and the station answered no broadcast ARP request.
With this change it answers them; reloading the unpatched module brings
the failure back.

Fixes: b837f78fbffa ("wifi: rtl8xxxu: add hw crypto support for AP mode")
Signed-off-by: Krzysztof Sokołowski <krzysiek.sokolowski@gmail.com>
---
Changes in v2:
- Check invalid cases separately in the group and pairwise key branches (Ping-Ke)
- Link to v1: https://patch.msgid.link/20261219-rtw-next-v1-1-c75dccbba78f@gmail.com
---
 drivers/net/wireless/realtek/rtl8xxxu/core.c     | 16 ++++++++++++----
 drivers/net/wireless/realtek/rtl8xxxu/rtl8xxxu.h |  1 +
 2 files changed, 13 insertions(+), 4 deletions(-)

diff --git a/drivers/net/wireless/realtek/rtl8xxxu/core.c b/drivers/net/wireless/realtek/rtl8xxxu/core.c
index b332d281..7ad96ee5 100644
--- a/drivers/net/wireless/realtek/rtl8xxxu/core.c
+++ b/drivers/net/wireless/realtek/rtl8xxxu/core.c
@@ -7181,7 +7181,8 @@ static int rtl8xxxu_get_free_sec_cam(struct ieee80211_hw *hw)
 {
 	struct rtl8xxxu_priv *priv = hw->priv;
 
-	return find_first_zero_bit(priv->cam_map, priv->fops->max_sec_cam_num);
+	return find_next_zero_bit(priv->cam_map, priv->fops->max_sec_cam_num,
+				  RTL8XXXU_NUM_DEFAULT_KEYS);
 }
 
 static int rtl8xxxu_set_key(struct ieee80211_hw *hw, enum set_key_cmd cmd,
@@ -7239,9 +7240,16 @@ static int rtl8xxxu_set_key(struct ieee80211_hw *hw, enum set_key_cmd cmd,
 	switch (cmd) {
 	case SET_KEY:
 
-		retval = rtl8xxxu_get_free_sec_cam(hw);
-		if (retval < 0)
-			return -EOPNOTSUPP;
+		if (vif->type == NL80211_IFTYPE_STATION &&
+		    !(key->flags & IEEE80211_KEY_FLAG_PAIRWISE)) {
+			retval = key->keyidx;
+			if (test_bit(retval, priv->cam_map))
+				return -EOPNOTSUPP;
+		} else {
+			retval = rtl8xxxu_get_free_sec_cam(hw);
+			if (retval >= priv->fops->max_sec_cam_num)
+				return -EOPNOTSUPP;
+		}
 
 		key->hw_key_idx = retval;
 
diff --git a/drivers/net/wireless/realtek/rtl8xxxu/rtl8xxxu.h b/drivers/net/wireless/realtek/rtl8xxxu/rtl8xxxu.h
index 293cd5df..0ef3cfc5 100644
--- a/drivers/net/wireless/realtek/rtl8xxxu/rtl8xxxu.h
+++ b/drivers/net/wireless/realtek/rtl8xxxu/rtl8xxxu.h
@@ -1789,6 +1789,7 @@ struct rtl8xxxu_cfo_tracking {
 #define RTL8XXXU_BC_MC_MACID	0
 #define RTL8XXXU_BC_MC_MACID1	1
 #define RTL8XXXU_MAX_SEC_CAM_NUM	64
+#define RTL8XXXU_NUM_DEFAULT_KEYS	4
 
 struct rtl8xxxu_hw_feature {
 	u8 max_bw;

---
base-commit: efc24ec80017ce5a8566aedcf2bb67d2b5d8c4ea
change-id: 20261219-rtw-next-b1ac3140ba93

Best regards,
--  
Krzysztof Sokołowski <krzysiek.sokolowski@gmail.com>

