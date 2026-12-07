From: Christopher Griffin <christophergriffin05@gmail.com>
Date: Mon, 07 Dec 2026 11:41:26 -0600
Subject: [PATCH ath-next] wifi: ath12k: decode the 320 MHz bandwidth of the
 HTT PPDU user rate
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261207-ath12k-320mhz-user-rate-bw-v1-1-3fb9108d93db@gmail.com>
X-B4-Tracking: v=1; b=H4sIAMXvFmsC/yWMQQrCMBAAv1L27EKyahW/Ij2kyWpWMUqS2tLSv
 7vqcRhmFiichQucmgUyv6XIMynYTQM+unRllKAMZKi1ZCy6Gi3dcUvmEWccNMfsKmM/4j6QD46
 4PRx3oINX5otMv/kZtMPEU4Xub8rQ39jX7xvW9QM0SbHTiAAAAA==
X-Change-ID: 20261201-ath12k-320mhz-user-rate-bw-5d2cda2e6784
To: Jeff Johnson <jjohnson@kernel.org>
Cc: Sarika Sharma <sarika.sharma@oss.qualcomm.com>, 
 Vasanthakumar Thiagarajan <vasanthakumar.thiagarajan@oss.qualcomm.com>, 
 Jeff Johnson <jeff.johnson@oss.qualcomm.com>, 
 linux-wireless@vger.kernel.org, ath12k@lists.infradead.org, 
 Christopher Griffin <christophergriffin05@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796665285; l=4579;
 i=christophergriffin05@gmail.com; s=20261024; h=from:subject:message-id;
 bh=CBnQLOtuwBzgrsmBYGJXjSpGZKVQO0sRMu0F9HPAr/I=;
 b=Iw1ghNWfBXRHkDitTvUseFNiajTZhcZkHd9LsVIjQpyUgJrP9ubXFU0kL6CzHGHjhpoFj9AXs
 nigNJGGsRWNA+ljffofX5DfuoyCvhpMy1PCVxtWzAm1E/AkSV7cr19u
X-Developer-Key: i=christophergriffin05@gmail.com; a=ed25519;
 pk=oa9tkTNpiGoFWdGvpDHXLSobApmsh9BfrJRJrRJAvWA=
X-Endpoint-Received: by B4 Relay for christophergriffin05@gmail.com/20261024 with auth_id=1309
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

ath12k_update_per_peer_tx_stats() turns the bandwidth field of the HTT
PPDU user rate into enum ath12k_supported_bw by subtracting 2. The
field holds the firmware's enum HTT_PPDU_STATS_BW, where that works
from 20 MHz (2) to 160 MHz (5), but 320 MHz is 8. The result, 6, is
not an ath12k bandwidth, and ath12k_mac_bw_to_mac80211_bw() turns it
into RATE_INFO_BW_20.

The TX completion path also writes the peer's TX rate, from a
bandwidth code of its own that it decodes correctly. So the TX bitrate
iw shows for a 320 MHz EHT station switches between the right value
and the 20 MHz rate of the same MCS, such as "286.7 MBit/s EHT-MCS 11
EHT-NSS 2" on a 320 MHz link.

Add the two codes that follow HTT_PPDU_STATS_BANDWIDTH_DYN in the
firmware interface, DYN_PATTERNS (7) and 320MHZ (8), and map the field
with a switch. Codes with no ath12k bandwidth give 20 MHz.

The change, this message and the test were written with Claude, an AI
coding assistant.

Tested-on: QCN9274 hw2.0 PCI WLAN.WBE.1.6-01243-QCAHKSWPL_SILICONZ-1

Fixes: ebde0514b4f4 ("wifi: ath12k: add EHT support for TX rate")
Signed-off-by: Christopher Griffin <christophergriffin05@gmail.com>
---
Found on an Arista C-460 (IPQ9574 with QCN9274 hw2.0) running OpenWrt,
with a Wi-Fi 7 client at 320 MHz on 6 GHz. A debug print in both paths
showed, for the same traffic, a bandwidth field of 8 in the HTT user
rate and a bandwidth code of 4 (ATH12K_BW_320) in the TX completion
status.

Tested on that board with Linux 6.18 and ath12k from backports 7.2,
carrying the same change. With downlink traffic the station dump then
showed only 320 MHz EHT rates for data frames (3843.1 MBit/s at
EHT-MCS 9 NSS 2, 3459.3 at MCS 8). The code in ath-next is the same
there; on ath-next the patch is compile-tested only.

