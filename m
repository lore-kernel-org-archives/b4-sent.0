From: Anatoliy Oleinikov <admin@wizle.tech>
Subject: [PATCH wireless 0/2] wifi: mac80211: airtime estimate fixes
Date: Sat, 02 Jan 2027 00:37:28 +0000
Message-Id: <20270102-mac80211-airtime-fixes-v1-0-0889005a77f7@wizle.tech>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAMhGOGsC/zWMwQrCMBBEf6Xs2YUkCq3+inhI4tau2FR2Uy2U/
 ruJ4vHNzJsVlIRJ4dSsIPRi5SkVsLsG4uDTjZCvhcEZ1xprHI4+dsZZi54l80jY80KKrT/Q0UY
 XOrOHIj+FvkVxz/BmoQepwuXX6BzuFHP9rdvglTCIT3Go0X+N/SSYaMmwbR+g7U0LqAAAAA==
X-Change-ID: 20270102-mac80211-airtime-fixes-7a4e91c2b803
To: Johannes Berg <johannes@sipsolutions.net>, 
 =?utf-8?q?Toke_H=C3=B8iland-J=C3=B8rgensen?= <toke@redhat.com>, 
 Deren Wu <deren.wu@mediatek.com>, 
 Ming Yen Hsieh <mingyen.hsieh@mediatek.com>, 
 Quan Zhou <quan.zhou@mediatek.com>, Bo Jiao <Bo.Jiao@mediatek.com>
Cc: linux-wireless@vger.kernel.org, Felix Fietkau <nbd@nbd.name>, 
 stable@vger.kernel.org, Anatoliy Oleinikov <admin@wizle.tech>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798850250; l=1793;
 i=admin@wizle.tech; s=20261202; h=from:subject:message-id;
 bh=v2x0USWp+K1f/CBrgSUEN0uyQJL/L6T04g5Ea+RIZYU=;
 b=q5itBQtLuyX2m6MLCiA89SeCKvPKHz3XZKB+14o2exXToH3Blz+gGqo9CT7DH1JBaanXzZMal
 oJWWPZHVl4KCvr1JByrHagXbldwXMt4viQsCwNsvSi2wF/1+Ll8w21S
X-Developer-Key: i=admin@wizle.tech; a=ed25519;
 pk=hbyYTn3b70/Mc+SQK74Eisxf7NdLpEDQYKQqi8345mA=
X-Endpoint-Received: by B4 Relay for admin@wizle.tech/20261202 with auth_id=1720
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Two small fixes for the airtime estimates in net/mac80211/airtime.c.

Patch 1 rejects rates whose stream count, bandwidth or HE guard interval
does not exist for their encoding. They select a group of another rate
in airtime_mcs_groups and give a wrong estimate. It follows the recent
fix for the EHT guard interval, commit 582edbdbc5d2 ("wifi: mac80211:
reject invalid EHT guard intervals in airtime estimates").

Patch 2 makes fast EHT rates use the same aggregation size as HE. They
still use the smaller one of HT and VHT, which makes the estimate up to
a third too high for the rates shown in the patch.

Julius Bairaktaris has a series for wireless-next that also changes this
file [1]: it does the multiplications in 64 bits and passes on the ampdu
argument of ieee80211_calc_expected_tx_airtime(). This series does not
touch either of these.

Tested with a local KUnit suite covering all 13 invalid rate combinations
(HT/VHT/HE oversized bandwidths, HE GI 3, and NSS 0 for VHT/HE/EHT) plus
the EHT 160 MHz and 320 MHz aggregation estimates on arm64 QEMU: all 15
cases fail on wireless/for-next (f6d1bb828be5) and all 15 pass with both
patches applied (alongside all 89 existing mac80211 KUnit tests, 104/104).

[1] https://lore.kernel.org/linux-wireless/20261222221535.3685834-1-julius@bairaktaris.de/

---
Anatoliy Oleinikov (2):
      wifi: mac80211: validate NSS, bandwidth and HE GI in ieee80211_get_rate_duration()
      wifi: mac80211: include EHT in maximum AQL aggregation

 net/mac80211/airtime.c | 13 ++++++++++++-
 1 file changed, 12 insertions(+), 1 deletion(-)
---
base-commit: f6d1bb828be5f391126146200bc99f4b4ad0fee3
change-id: 20270102-mac80211-airtime-fixes-7a4e91c2b803

Best regards,
--  
Anatoliy Oleinikov <admin@wizle.tech>

