From: Dickson Wu <dickson.wu@certik.com>
Date: Sun, 29 Nov 2026 05:22:46 +0000
Subject: [PATCH 6.6.y] wifi: mac80211: validate extension-frame layout
 before RX
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261129-mac80211-s1g-66-v1-1-f197441f251b@certik.com>
X-B4-Tracking: v=1; b=H4sIAKW2C2sC/12NwQ6CMBBEf4Xs2cVuE1fxV4yH0q5Qo4V00WgI/
 y7Vm8d5mXkzg0qOonCsZsjyjBqHtAbaVOB7lzrBGNYM1lgmsg3enT8YS4RKHTIj73fGNsFwwwT
 rasxyia+v8QRcc/2G8w/ro72Kn4qtFFungm12yfcFqaQwDcMNC9/+vcCyfAD3jwmAqgAAAA==
X-Change-ID: 20261129-mac80211-s1g-66-675029d06961
In-Reply-To: <2026072109-language-whoops-8789@gregkh>
References: <2026072109-language-whoops-8789@gregkh>
To: stable@vger.kernel.org
Cc: Zhao Li <enderaoelyther@gmail.com>, 
 Johannes Berg <johannes.berg@intel.com>, linux-wireless@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1795929765; l=5534;
 i=dickson.wu@certik.com; s=dickson-b4; h=from:subject:message-id;
 bh=QFa8iIFrMkuHXpbr0aPVFLvK4T4r0wu1FgaI3LomrQ0=;
 b=w9rw7ilte5BVY0eiBzxLc24uueVrJXtfR0cR2tajGQsgX83XDv3l3EtQNaLivO4/0gkxNXwft
 YYpg0c8qNkJDtScZIH74ZL178ArcgjeSyR4tEvwl/k5dAs0NFiBmfXS
X-Developer-Key: i=dickson.wu@certik.com; a=ed25519;
 pk=fxH7FS4FdojeJSGLJzgKdfO51Rvr4EW30yinj2mc1vg=
X-Endpoint-Received: by B4 Relay for dickson.wu@certik.com/dickson-b4 with auth_id=1647
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Zhao Li <enderaoelyther@gmail.com>

commit 57d503ce32eccfa7650065ca4c560f7e29a2e676 upstream.

Extension frames only have the extension header at the regular 802.11
header offset. The generic RX path can still reach helpers and interface
dispatch code that read regular header address fields before unsupported
extension subtypes are dropped.

mac80211 currently only handles S1G beacon extension frames. Drop other
extension subtypes before they can reach regular-header RX processing.
For S1G beacons, linearize the SKB with the management-frame path and
require the fixed S1G beacon header, including optional fixed fields
indicated by frame control, before generic RX dispatch.

Route S1G beacons through the station/default-link RX path without
regular-header station lookup. Avoid regular-header address reads in the
mac80211 RX paths that process S1G extension beacons, including
accept-frame, duplicate-detection, address-copy, and MLO
address-translation paths.

Also make ieee80211_get_bssid() length-safe before returning the S1G
source-address pointer.

Fixes: 09a740ce352e ("mac80211: receive and process S1G beacons")
Cc: stable@vger.kernel.org
Signed-off-by: Zhao Li <enderaoelyther@gmail.com>
Link: https://patch.msgid.link/20260611161943.91069-5-enderaoelyther@gmail.com
Signed-off-by: Johannes Berg <johannes.berg@intel.com>
[ adapted to 6.6.y: use the branch S1G beacon layouts for lengths ]
Signed-off-by: Dickson Wu <dickson.wu@certik.com>
---
6.6 has no ieee80211_s1g_optional_len(), so the S1G header length
check uses the s1g_beacon / s1g_short_beacon variable offsets, which
is how 6.6 already finds the IEs in mlme.c and wireless/scan.c. The
rest matches upstream and the 6.12.y backport 7aba69b61100.

Tested on v6.6.163: W=1 build of net/mac80211/rx.o and util.o, base vs
patched, no new warnings. In a KVM guest, mac80211_hwsim registered a
radio and wlan0 came up and down on both kernels. I didn't send S1G or
malformed extension frames, so the new checks weren't hit.

The backport and the test runs were prepared with AI coding tools
(OpenAI Codex agents, with review by Claude). I went over the result
before signing off.
---
 net/mac80211/rx.c   | 34 ++++++++++++++++++++++++++++++++--
 net/mac80211/util.c |  3 +++
 2 files changed, 35 insertions(+), 2 deletions(-)

