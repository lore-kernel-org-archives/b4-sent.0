From: Anatoliy Oleinikov <admin@wizle.tech>
Date: Sat, 02 Jan 2027 00:37:29 +0000
Subject: [PATCH wireless 1/2] wifi: mac80211: validate NSS, bandwidth and
 HE GI in ieee80211_get_rate_duration()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270102-mac80211-airtime-fixes-v1-1-0889005a77f7@wizle.tech>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798850250; l=3326;
 i=admin@wizle.tech; s=20261202; h=from:subject:message-id;
 bh=l3gOLpd3LYBpwep/2v/VPaqLjAT8av6nN+qpQsAZU+o=;
 b=x7XUqYqEFVYaEoZU6UGwu9zUDNaRQ03iO8hXHRxv8jB1j+cm34XPT1S6nnOKsBewYJW4AwhMe
 XXyaES31zcDD8GsJBghCbsRAETfXbxUTqVlrHxa46+8xyS7PYUpPJxd
X-Developer-Key: i=admin@wizle.tech; a=ed25519;
 pk=hbyYTn3b70/Mc+SQK74Eisxf7NdLpEDQYKQqi8345mA=
X-Endpoint-Received: by B4 Relay for admin@wizle.tech/20261202 with auth_id=1720
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

ieee80211_get_rate_duration() computes an index into airtime_mcs_groups
from the stream count, guard interval and bandwidth of a rate. The table
holds the groups of all encodings back to back: HT in 0-15, VHT in
16-47, HE in 48-143 and EHT in 144-263. A value that the encoding does
not support selects a group of another rate, often of another encoding,
and gives a plausible but wrong duration:

- HE guard interval 3 selects the next wider bandwidth with a 0.8 us
  guard interval. At 160 MHz, it selects EHT 20 MHz (groups 144-151).
- No streams selects the group before the intended one. With the first
  guard interval at 20 MHz, that is HT40 (group 15) for VHT, VHT 160 MHz
  (group 47) for HE and HE 160 MHz (group 143) for EHT. Otherwise, it is
  the group with the most streams of the previous guard interval or
  bandwidth.
- HT at 80, 160 or 320 MHz selects VHT at 20, 40 or 80 MHz (groups
  16-39), VHT at 320 MHz selects HE at 20 MHz (groups 48-55), and HE at
  320 MHz selects EHT at 20 MHz (groups 144-167).

All of these stay within the table, so this is not an out-of-bounds
read, unlike the EHT guard interval fixed by commit 582edbdbc5d2 ("wifi:
mac80211: reject invalid EHT guard intervals in airtime estimates").

mt7915, mt7921 and mt7925 copy the 2-bit guard interval field of the
hardware rate table to he_gi without a check. ath11k and ath12k fall back
to the NSS known from the association if they have no better value, and
do not check that it is set. The TX status validation does not look at
HE and EHT rates, so both can reach this function. I do not know of a
driver that reports an unsupported bandwidth, but the exported
ieee80211_calc_rx_airtime() does not rule it out either.

Return 0 in all of these cases, as for an invalid EHT guard interval.
Do not warn, as the values come from the hardware or the firmware.

Found by code inspection.

Fixes: db3e1c40cf2f ("mac80211: Import airtime calculation code from mt76")
Fixes: 3702a33216e6 ("wifi: mac80211: introduce EHT rate support in AQL airtime")
Cc: stable@vger.kernel.org
Signed-off-by: Anatoliy Oleinikov <admin@wizle.tech>
---
 net/mac80211/airtime.c | 10 ++++++++++
 1 file changed, 10 insertions(+)

diff --git a/net/mac80211/airtime.c b/net/mac80211/airtime.c
index c31540ff42e0c..fb3cabbcff77f 100644
--- a/net/mac80211/airtime.c
+++ b/net/mac80211/airtime.c
@@ -535,16 +535,23 @@ static u32 ieee80211_get_rate_duration(struct ieee80211_hw *hw,
 
 	switch (status->encoding) {
 	case RX_ENC_VHT:
+		if (bw > BW_160)
+			return 0;
 		streams = status->nss;
 		idx = status->rate_idx;
 		group = VHT_GROUP_IDX(streams, sgi, bw);
 		break;
 	case RX_ENC_HT:
+		if (bw > BW_40)
+			return 0;
 		streams = ((status->rate_idx >> 3) & 3) + 1;
 		idx = status->rate_idx & 7;
 		group = HT_GROUP_IDX(streams, sgi, bw);
 		break;
 	case RX_ENC_HE:
+		if (bw > BW_160 ||
+		    status->he_gi > NL80211_RATE_INFO_HE_GI_3_2)
+			return 0;
 		streams = status->nss;
 		idx = status->rate_idx;
 		group = HE_GROUP_IDX(streams, status->he_gi, bw);
@@ -561,6 +568,9 @@ static u32 ieee80211_get_rate_duration(struct ieee80211_hw *hw,
 		return 0;
 	}
 
+	if (!streams)
+		return 0;
+
 	switch (status->encoding) {
 	case RX_ENC_EHT:
 	case RX_ENC_HE:

-- 
2.47.3

