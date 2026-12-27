From: Christopher Griffin <christophergriffin05@gmail.com>
Subject: [PATCH ath-next 0/2] wifi: ath11k, ath12k: reconnect the stations
 of an AP after a restart
Date: Sat, 26 Dec 2026 22:13:09 -0600
Message-Id: <20261226-b4-ath-recovery-reconnect-ap-clients-v1-0-4873737b2b2b@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAFWQMGsC/yWNwQrCMBBEf6Xs2YV0lYD+inhI48SuSFqStFRK/
 9203uYxvJmVMpIi061ZKWHWrEOs0J4a8r2LL7A+K5MYsa2I5e7CrvSc4IcZ6XuEGOELu5H9RxF
 L5hCMOYtcLTyoTo0JQZfj5k67HrEUevybPHXv6u8vtG0/YTHog5IAAAA=
X-Change-ID: 20261226-b4-ath-recovery-reconnect-ap-clients-ff0032296ece
To: Jeff Johnson <jjohnson@kernel.org>
Cc: Johannes Berg <johannes@sipsolutions.net>, 
 Chaitanya Tata <chaitanya.mgit@gmail.com>, 
 Florian Maurer <fmaurer@disroot.org>, 
 Julius Bairaktaris <julius@bairaktaris.de>, 
 Baochen Qiang <baochen.qiang@oss.qualcomm.com>, 
 linux-wireless@vger.kernel.org, ath11k@lists.infradead.org, 
 ath12k@lists.infradead.org, linux-kernel@vger.kernel.org, 
 Christopher Griffin <christophergriffin05@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798344790; l=1754;
 i=christophergriffin05@gmail.com; s=20261024; h=from:subject:message-id;
 bh=1Go3CnDjcpB08ALHvB8CrZetLWs5rSPlHHivSsfDxR8=;
 b=t1qZtA14U7xDlLZ8fDFgvJdjeCMgXMOa97j0dfT7bx9cQwa1/GTiCE0VKovoNBXkxBVnC6Zxo
 V93P5vSM6X9BMASylipPP2NKPaYNe66kM40Ud+70W1J+3yVyXe0HqeS
X-Developer-Key: i=christophergriffin05@gmail.com; a=ed25519;
 pk=oa9tkTNpiGoFWdGvpDHXLSobApmsh9BfrJRJrRJAvWA=
X-Endpoint-Received: by B4 Relay for christophergriffin05@gmail.com/20261024 with auth_id=1309
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

After a firmware crash and recovery, the stations of an ath11k or ath12k
AP stay associated but get no data any more. The new firmware numbers
its data frames from 0 again, and the stations drop them as old.

This is the AP side of what commit eff7ba2cb5fb ("wifi: ath10k:
disconnect stations on every firmware restart") fixed for the station
side. Florian Maurer saw it on ath10k APs while testing that patch [1],
and Chaitanya Tata asked which way to fix it [2].

These two patches take a small way that needs nothing new in mac80211:
the driver reports the stations with ieee80211_report_low_ack(), as it
does for a kickout by the firmware, and hostapd disassociates them. The
limit is that hostapd does so only with disassoc_low_ack=1. OpenWrt sets
that, but it is not the default of hostapd. If a mac80211 function that
drops the stations of an AP in any case is preferred, as in option 1 of
[2], I can test that on the same access points.

Mesh peers have the same problem and are not handled here. ath10k APs
are not either.

[1] https://lore.kernel.org/r/20261210113649.3085487-1-fmaurer@disroot.org
[2] https://lore.kernel.org/r/20261211060655.2098288-1-chaitanya.mgit@gmail.com

---
Christopher Griffin (2):
      wifi: ath11k: reconnect the stations of an AP after a restart
      wifi: ath12k: reconnect the stations of an AP after a restart

 drivers/net/wireless/ath/ath11k/mac.c | 18 ++++++++++++++++++
 drivers/net/wireless/ath/ath12k/mac.c | 17 +++++++++++++++++
 2 files changed, 35 insertions(+)
---
base-commit: 6c17058df51333bde765894cdb421862187d8c9d
change-id: 20261226-b4-ath-recovery-reconnect-ap-clients-ff0032296ece

Best regards,
--  
Christopher Griffin <christophergriffin05@gmail.com>

