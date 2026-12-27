From: Christopher Griffin <christophergriffin05@gmail.com>
Date: Sat, 26 Dec 2026 22:13:10 -0600
Subject: [PATCH ath-next 1/2] wifi: ath11k: reconnect the stations of an AP
 after a restart
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261226-b4-ath-recovery-reconnect-ap-clients-v1-1-4873737b2b2b@gmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798344790; l=3242;
 i=christophergriffin05@gmail.com; s=20261024; h=from:subject:message-id;
 bh=djIXOEyLAsKDgv2fmd61Kx6zNYeCsmJGv7k+0BBAzek=;
 b=8NhW7DaozToZpCKYBJ4drVp2NRy8wGaC8OKn01yVcJUDGtjPher3yErP54AyKMSSkCL4UHwtq
 n7zyMjfkoMIA37XDNaBi/IZtoyIgAHACYZWYBL/tS8zhCPDIQEtd7sF
X-Developer-Key: i=christophergriffin05@gmail.com; a=ed25519;
 pk=oa9tkTNpiGoFWdGvpDHXLSobApmsh9BfrJRJrRJAvWA=
X-Endpoint-Received: by B4 Relay for christophergriffin05@gmail.com/20261024 with auth_id=1309
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

After a firmware crash and recovery, mac80211 installs the same keys
again and the stations of an AP stay associated. The restarted firmware
begins at 0 with two numbers of the data frames it sends:

- the sequence number, so that a station drops the frames as older than
  its receive window until the number has caught up
- the packet number (PN) of the pairwise key, so that a station drops
  the frames as replays, for as many frames as it got before the crash

An encrypted station that has been connected for a while gets no more
data until it reconnects. It also means that packet numbers are used
twice with one key, which CCMP and GCMP do not allow.

For its own station interfaces the driver already disconnects after a
restart. Do the like for an AP: report every station with
ieee80211_report_low_ack(), as for a kickout by the firmware. hostapd
then disassociates the station, if disassoc_low_ack is set, and it comes
back with a new key and new numbers.

Tested on an IPQ8074 access point (ath11k from backports 7.2) with
forced firmware crashes, one client, and pings from it:

  network  frames before  pings lost after the crash
  WPA2             3012   3201 of 3600
  open              210    205
  open             3010      0 (the sequence number wraps at 4096)

With this patch the client was associated again by itself after 5 of 5
crashes, on WPA2 and open networks, and data was back after about 8
seconds. With disassoc_low_ack=0 it was not. On ath-next this is
compile-tested only.

The change and this message were written with Claude, an AI coding
assistant.

Tested-on: IPQ8074 hw2.0 AHB WLAN.HK.2.9.0.1-02146-QCAHKSWPL_SILICONZ-1

Link: https://lore.kernel.org/r/20261210113649.3085487-1-fmaurer@disroot.org
Signed-off-by: Christopher Griffin <christophergriffin05@gmail.com>
---
 drivers/net/wireless/ath/ath11k/mac.c | 18 ++++++++++++++++++
 1 file changed, 18 insertions(+)

diff --git a/drivers/net/wireless/ath/ath11k/mac.c b/drivers/net/wireless/ath/ath11k/mac.c
index 74e552149bcdb..e2685f738754a 100644
--- a/drivers/net/wireless/ath/ath11k/mac.c
+++ b/drivers/net/wireless/ath/ath11k/mac.c
@@ -9256,6 +9256,15 @@ ath11k_mac_op_set_bitrate_mask(struct ieee80211_hw *hw,
 	return ret;
 }
 
+static void ath11k_mac_restart_disconnect_sta(void *data,
+					      struct ieee80211_sta *sta)
+{
+	struct ath11k_sta *arsta = ath11k_sta_to_arsta(sta);
+
+	if (arsta->arvif->vdev_type == WMI_VDEV_TYPE_AP)
+		ieee80211_report_low_ack(sta, 1);
+}
+
 static void
 ath11k_mac_op_reconfig_complete(struct ieee80211_hw *hw,
 				enum ieee80211_reconfig_type reconfig_type)
@@ -9301,6 +9310,15 @@ ath11k_mac_op_reconfig_complete(struct ieee80211_hw *hw,
 					ieee80211_hw_restart_disconnect(arvif->vif);
 			}
 		}
+
+		/* The restarted firmware numbers its data frames from 0 again,
+		 * both the sequence number and the PN of the unchanged key, and
+		 * the stations drop them as old. Let user space disconnect the
+		 * stations of an AP: they come back with a new key.
+		 */
+		ieee80211_iterate_stations_atomic(hw,
+						  ath11k_mac_restart_disconnect_sta,
+						  NULL);
 	}
 
 	mutex_unlock(&ar->conf_mutex);

-- 
2.43.0

