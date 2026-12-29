From: Christoph Krapp <achterin@gmail.com>
Date: Tue, 29 Dec 2026 23:51:46 +0100
Subject: [PATCH mt76] wifi: mt76: mt7996: keep the bitrate mask over a full
 chip reset
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261229-mt7996-bitrate-v1-1-2337ddb13625@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yWMQQrCMBBFr1Jm7WAaYTReRVwk6cSOYJRMFKH07
 iZ1+R7v/wWUi7DCeVig8EdUnrnBuBsgzj7fGGVqDNZYGq11+KhH5wiD1OIrIxlDB2J7SslDG70
 KJ/luhxdoLcH1b/Ud7hxr/+pd8MoYis9x7iqHab/V6/oDBRoRE5MAAAA=
X-Change-ID: 20261229-mt7996-bitrate-600636e28ffa
To: Felix Fietkau <nbd@nbd.name>, Lorenzo Bianconi <lorenzo@kernel.org>, 
 Ryder Lee <ryder.lee@mediatek.com>
Cc: Shayne Chen <shayne.chen@mediatek.com>, 
 Sean Wang <sean.wang@mediatek.com>, linux-wireless@vger.kernel.org, 
 linux-mediatek@lists.infradead.org, Christoph Krapp <achterin@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798584707; l=3488;
 i=achterin@gmail.com; s=20261228; h=from:subject:message-id;
 bh=L3MYFoGo5jsYxp6vfgo4j5ra0dQKf0hgYHxrS9FBoR0=;
 b=5y8kkxu6X2kZR5xZX9FCj83I86XTNqbnFsPXKOJEPmFIBEOUPiWDCwOXA0dXwH2YAjrbMqo/1
 XpruyeaXFLuAp+3UNTuJwH2H3+06v4cj8HtVgZ9AjIcD4+35D9Qk6J0
X-Developer-Key: i=achterin@gmail.com; a=ed25519;
 pk=9L4CrZCPWHcNu/C6ylT1u733Wn02NIbhnh/RsIJjeW4=
X-Endpoint-Received: by B4 Relay for achterin@gmail.com/20261228 with auth_id=2023
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

After a full chip reset, mac80211 adds the interfaces again, but does not
call set_bitrate_mask() again. The driver still has the mask, but
mt7996_vif_link_add() overwrites it with the default. Rates set with
"iw dev <interface> set bitrates" are lost, and nothing reports it.

Set the default mask of the default link only when a new interface is
added. mac80211 clears the driver data when it removes an interface, but
not when it restarts the hardware, so the mvif pointer of the default link
is only unset for a new interface.

Fixes: 27015b6fbcca ("wifi: mt76: mt7996: enable full system reset support")
Signed-off-by: Christoph Krapp <achterin@gmail.com>
---
I used an LLM (Claude) to find the bug, write the fix and run the test
below on my router. I reviewed the patch and the results.

Tested on an ASUS RT-BE59 (MT7991AV, PCI ID 14c3:7992), using the mt76
driver from this tree (238127baf887) on OpenWrt's 6.18 kernel and mac80211,
with small changes to make it build and load there, and changes to the
thermal code from an earlier test.

TX rate to an HE client on 5 GHz (20 MHz), limited with
"iw dev <interface> set bitrates he-mcs-5 1:3":

                                 without the fix    with the fix
  limit set                      86 Mbit/s, NSS 1   86 Mbit/s, NSS 1
  client reconnected             86 Mbit/s, NSS 1   86 Mbit/s, NSS 1
  full chip reset                287 Mbit/s, NSS 2  86 Mbit/s, NSS 1
  limit removed                  287 Mbit/s, NSS 2  287 Mbit/s, NSS 2

With the fix, a new interface still starts without a limit after 5 GHz was
stopped and started. In 10 more resets with each driver, the limit was
always lost without the fix and always kept with it.

The driver sends at MCS 7 instead of the requested MCS 3, with and without
this patch. openwrt/mt76 commit daf5542176ae changes how a single fixed
rate is sent, and with that driver the client gets MCS 3.

I did not test MLO. mt7915_add_interface() sets the default mask in the
same way, so mt7915 looks affected as well. I left it unchanged because I
have not tested it.
---
 drivers/net/wireless/mediatek/mt76/mt7996/main.c | 9 ++++++++-
 1 file changed, 8 insertions(+), 1 deletion(-)

diff --git a/drivers/net/wireless/mediatek/mt76/mt7996/main.c b/drivers/net/wireless/mediatek/mt76/mt7996/main.c
index 27d9c3cea..4b53d34fd 100644
--- a/drivers/net/wireless/mediatek/mt76/mt7996/main.c
+++ b/drivers/net/wireless/mediatek/mt76/mt7996/main.c
@@ -496,7 +496,8 @@ int mt7996_vif_link_add(struct mt76_phy *mphy, struct ieee80211_vif *vif,
 	else
 		mlink->basic_rates_idx = MT7996_BASIC_RATES_TBL;
 
-	mt7996_init_bitrate_mask(vif, link);
+	if (link != &mvif->deflink)
+		mt7996_init_bitrate_mask(vif, link);
 
 	mt7996_mcu_add_bss_info(phy, vif, link_conf, mlink, msta_link, true);
 	/* defer the first STA_REC of BMC entry to BSS_CHANGED_BSSID for STA
@@ -715,6 +716,12 @@ static int mt7996_add_interface(struct ieee80211_hw *hw,
 		}
 	}
 
+	/* a hardware restart adds the interface again without a remove, and
+	 * mac80211 does not set the bitrate mask again
+	 */
+	if (!mvif->deflink.mt76.mvif)
+		mt7996_init_bitrate_mask(vif, &mvif->deflink);
+
 	mt76_vif_init(vif, &mvif->mt76);
 
 	vif->offload_flags |= IEEE80211_OFFLOAD_ENCAP_4ADDR;

---
base-commit: 238127baf88779c7d6c4656baca0882affd8276d
change-id: 20261229-mt7996-bitrate-600636e28ffa

Best regards,
--  
Christoph Krapp <achterin@gmail.com>

