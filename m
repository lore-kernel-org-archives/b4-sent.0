From: Serafin Leschke <serafin.leschke@hexagon.com>
Date: Tue, 15 Dec 2026 17:01:32 +0100
Subject: [PATCH wireless] wifi: iwlwifi: mvm: fall back to non-A-MSDU TSO
 when no subframe fits
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261215-mvm-tso-zero-subframes-v1-1-4b472c8792f8@hexagon.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yWMwQrCMBAFf6Xs2QUTSUF/RTzE9kVXTCO7bRVL/
 92ox2GYWcigAqNDs5BiFpMyVHCbhrprHC5g6SuT3/rWeRc4z5lHK/yGFrbpnDRmGEff7vsQI3Y
 hUY0fiiSv3/hIT1HcYUanv6nZDd34/dK6fgC+rRlIhAAAAA==
X-Change-ID: 20261215-mvm-tso-zero-subframes-a269d5aae35f
To: Miri Korenblit <miriam.rachel.korenblit@intel.com>
Cc: linux-wireless@vger.kernel.org, stable@vger.kernel.org, 
 Oliver Facklam <oliver.facklam@hexagon.com>, 
 Markus Staeuble <markus.staeuble@hexagon.com>, 
 Serafin Leschke <serafin.leschke@hexagon.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797350542; l=3992;
 i=serafin.leschke@hexagon.com; s=default; h=from:subject:message-id;
 bh=vt31vurqPrVUf/EagS/9Cc9bK3Xn3JnhP/DnF32giJw=;
 b=MvE8f8VcWCd7O5mjY8gslqXCF/7wg0S2Q6hL5KNyrg1OhSYHqMgyhmfuKvw7cb5CvN5CKLvPg
 EoNc1Mca7x/CHSSH4+vWCZz3ukSUg52JFauIahOWg70jQpBVQmxOXaR
X-Developer-Key: i=serafin.leschke@hexagon.com; a=ed25519;
 pk=VUhpFzaCzKoLmKI05mS/7hTnJQ1MvWRS12QCwPOpIxA=
X-Endpoint-Received: by B4 Relay for serafin.leschke@hexagon.com/default with auth_id=1891
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

iwl_mvm_tx_tso() computes how many TCP segments fit into one A-MSDU:

	num_subframes = (max_amsdu_len + pad) / (subf_len + pad);

and iwl_tx_tso_segment() then segments the skb with a gso_size of
num_subframes * mss.

mvmsta->max_amsdu_len is checked for zero at the top of
iwl_mvm_tx_tso() and read again in iwl_mvm_max_amsdu_size(). The TLC
notification handler updates mvmsta->amsdu_enabled and
mvmsta->max_amsdu_len without synchronisation against the TX path. If
the firmware disables A-MSDU between the two reads, max_amsdu_len is 0
and so is num_subframes.

skb_gso_segment() is then called with a gso_size of 0. On a 6.8-based
PREEMPT_RT kernel, skb_segment() never advanced and allocated segments
until it failed with -ENOMEM, stalling the whole system for 40 to 70
seconds with RCU stall reports.

Send plain MPDUs in that case, through the same path used for TIDs
without A-MSDU, as commit 92cee08dc4f0 ("wifi: iwlwifi: mld: fix TSO
segmentation explosion when AMSDU is disabled") does for the mld
driver.

Fixes: 08f7d8b69aaf ("iwlwifi: mvm: bring back mvm GSO code")
Cc: stable@vger.kernel.org
Reported-by: Oliver Facklam <oliver.facklam@hexagon.com>
Suggested-by: Markus Staeuble <markus.staeuble@hexagon.com>
Signed-off-by: Serafin Leschke <serafin.leschke@hexagon.com>
---
Seen on Jetson AGX Thor and Orin systems with Intel AX210 (firmware
86.fb5c9aeb.0) in station mode, running NVIDIA's 6.8.12-based
PREEMPT_RT kernel. With the rate-control debug log and a kprobe trace
enabled, one system froze 17 times in under four hours. Each freeze
followed a TLC notification that set the A-MSDU size to 0 (395 such
notifications that night). The trace shows iwl_mvm_max_amsdu_size()
returning 0, and about 2 us later on the same thread
iwl_mvm_tx_tso_segment() entered with num_subframes == 0. On 6.8 the
WARN_ON_ONCE() on the skb_gso_segment() result then fired with
-ENOMEM once the allocations failed; current trees return -ENOMEM
without a warning.

The double read is unchanged in current mvm, so wireless/main has the
same window.

Unlike the mld fix, no WARN_ON_ONCE() is added: in mvm a zero result
is reachable whenever the firmware disables A-MSDU while a TSO skb is
being prepared, so it does not indicate a driver bug.

Reading mvmsta->max_amsdu_len only once would close the race, but
would still rely on no non-zero limit ever being smaller than one
subframe. The check covers both cases and leaves
iwl_mvm_max_amsdu_size(), which rate control also calls, unchanged.

Testing: compile-tested on wireless/main (arm64, W=1). The same change
on the 6.8-based kernel has run on eight of our systems for one to seven
days without an RCU stall. Four of them had logged RCU stalls in the
weeks before. It has not been runtime-tested on wireless/main.

The analysis, the patch and this changelog were prepared with an AI
coding assistant (Claude) working from our traces and the driver
source; I reviewed the result and can answer for it.
---
 drivers/net/wireless/intel/iwlwifi/mvm/tx.c | 4 ++++
 1 file changed, 4 insertions(+)

diff --git a/drivers/net/wireless/intel/iwlwifi/mvm/tx.c b/drivers/net/wireless/intel/iwlwifi/mvm/tx.c
index d3c2fe830477..2f19d62d431f 100644
--- a/drivers/net/wireless/intel/iwlwifi/mvm/tx.c
+++ b/drivers/net/wireless/intel/iwlwifi/mvm/tx.c
@@ -962,6 +962,10 @@ static int iwl_mvm_tx_tso(struct iwl_mvm *mvm, struct sk_buff *skb,
 	 */
 	num_subframes = (max_amsdu_len + pad) / (subf_len + pad);
 
+	/* Limit smaller than one subframe, send without A-MSDU */
+	if (!num_subframes)
+		return iwl_tx_tso_segment(skb, 1, netdev_flags, mpdus_skb);
+
 	if (sta->max_amsdu_subframes &&
 	    num_subframes > sta->max_amsdu_subframes)
 		num_subframes = sta->max_amsdu_subframes;

---
base-commit: 08d0d57c8b4e3bb880f959d2ef94c67d4cce8a40
change-id: 20261215-mvm-tso-zero-subframes-a269d5aae35f

Best regards,
--  
Serafin Leschke <serafin.leschke@hexagon.com>