The values 7 and 8 are the ones in Qualcomm's htt_ppdu_stats.h. One
change in behaviour: HTT_PPDU_STATS_BANDWIDTH_DYN (6) used to come out
as ATH12K_BW_320 through the subtraction and now gives 20 MHz. I don't
know when the firmware reports DYN in a user rate.
---
 drivers/net/wireless/ath/ath12k/dp_htt.c | 22 +++++++++++++++++++++-
 drivers/net/wireless/ath/ath12k/dp_htt.h |  2 ++
 2 files changed, 23 insertions(+), 1 deletion(-)

diff --git a/drivers/net/wireless/ath/ath12k/dp_htt.c b/drivers/net/wireless/ath/ath12k/dp_htt.c
index 25c1f915defde..70f0aea4937bf 100644
--- a/drivers/net/wireless/ath/ath12k/dp_htt.c
+++ b/drivers/net/wireless/ath/ath12k/dp_htt.c
@@ -183,6 +183,26 @@ int ath12k_dp_htt_tlv_iter(struct ath12k_base *ab, const void *ptr, size_t len,
 	return 0;
 }
 
+/* The user rate carries the bandwidth as enum HTT_PPDU_STATS_BW, whose
+ * 320 MHz code does not follow on from the 160 MHz one.
+ */
+static enum ath12k_supported_bw ath12k_htt_usr_rate_bw(__le32 rate_flags)
+{
+	switch (HTT_USR_RATE_BW(rate_flags)) {
+	case HTT_PPDU_STATS_BANDWIDTH_40MHZ:
+		return ATH12K_BW_40;
+	case HTT_PPDU_STATS_BANDWIDTH_80MHZ:
+		return ATH12K_BW_80;
+	case HTT_PPDU_STATS_BANDWIDTH_160MHZ:
+		return ATH12K_BW_160;
+	case HTT_PPDU_STATS_BANDWIDTH_320MHZ:
+		return ATH12K_BW_320;
+	case HTT_PPDU_STATS_BANDWIDTH_20MHZ:
+	default:
+		return ATH12K_BW_20;
+	}
+}
+
 static void
 ath12k_update_per_peer_tx_stats(struct ath12k_pdev_dp *dp_pdev,
 				struct htt_ppdu_stats *ppdu_stats, u8 user)
@@ -233,7 +253,7 @@ ath12k_update_per_peer_tx_stats(struct ath12k_pdev_dp *dp_pdev,
 
 	user_rate = &usr_stats->rate;
 	flags = HTT_USR_RATE_PREAMBLE(user_rate->rate_flags);
-	bw = HTT_USR_RATE_BW(user_rate->rate_flags) - 2;
+	bw = ath12k_htt_usr_rate_bw(user_rate->rate_flags);
 	nss = HTT_USR_RATE_NSS(user_rate->rate_flags) + 1;
 	mcs = HTT_USR_RATE_MCS(user_rate->rate_flags);
 	sgi = HTT_USR_RATE_GI(user_rate->rate_flags);
diff --git a/drivers/net/wireless/ath/ath12k/dp_htt.h b/drivers/net/wireless/ath/ath12k/dp_htt.h
index 1d192bde0c29c..79c6f12b51094 100644
--- a/drivers/net/wireless/ath/ath12k/dp_htt.h
+++ b/drivers/net/wireless/ath/ath12k/dp_htt.h
@@ -1116,6 +1116,8 @@ enum HTT_PPDU_STATS_BW {
 	HTT_PPDU_STATS_BANDWIDTH_80MHZ  = 4,
 	HTT_PPDU_STATS_BANDWIDTH_160MHZ = 5, /* includes 80+80 */
 	HTT_PPDU_STATS_BANDWIDTH_DYN    = 6,
+	HTT_PPDU_STATS_BANDWIDTH_DYN_PATTERNS = 7,
+	HTT_PPDU_STATS_BANDWIDTH_320MHZ = 8,
 };
 
 #define HTT_PPDU_STATS_CMN_FLAGS_FRAME_TYPE_M	GENMASK(7, 0)

---
base-commit: 5a8133e555325daad4cb4638887a5dc55e9e7ed8
change-id: 20261201-ath12k-320mhz-user-rate-bw-5d2cda2e6784

Best regards,
--  
Christopher Griffin <christophergriffin05@gmail.com>

