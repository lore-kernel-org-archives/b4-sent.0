From: Christopher Griffin <christophergriffin05@gmail.com>
Date: Sat, 26 Dec 2026 22:13:11 -0600
Subject: [PATCH ath-next 2/2] wifi: ath12k: reconnect the stations of an AP
 after a restart
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261226-b4-ath-recovery-reconnect-ap-clients-v1-2-4873737b2b2b@gmail.com>
References: <20261226-b4-ath-recovery-reconnect-ap-clients-v1-0-4873737b2b2b@gmail.com>
In-Reply-To: <20261226-b4-ath-recovery-reconnect-ap-clients-v1-0-4873737b2b2b@gmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798344790; l=3007;
 i=christophergriffin05@gmail.com; s=20261024; h=from:subject:message-id;
 bh=PH9H2xL3PO7I7iYSFPtJXlfmAIqov0IW6S61hucDixk=;
 b=nNb0YmaorFMo16YsGVZ7rWVuS0mhEjCK5WS0QmUpLmGWcFn9/z56R5AuYeau3JF95rKLY+NIL
 sTOWSUP+kK7ASVoNx4zt/+tLAp97jxi+f6NYnPpcw7nqRw8ma5EM0QE
X-Developer-Key: i=christophergriffin05@gmail.com; a=ed25519;
 pk=oa9tkTNpiGoFWdGvpDHXLSobApmsh9BfrJRJrRJAvWA=
X-Endpoint-Received: by B4 Relay for christophergriffin05@gmail.com/20261024 with auth_id=1309
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

After a firmware crash and recovery, mac80211 installs the same keys
again and the stations of an AP stay associated. The restarted firmware
begins at 0 with the sequence number of its data frames and with the
packet number (PN) of the pairwise key. The stations drop the frames as
old or as replays, and an encrypted station that has been connected for
a while gets no more data until it reconnects. It also means that packet
numbers are used twice with one key, which CCMP and GCMP do not allow.

For its own station interfaces the driver already disconnects after a
restart, because of the PN. Do the like for an AP: report every station
with ieee80211_report_low_ack(), as for a kickout by the firmware.
hostapd then disassociates the station, if disassoc_low_ack is set, and
it comes back with a new key and new numbers.

Tested on an access point with an IPQ9574 and three QCN9274 (ath12k from
backports 7.2), with forced firmware crashes on the 2.4 GHz and the
5 GHz radio, one WPA2 client, and 1000 or 3000 pings before the crash.
With this patch the client was associated again by itself after 4 of 4
crashes, and data was back 5 to 8 seconds after the crash. With
disassoc_low_ack=0, 2 of 2 crashes left it without data to the end of
the run, 45 seconds. On ath-next this is compile-tested only.

The change and this message were written with Claude, an AI coding
assistant.

Tested-on: QCN9274 hw2.0 PCI WLAN.WBE.1.6-01243-QCAHKSWPL_SILICONZ-1

Link: https://lore.kernel.org/r/20261210113649.3085487-1-fmaurer@disroot.org
Signed-off-by: Christopher Griffin <christophergriffin05@gmail.com>
---
 drivers/net/wireless/ath/ath12k/mac.c | 17 +++++++++++++++++
 1 file changed, 17 insertions(+)

diff --git a/drivers/net/wireless/ath/ath12k/mac.c b/drivers/net/wireless/ath/ath12k/mac.c
index 429925b6270d8..c6db9889b4246 100644
--- a/drivers/net/wireless/ath/ath12k/mac.c
+++ b/drivers/net/wireless/ath/ath12k/mac.c
@@ -13767,6 +13767,15 @@ ath12k_mac_op_set_bitrate_mask(struct ieee80211_hw *hw,
 }
 EXPORT_SYMBOL(ath12k_mac_op_set_bitrate_mask);
 
+static void ath12k_mac_restart_disconnect_sta(void *data,
+					      struct ieee80211_sta *sta)
+{
+	struct ath12k_sta *ahsta = ath12k_sta_to_ahsta(sta);
+
+	if (ahsta->ahvif->vdev_type == WMI_VDEV_TYPE_AP)
+		ieee80211_report_low_ack(sta, 1);
+}
+
 void
 ath12k_mac_op_reconfig_complete(struct ieee80211_hw *hw,
 				enum ieee80211_reconfig_type reconfig_type)
@@ -13847,6 +13856,14 @@ ath12k_mac_op_reconfig_complete(struct ieee80211_hw *hw,
 			}
 		}
 	}
+
+	/* The restarted firmware numbers its data frames from 0 again, both the
+	 * sequence number and the PN of the unchanged key, and the stations drop
+	 * them as old. Let user space disconnect the stations of an AP: they come
+	 * back with a new key.
+	 */
+	ieee80211_iterate_stations_atomic(hw, ath12k_mac_restart_disconnect_sta,
+					  NULL);
 }
 EXPORT_SYMBOL(ath12k_mac_op_reconfig_complete);
 

-- 
2.43.0