diff --git a/net/mac80211/rx.c b/net/mac80211/rx.c
index a58870b45272..8ebc58c81fe2 100644
--- a/net/mac80211/rx.c
+++ b/net/mac80211/rx.c
@@ -1416,6 +1416,9 @@ ieee80211_rx_h_check_dup(struct ieee80211_rx_data *rx)
 	if (status->flag & RX_FLAG_DUP_VALIDATED)
 		return RX_CONTINUE;
 
+	if (ieee80211_is_ext(hdr->frame_control))
+		return RX_CONTINUE;
+
 	/*
 	 * Drop duplicate 802.11 retransmissions
 	 * (IEEE 802.11-2012: 9.3.2.10 "Duplicate detection and recovery")
@@ -4386,8 +4389,12 @@ static bool ieee80211_accept_frame(struct ieee80211_rx_data *rx)
 	struct ieee80211_hdr *hdr = (void *)skb->data;
 	struct ieee80211_rx_status *status = IEEE80211_SKB_RXCB(skb);
 	u8 *bssid = ieee80211_get_bssid(hdr, skb->len, sdata->vif.type);
-	bool multicast = is_multicast_ether_addr(hdr->addr1) ||
-			 ieee80211_is_s1g_beacon(hdr->frame_control);
+	bool multicast;
+
+	if (ieee80211_is_s1g_beacon(hdr->frame_control))
+		return sdata->vif.type == NL80211_IFTYPE_STATION && bssid;
+
+	multicast = is_multicast_ether_addr(hdr->addr1);
 
 	switch (sdata->vif.type) {
 	case NL80211_IFTYPE_STATION:
@@ -5026,6 +5033,11 @@ static bool ieee80211_prepare_and_rx_handle(struct ieee80211_rx_data *rx,
 		hdr = (struct ieee80211_hdr *)rx->skb->data;
 	}
 
+	if (ieee80211_is_s1g_beacon(hdr->frame_control)) {
+		ieee80211_invoke_rx_handlers(rx);
+		return true;
+	}
+
 	if (unlikely(rx->sta && rx->sta->sta.mlo) &&
 	    is_unicast_ether_addr(hdr->addr1) &&
 	    !ieee80211_is_probe_resp(hdr->frame_control) &&
@@ -5110,6 +5122,13 @@ static bool ieee80211_rx_for_interface(struct ieee80211_rx_data *rx,
 	struct sta_info *sta;
 	int link_id = -1;
 
+	if (ieee80211_is_s1g_beacon(hdr->frame_control)) {
+		if (!ieee80211_rx_data_set_sta(rx, NULL, -1))
+			return false;
+
+		return ieee80211_prepare_and_rx_handle(rx, skb, consume);
+	}
+
 	/*
 	 * Look up link station first, in case there's a
 	 * chance that they might have a link address that
@@ -5169,6 +5188,17 @@ static void __ieee80211_rx_handle_packet(struct ieee80211_hw *hw,
 			err = -ENOBUFS;
 		else
 			err = skb_linearize(skb);
+	} else if (ieee80211_is_s1g_beacon(fc)) {
+		size_t s1g_hdr_len = ieee80211_is_s1g_short_beacon(fc) ?
+			offsetof(struct ieee80211_ext, u.s1g_short_beacon.variable) :
+			offsetof(struct ieee80211_ext, u.s1g_beacon.variable);
+
+		if (skb->len < s1g_hdr_len)
+			err = -ENOBUFS;
+		else
+			err = skb_linearize(skb);
+	} else if (ieee80211_is_ext(fc)) {
+		err = -EINVAL;
 	} else {
 		err = !pskb_may_pull(skb, ieee80211_hdrlen(fc));
 	}
diff --git a/net/mac80211/util.c b/net/mac80211/util.c
index 28d2a7fafc31..246fdc1508ca 100644
--- a/net/mac80211/util.c
+++ b/net/mac80211/util.c
@@ -67,6 +67,9 @@ u8 *ieee80211_get_bssid(struct ieee80211_hdr *hdr, size_t len,
 	if (ieee80211_is_s1g_beacon(fc)) {
 		struct ieee80211_ext *ext = (void *) hdr;
 
+		if (len < offsetofend(struct ieee80211_ext, u.s1g_beacon.sa))
+			return NULL;
+
 		return ext->u.s1g_beacon.sa;
 	}
 

---
base-commit: e2bb30811e063ce0db964484357973b855b06572
change-id: 20261129-mac80211-s1g-66-675029d06961

Best regards,
--  
Dickson Wu <dickson.wu@certik.com>

