From: Christopher Griffin <christophergriffin05@gmail.com>
Date: Thu, 10 Dec 2026 12:04:07 -0600
Subject: [PATCH ath-next 3/4] wifi: ath12k: do not request a channel survey
 while the hardware restarts
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261210-b4-ath12k-recovery-ce-rings-v1-3-013c29fd2719@gmail.com>
References: <20261210-b4-ath12k-recovery-ce-rings-v1-0-013c29fd2719@gmail.com>
In-Reply-To: <20261210-b4-ath12k-recovery-ce-rings-v1-0-013c29fd2719@gmail.com>
To: Jeff Johnson <jjohnson@kernel.org>
Cc: Baochen Qiang <baochen.qiang@oss.qualcomm.com>, 
 Vasanthakumar Thiagarajan <vasanthakumar.thiagarajan@oss.qualcomm.com>, 
 Jeff Johnson <jeff.johnson@oss.qualcomm.com>, 
 Jose Ignacio Tornos Martinez <jtornosm@redhat.com>, 
 Runyu Xiao <runyu.xiao@seu.edu.cn>, 
 P Praneesh <praneesh.p@oss.qualcomm.com>, 
 Sriram R <sriram.ramachandran@oss.qualcomm.com>, 
 Karthikeyan Periyasamy <karthikeyan.periyasamy@oss.qualcomm.com>, 
 Kalle Valo <kvalo@kernel.org>, linux-wireless@vger.kernel.org, 
 ath12k@lists.infradead.org, 
 Christopher Griffin <christophergriffin05@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796925844; l=2493;
 i=christophergriffin05@gmail.com; s=20261024; h=from:subject:message-id;
 bh=op7uy2uVHbHW3uuTa3eo9FKcDf0o1/mf9DOy60AsbU0=;
 b=CD6iiUvdDfWM1+0Q/y/jdX4RWSpnDQeh6bQPlUq9yrbch8DNsmSDtuCABVv119iXY+7IloaB3
 E8PmnZo5x+BAfroRWoLses/tiPOd+nmlmuIEFak8V3Ujimfq6BQyKwx
X-Developer-Key: i=christophergriffin05@gmail.com; a=ed25519;
 pk=oa9tkTNpiGoFWdGvpDHXLSobApmsh9BfrJRJrRJAvWA=
X-Endpoint-Received: by B4 Relay for christophergriffin05@gmail.com/20261024 with auth_id=1309
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

ath12k_mac_op_get_survey() sends WMI_PDEV_BSS_CHAN_INFO_REQUEST_CMDID
and waits up to three seconds for the answer. hostapd reads the
survey every few seconds when it reports the channel load
(bss_load_update_period), so on an AP a request falls into the
recovery from a firmware crash sooner or later.

While the firmware is not ready, the request is refused since the
first patch of this series. One window is left. When
ath12k_core_reconfigure_on_crash() is done, the firmware takes
commands again and the driver calls ieee80211_restart_hw(). Until
mac80211 has started the hardware again the pdev is not active, and
the answer to a request sent then is dropped:

 invalid pdev id 1 in bss_chan_info event
 bss channel survey timed out

The request waits its three seconds with the wiphy lock held, and the
restart needs that lock: "pdev 1 successfully recovered" came 0.2 s
after the timeout in each recovery tested with a check of
ATH12K_FLAG_RECOVERY in this place. That flag is cleared before
ieee80211_restart_hw() is called.

Skip the request unless the hardware state is ATH12K_HW_STATE_ON, as
ath12k_mac_get_fw_stats() does. The state leaves ON in
ath12k_core_post_reconfigure_recovery(), before the firmware is loaded
again, and returns to it in ath12k_mac_op_reconfig_complete(), so the
check covers the whole recovery. It is written with the wiphy lock
held, which this function holds too. While the request is skipped the
survey reports the values of the last answer.

The change and this message were written with Claude, an AI coding
assistant.

Tested-on: QCN9274 hw2.0 PCI WLAN.WBE.1.6-01243-QCAHKSWPL_SILICONZ-1
Signed-off-by: Christopher Griffin <christophergriffin05@gmail.com>
---
 drivers/net/wireless/ath/ath12k/mac.c | 6 ++++++
 1 file changed, 6 insertions(+)

diff --git a/drivers/net/wireless/ath/ath12k/mac.c b/drivers/net/wireless/ath/ath12k/mac.c
index fc0e30c5162aa..b251c3bdf55b5 100644
--- a/drivers/net/wireless/ath/ath12k/mac.c
+++ b/drivers/net/wireless/ath/ath12k/mac.c
@@ -13868,6 +13868,12 @@ ath12k_mac_update_bss_chan_survey(struct ath12k *ar,
 		return;
 	}
 
+	/* The firmware cannot answer while the hardware is restarted after a
+	 * firmware crash. Keep the last survey data until it is on again.
+	 */
+	if (ath12k_ar_to_ah(ar)->state != ATH12K_HW_STATE_ON)
+		return;
+
 	reinit_completion(&ar->bss_survey_done);
 
 	ret = ath12k_wmi_pdev_bss_chan_info_request(ar, type);

-- 
2.43.0

