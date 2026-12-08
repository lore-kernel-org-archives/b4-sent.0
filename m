From: =?utf-8?q?Orkun_Emin_Sar=C4=B1?= <sariorkunemin@gmail.com>
Date: Tue, 08 Dec 2026 19:25:50 +0300
Subject: [PATCH wireless v2] wifi: mac80211: check for a NULL link in the
 MLD data RX station loop
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
Message-Id: <20261208-mac80211-mld-null-link-v2-1-8ccc2f1ab54c@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/4WOQQ6CMBREr0L+2m/ahhh05T0Mi7b8wte2mBZQQ
 7i7gAdwOZl5MzNDpsSU4VLMkGjizH1chToUYDsdW0JuVg1KqJOUosSgbSWUlBh8g3H0Hj3HB1b
 K2dJUxjVOwgo/Ezl+78U3eHEiTzlD/XPyaO5kh613y3achz599g+T3Il/c5NEiaW1Zy2EMUbra
 xs0+6PtA9TLsnwBdWm+btgAAAA=
X-Change-ID: 20261104-mac80211-mld-null-link-82fc4b8bfdf1
To: Johannes Berg <johannes@sipsolutions.net>, 
 Benjamin Berg <benjamin.berg@intel.com>
Cc: linux-wireless@vger.kernel.org, linux-kernel@vger.kernel.org, 
 =?utf-8?q?Orkun_Emin_Sar=C4=B1?= <sariorkunemin@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796747150; l=1802;
 i=sariorkunemin@gmail.com; s=20261103; h=from:subject:message-id;
 bh=ICQHEi3dEhNU01cnCB5Soeo2Ggp/JiLbYrcgiUawNh8=;
 b=FSnwHqeB8WvcEjO8E+vu5L5uC4kvyUsa+OrQe0SsHX01p/nV+Vs2eIdSiDKRiaXL5/mHB1a7G
 r0FBV3vk6EuDwLHP0xDfe/RpexnJ4QdTX0nRSEI4X01Bp254jTLZNUW
X-Developer-Key: i=sariorkunemin@gmail.com; a=ed25519;
 pk=MJ3Y3somkGDQVAXOSR189QAqWOcfzYCRkL1cSQgJXnE=
X-Endpoint-Received: by B4 Relay for sariorkunemin@gmail.com/20261103 with auth_id=1408
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Since commit 6d531b9af16e ("wifi: mac80211: rework RX packet
handling"), the MLD link station loop in __ieee80211_rx_handle_packet()
passes rcu_dereference(sdata->link[link_sta->link_id]) to
ieee80211_rx_valid_freq(), which dereferences link->sdata.

ieee80211_vif_update_links() clears sdata->link[] for a removed link
before the link station is taken out of the hash table. A frame from
that link's address in between finds a link station with a NULL link.

Skip such link stations, as the management frame path already does.

Found with AI-assisted code review (Claude Code).

Fixes: 6d531b9af16e ("wifi: mac80211: rework RX packet handling")
Signed-off-by: Orkun Emin Sarı <sariorkunemin@gmail.com>
---
Regression in v7.4-rc1 only; released kernels are not affected. Still
present in v7.4-rc6 and wireless/main. No reproducer was run; build-tested
with W=1.
---
Changes in v2:
- Shorter commit message.
- Use my real name.
- Link to v1: https://patch.msgid.link/20261104-mac80211-mld-null-link-v1-1-4cc9a00bbbaa@gmail.com
---
 net/mac80211/rx.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/net/mac80211/rx.c b/net/mac80211/rx.c
index ecee9348c7..038bca60a7 100644
--- a/net/mac80211/rx.c
+++ b/net/mac80211/rx.c
@@ -5469,7 +5469,7 @@ static void __ieee80211_rx_handle_packet(struct ieee80211_hw *hw,
 			sdata =	sta->sdata;
 			link = rcu_dereference(sdata->link[link_sta->link_id]);
 
-			if (!ieee80211_rx_valid_freq(status->freq, link))
+			if (!link || !ieee80211_rx_valid_freq(status->freq, link))
 				continue;
 
 			if (rx_data_pending) {

---
base-commit: 6628e7d4c6b25c8d18f1345e3a20d21829aae7e4
change-id: 20261104-mac80211-mld-null-link-82fc4b8bfdf1

Best regards,
--  
Orkun Emin Sarı <sariorkunemin@gmail.com>

