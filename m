From: Christopher Griffin <christophergriffin05@gmail.com>
Date: Thu, 10 Dec 2026 12:04:05 -0600
Subject: [PATCH ath-next 1/4] wifi: ath12k: send no WMI command before the
 firmware is ready
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261210-b4-ath12k-recovery-ce-rings-v1-1-013c29fd2719@gmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796925844; l=4807;
 i=christophergriffin05@gmail.com; s=20261024; h=from:subject:message-id;
 bh=XhUWuEIEUI7o5WWGS1v0CgxhZiOkYhH4YfKET7LDxHY=;
 b=Od+mC9lQ8qk03wbBfUMgihAs7qsySdOdmk43QzyKxcB7+ZQltzIs5hyBk4QDC4u0MXnBosSWV
 EpZDotKvi5tDvC+RM6+FB/yNmayIrA8WcFLWMlWPRBw9+BtpqInH6Hb
X-Developer-Key: i=christophergriffin05@gmail.com; a=ed25519;
 pk=oa9tkTNpiGoFWdGvpDHXLSobApmsh9BfrJRJrRJAvWA=
X-Endpoint-Received: by B4 Relay for christophergriffin05@gmail.com/20261024 with auth_id=1309
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When the firmware crashes, the driver loads it again and sets it up
in ath12k_core_reconfigure_on_crash(). mac80211 learns of the restart
only after that, when ath12k_core_restart() calls
ieee80211_restart_hw(). Until then it keeps calling into the driver,
and nothing holds back the WMI commands of those calls. On an AP
hostapd is enough to send some: with bss_load_update_period set it
reads the channel survey and updates the beacon of each BSS every few
seconds.

Two failures were seen on QCN9274. In the first the command is sent
while the HAL memory is freed and allocated again, through the CE
ring of the WMI pipe, which still points into the freed block:

 Unable to handle kernel paging request at virtual address ffffffc08271510c
 pc : ath12k_hal_srng_access_begin+0x8/0x30 [ath12k]
 lr : ath12k_ce_send+0x10c/0x300 [ath12k]
 Call trace:
  ath12k_hal_srng_access_begin+0x8/0x30 [ath12k] (P)
  ath12k_htc_send+0x178/0x420 [ath12k]
  ath12k_wmi_cmd_send+0x2c/0x184 [ath12k]
  ath12k_wmi_pdev_bss_chan_info_request+0x6c/0x100 [ath12k]
  ath12k_mac_op_get_survey+0x200/0x264 [ath12k]
  ieee80211_dump_survey+0x38/0x5c [mac80211]
  nl80211_dump_survey+0xf0/0x184 [cfg80211]
 Kernel panic - not syncing: Oops: Fatal exception in interrupt

In the second the rings are valid again, and a beacon update comes
while ath12k_core_start() brings the new firmware up. A command that
finds an HTC credit on the WMI endpoint is sent at once, whether the
firmware has reported ready or not. HTC debug shows it on two cards
of one AP: one command on the first and two on the second took the
credits the endpoint had left and went out 18 and 17 ms before the
"Target ready!" of the HTC handshake, ahead of WMI_INIT_CMDID. The
next command waited for a credit and failed after three seconds with
-ESHUTDOWN, so the firmware had crashed again by then. Its ready
event never came:

 failed to receive wmi unified ready event: -110
 failed to start core: -110
 failed to reconfigure driver on crash recovery

Until its ready event the firmware gets one WMI command,
WMI_INIT_CMDID, from ath12k_core_start() itself. Keep that state in a
new device flag, ATH12K_FLAG_WMI_READY: set it when the ready event
arrives and clear it in ath12k_wmi_detach(), which
ath12k_core_reconfigure_on_crash() calls before it frees the HAL
memory. While the flag is clear, ath12k_wmi_cmd_send() fails every
other command with -ESHUTDOWN, the error it already returns for a
command that fails while ATH12K_FLAG_CRASH_FLUSH is set. mac80211
configures the interfaces again once the hardware has been restarted.

The change and this message were written with Claude, an AI coding
assistant.

Tested-on: QCN9274 hw2.0 PCI WLAN.WBE.1.6-01243-QCAHKSWPL_SILICONZ-1

Fixes: d889913205cf ("wifi: ath12k: driver for Qualcomm Wi-Fi 7 devices")
Signed-off-by: Christopher Griffin <christophergriffin05@gmail.com>
---
 drivers/net/wireless/ath/ath12k/core.h |  1 +
 drivers/net/wireless/ath/ath12k/wmi.c  | 11 +++++++++++
 2 files changed, 12 insertions(+)

diff --git a/drivers/net/wireless/ath/ath12k/core.h b/drivers/net/wireless/ath/ath12k/core.h
index 172a02dd24e1e..94cfcf1868ea9 100644
--- a/drivers/net/wireless/ath/ath12k/core.h
+++ b/drivers/net/wireless/ath/ath12k/core.h
@@ -288,6 +288,7 @@ enum ath12k_dev_flags {
 	ATH12K_FLAG_FTM_SEGMENTED,
 	ATH12K_FLAG_FIXED_MEM_REGION,
 	ATH12K_FLAG_MULTI_MSI_VECTORS,
+	ATH12K_FLAG_WMI_READY,
 };
 
 struct ath12k_tx_conf {
diff --git a/drivers/net/wireless/ath/ath12k/wmi.c b/drivers/net/wireless/ath/ath12k/wmi.c
index 561b76b5b6cc8..d1dd491eeba12 100644
--- a/drivers/net/wireless/ath/ath12k/wmi.c
+++ b/drivers/net/wireless/ath/ath12k/wmi.c
@@ -436,6 +436,14 @@ int ath12k_wmi_cmd_send(struct ath12k_wmi_pdev *wmi, struct sk_buff *skb,
 
 	might_sleep();
 
+	/* Before its ready event the firmware takes the init command only.
+	 * That holds again while the driver sets the firmware up after a
+	 * firmware crash, when mac80211 does not know of the restart yet.
+	 */
+	if (cmd_id != WMI_INIT_CMDID &&
+	    !test_bit(ATH12K_FLAG_WMI_READY, &wmi_ab->ab->dev_flags))
+		return -ESHUTDOWN;
+
 	wait_event_timeout(wmi_ab->tx_credits_wq, ({
 		ret = ath12k_wmi_cmd_send_nowait(wmi, skb, cmd_id);
 
@@ -7398,6 +7406,7 @@ static int ath12k_ready_event(struct ath12k_base *ab, struct sk_buff *skb)
 		return ret;
 	}
 
+	set_bit(ATH12K_FLAG_WMI_READY, &ab->dev_flags);
 	complete(&ab->wmi_ab.unified_ready);
 	return 0;
 }
@@ -11231,6 +11240,8 @@ void ath12k_wmi_detach(struct ath12k_base *ab)
 {
 	int i;
 
+	clear_bit(ATH12K_FLAG_WMI_READY, &ab->dev_flags);
+
 	/* TODO: Deinit wmi resource specific to SOC as required */
 
 	for (i = 0; i < ab->htc.wmi_ep_count; i++)

-- 
2.43.0

