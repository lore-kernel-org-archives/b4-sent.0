From: Anatoliy Oleinikov <admin@wizle.tech>
Date: Sat, 02 Jan 2027 00:37:30 +0000
Subject: [PATCH wireless 2/2] wifi: mac80211: include EHT in maximum AQL
 aggregation
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270102-mac80211-airtime-fixes-v1-2-0889005a77f7@wizle.tech>
References: <20270102-mac80211-airtime-fixes-v1-0-0889005a77f7@wizle.tech>
In-Reply-To: <20270102-mac80211-airtime-fixes-v1-0-0889005a77f7@wizle.tech>
To: Johannes Berg <johannes@sipsolutions.net>, 
 =?utf-8?q?Toke_H=C3=B8iland-J=C3=B8rgensen?= <toke@redhat.com>, 
 Deren Wu <deren.wu@mediatek.com>, 
 Ming Yen Hsieh <mingyen.hsieh@mediatek.com>, 
 Quan Zhou <quan.zhou@mediatek.com>, Bo Jiao <Bo.Jiao@mediatek.com>
Cc: linux-wireless@vger.kernel.org, Felix Fietkau <nbd@nbd.name>, 
 stable@vger.kernel.org, Anatoliy Oleinikov <admin@wizle.tech>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798850250; l=1891;
 i=admin@wizle.tech; s=20261202; h=from:subject:message-id;
 bh=5FtKs1ElryAjw69KwkQCfu4RQdIT/jECh7pTEXItaP8=;
 b=PK6oQDe8gFHkQnrWXunkOQ4MBjxJFTS+mRO0zzRd+eu2+4/MCV0f+F6LUCW1/JEpHTPXB89nZ
 736iF8kuSkGC+15xzUCG8es1bLaZZhlwmD2JUQFiVAL8Uy0gs4X/LLY
X-Developer-Key: i=admin@wizle.tech; a=ed25519;
 pk=hbyYTn3b70/Mc+SQK74Eisxf7NdLpEDQYKQqi8345mA=
X-Endpoint-Received: by B4 Relay for admin@wizle.tech/20261202 with auth_id=1720
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

ieee80211_rate_expected_tx_airtime() spreads the PHY overhead over an
assumed number of aggregated frames. For the fastest rates, where the
data of an average frame takes at most 20 us, it assumes 64 frames for
HE but only 32 for HT and VHT. EHT was added to the rate tables, but not
to this check, so it is handled like HT and VHT. EHT aggregates at least
as much as HE, so this doubles the overhead per frame for no reason.

For a 1024 byte frame with 2 streams and a 0.8 us guard interval, this
gives, in units of 1/1024 us:

                       data   overhead        total
  HE  160 MHz MCS 11   3495        704         4199
  EHT 160 MHz MCS 11   3495       1408 -> 704  4903 -> 4199
  EHT 320 MHz MCS 13   1455       1408 -> 704  2863 -> 2159

So the estimate for EHT is about 17% above HE at the same PHY rate, and
about 33% too high for the 320 MHz rate. AQL then lets fewer frames into
the hardware queues, and the expected throughput derived from this
estimate is about 14% and 25% too low.

Use the same aggregation size for EHT as for HE.

Fixes: 3702a33216e6 ("wifi: mac80211: introduce EHT rate support in AQL airtime")
Cc: stable@vger.kernel.org
Signed-off-by: Anatoliy Oleinikov <admin@wizle.tech>
---
 net/mac80211/airtime.c | 3 ++-
 1 file changed, 2 insertions(+), 1 deletion(-)

diff --git a/net/mac80211/airtime.c b/net/mac80211/airtime.c
index fb3cabbcff77f..595f125e5d116 100644
--- a/net/mac80211/airtime.c
+++ b/net/mac80211/airtime.c
@@ -817,7 +817,8 @@ u32 ieee80211_rate_expected_tx_airtime(struct ieee80211_hw *hw,
 		agg_shift = 3;
 	else if (duration > 70 * 1024) /* <= VHT20 MCS5 2S */
 		agg_shift = 4;
-	else if (stat.encoding != RX_ENC_HE ||
+	else if ((stat.encoding != RX_ENC_HE &&
+		  stat.encoding != RX_ENC_EHT) ||
 		 duration > 20 * 1024) /* <= HE40 MCS6 2S */
 		agg_shift = 5;
 	else

-- 
2.47.3

