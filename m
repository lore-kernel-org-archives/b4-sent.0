From: Ahmet Zeren <niko3x@proton.me>
Date: Thu, 03 Dec 2026 01:23:53 +0300
Subject: [PATCH wireless-next] wifi: mac80211: reject invalid VHT rate
 combinations in radiotap
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261203-mac80211-vht-valid-v1-1-2309496c48a2@proton.me>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yWMQQ6CMBAAv0L27CZtRUS/YjyUspU1WEm3FhLC3
 6l6nExmVhCKTALXaoVImYXfoYA+VOAGGx6E3BcGo0yjjTriy7pWGa0xDwmzHbnHc03q1NSdby8
 eSjhF8rz8pjeYOdJIIhhoSXD/a/l0T3LpO4Zt2wFVVDBfhQAAAA==
X-Change-ID: 20261203-mac80211-vht-valid-74e0564bf89f
To: Johannes Berg <johannes@sipsolutions.net>
Cc: linux-wireless@vger.kernel.org, Luka Gejak <luka.gejak@linux.dev>, 
 Ahmet Zeren <niko3x@proton.me>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796250235; l=3612;
 i=niko3x@proton.me; s=20261119; h=from:subject:message-id;
 bh=IR1f45Nz2PGA1HJHq7aSvW9LwPZRyD2ecvo8o6U0Sc8=;
 b=Nf3h/3yu0bne6U5yXwyFp4If+SUiiza+oV6i3WwU0x9U+Fz4YqOMLDrvgL4hqr0JxxMS0jrEe
 Th/chXvlODUBK9lLiri+1smPazP4q1etCUrRnQ+2jRETIgYhDNoWeNB
X-Developer-Key: i=niko3x@proton.me; a=ed25519;
 pk=J4zNm2pudzQ/wF+pQ8xO+wW6jpcNa9EJ2C1g4DUAjhM=
X-Endpoint-Received: by B4 Relay for niko3x@proton.me/20261119 with auth_id=1575
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

ieee80211_parse_tx_radiotap() checks a radiotap VHT rate only against
the TX MCS map, which doesn't depend on the bandwidth. Some MCS, NSS and
bandwidth combinations are not valid in 802.11ac, e.g. MCS 9 with one
stream at 20 MHz, but they are still passed to the driver as the rate
of the injected frame.

Check the combination as well, so that such frames are handled like
other frames with an unsupported radiotap rate. The invalid combinations
are the ones minstrel_get_valid_vht_rates() excludes, plus MCS 9 with
three streams at 160 MHz.

Tested with mac80211_hwsim at 20, 40 and 80 MHz: frames with an invalid
combination are no longer sent at the requested rate (hwsim sent them at
6 Mbit/s), the others still are.

Reported-by: Luka Gejak <luka.gejak@linux.dev>
Closes: https://lore.kernel.org/linux-wireless/179610495595.388673.1196096326230618192.rtw88-v3-reply-1@linux.dev/
Signed-off-by: Ahmet Zeren <niko3x@proton.me>
---
Luka noticed this while reviewing rtw88 injection patches, which now
program the radiotap rate of injected frames as a fixed rate, and asked
for 160 MHz to be covered too:
https://lore.kernel.org/linux-wireless/179614018753.510251.8580890911440773532.rtw88-v3-patch-1-followup@linux.dev/

The list of invalid combinations also matches the VHT validity table in
Wireshark's radiotap dissector. A VHT field without a known bandwidth is
checked as 20 MHz, the width the parser already gives it. The hwsim test used a 7.3.4 mac80211
with this check added; 160 MHz could not be tested there, as hwsim's
only 160 MHz range needs DFS, which blocks injection.

AI tool use (Documentation/process/generated-content.rst): the patch was
written with help from Claude Code (Claude Opus 5.5). It was asked to
fix the issue Luka reported, check the invalid combinations against
minstrel and the 802.11ac tables, and test it with mac80211_hwsim. I
have reviewed and tested the change and take responsibility for it.
---
 net/mac80211/tx.c | 20 +++++++++++++++++++-
 1 file changed, 19 insertions(+), 1 deletion(-)

diff --git a/net/mac80211/tx.c b/net/mac80211/tx.c
index cb9ecac25a9..a4eb43d430a 100644
--- a/net/mac80211/tx.c
+++ b/net/mac80211/tx.c
@@ -2196,6 +2196,23 @@ ieee80211_vht_tx_rate_supported(const struct ieee80211_sta_vht_cap *vht_cap,
 	}
 }
 
+/*
+ * Some VHT MCS, NSS and bandwidth combinations are not valid, as Ndbps / Nes
+ * is not an integer for them, see also minstrel_get_valid_vht_rates()
+ */
+static bool ieee80211_vht_mcs_valid(u16 rate_flags, u8 mcs, u8 nss)
+{
+	if (rate_flags & IEEE80211_TX_RC_160_MHZ_WIDTH)
+		return !(mcs == 9 && nss == 3);
+	if (rate_flags & IEEE80211_TX_RC_80_MHZ_WIDTH)
+		return !(mcs == 6 && (nss == 3 || nss == 7)) &&
+		       !(mcs == 9 && nss == 6);
+	if (rate_flags & IEEE80211_TX_RC_40_MHZ_WIDTH)
+		return true;
+
+	return mcs != 9 || nss == 3 || nss == 6;
+}
+
 bool ieee80211_parse_tx_radiotap(struct sk_buff *skb,
 				 struct net_device *dev,
 				 const struct cfg80211_chan_def *chandef,
@@ -2403,7 +2420,8 @@ bool ieee80211_parse_tx_radiotap(struct sk_buff *skb,
 
 			if (sband &&
 			    ieee80211_vht_tx_rate_supported(&sband->vht_cap,
-							    vht_mcs, vht_nss))
+							    vht_mcs, vht_nss) &&
+			    ieee80211_vht_mcs_valid(rate_flags, vht_mcs, vht_nss))
 				ieee80211_rate_set_vht(info->control.rates,
 						       vht_mcs, vht_nss);
 		} else if (sband) {

---
base-commit: 59b2054f5e1d7f845a07df1504977a05a0c34e8a
change-id: 20261203-mac80211-vht-valid-74e0564bf89f

Best regards,
--  
Ahmet Zeren <niko3x@proton.me>

