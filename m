From: Christopher Griffin <christophergriffin05@gmail.com>
Date: Thu, 10 Dec 2026 12:04:17 -0600
Subject: [PATCH ath-next 1/2] wifi: ath12k: do not put a bank profile after
 a failed recovery
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261210-b4-ath12k-failed-recovery-v1-1-397dbb30dd20@gmail.com>
References: <20261210-b4-ath12k-failed-recovery-v1-0-397dbb30dd20@gmail.com>
In-Reply-To: <20261210-b4-ath12k-failed-recovery-v1-0-397dbb30dd20@gmail.com>
To: Jeff Johnson <jjohnson@kernel.org>
Cc: Baochen Qiang <baochen.qiang@oss.qualcomm.com>, 
 Vasanthakumar Thiagarajan <vasanthakumar.thiagarajan@oss.qualcomm.com>, 
 Jeff Johnson <jeff.johnson@oss.qualcomm.com>, 
 P Praneesh <praneesh.p@oss.qualcomm.com>, 
 Sriram R <sriram.ramachandran@oss.qualcomm.com>, 
 Karthikeyan Periyasamy <karthikeyan.periyasamy@oss.qualcomm.com>, 
 Kalle Valo <kvalo@kernel.org>, linux-wireless@vger.kernel.org, 
 ath12k@lists.infradead.org, 
 Christopher Griffin <christophergriffin05@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796925856; l=3260;
 i=christophergriffin05@gmail.com; s=20261024; h=from:subject:message-id;
 bh=QDekwhUyxnVsoeHDlp3jlB28XcI/IcBZqGaM20MKClo=;
 b=VGpm8Mzsf/NzxW5kUp3TqOhvOkbBFK5m1ziYiFRc/u2us8vNrY0FpWxhEf/GFdkB5W/4VTEpz
 ZutJ+Oq06sSCIlwYpjrN4TODIKB2ZPdi2A4vTZ9LoYfmLtpAWk+BWF8
X-Developer-Key: i=christophergriffin05@gmail.com; a=ed25519;
 pk=oa9tkTNpiGoFWdGvpDHXLSobApmsh9BfrJRJrRJAvWA=
X-Endpoint-Received: by B4 Relay for christophergriffin05@gmail.com/20261024 with auth_id=1309
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A firmware recovery frees the TX bank profiles with the rest of the DP
state: ath12k_core_reconfigure_on_crash() calls
ath12k_dp_cmn_device_deinit(), and ath12k_dp_cmn_device_init()
allocates them again once the new firmware is started. If the recovery
fails, before that point or after it, where the error path of
ath12k_core_qmi_firmware_ready() frees them once more,
dp->bank_profiles stays NULL.

mac80211 is not told of the failure. The interfaces of before the
crash are still there, with arvif->is_created set, and when one of
them is removed ath12k_mac_vdev_delete() runs for it. The vdev delete
command fails, and at its label err_vdev_del the function gives the
bank profile of the interface back. The kernel reports a read from
unreadable memory at virtual address 0000000000000004:

 pc : ath12k_dp_tx_put_bank_profile+0x64/0xb4 [ath12k]
 lr : ath12k_mac_11d_scan_stop+0x3ac/0x500 [ath12k]
 Call trace:
  ath12k_dp_tx_put_bank_profile+0x64/0xb4 [ath12k] (P)
  ath12k_mac_11d_scan_stop+0x3ac/0x500 [ath12k]
  ath12k_mac_op_remove_interface+0x80/0x1cc [ath12k]
  drv_remove_interface+0xb0/0xc0 [mac80211]
  ieee80211_del_virtual_monitor+0x6a0/0xb38 [mac80211]
  ieee80211_stop+0x80/0x140 [mac80211]
  __dev_close_many+0xc4/0x1e0
  netif_close_many+0xa8/0x184
  netif_close+0x3c/0x7c
  dev_close+0x68/0xa0
  nl80211_del_interface+0x40/0x84 [cfg80211]
 Kernel panic - not syncing: Oops: Fatal exception in interrupt

The modules have no symbols for their static functions here: the
second frame is the call in ath12k_mac_vdev_delete(), the fifth is
ieee80211_do_stop().

That address is num_users of bank 0 in an array at NULL, and the
decrement is done under spin_lock_bh(), so the fault ends in a panic.
Seen on QCN9274 when hostapd removed its AP interfaces on an AP with
two cards whose recoveries had failed 740 and 194 seconds before,
with "failed to receive wmi unified ready event: -110".

Leave the count alone when there are no profiles. With that the same
removal went through 39 seconds after a failed recovery, and the
interfaces of the card were gone.

The change and this message were written with Claude, an AI coding
assistant.

Tested-on: QCN9274 hw2.0 PCI WLAN.WBE.1.6-01243-QCAHKSWPL_SILICONZ-1

Fixes: d889913205cf ("wifi: ath12k: driver for Qualcomm Wi-Fi 7 devices")
Signed-off-by: Christopher Griffin <christophergriffin05@gmail.com>
---
 drivers/net/wireless/ath/ath12k/dp.c | 6 +++++-
 1 file changed, 5 insertions(+), 1 deletion(-)

diff --git a/drivers/net/wireless/ath/ath12k/dp.c b/drivers/net/wireless/ath/ath12k/dp.c
index d49576d29da9a..34a6eeaaaaa49 100644
--- a/drivers/net/wireless/ath/ath12k/dp.c
+++ b/drivers/net/wireless/ath/ath12k/dp.c
@@ -391,7 +391,11 @@ static int ath12k_dp_tx_get_bank_profile(struct ath12k_base *ab,
 void ath12k_dp_tx_put_bank_profile(struct ath12k_dp *dp, u8 bank_id)
 {
 	spin_lock_bh(&dp->tx_bank_lock);
-	dp->bank_profiles[bank_id].num_users--;
+	/* A firmware recovery frees the profiles. If it fails they stay
+	 * freed, and the interfaces of before the crash are still there.
+	 */
+	if (dp->bank_profiles)
+		dp->bank_profiles[bank_id].num_users--;
 	spin_unlock_bh(&dp->tx_bank_lock);
 }
 

-- 
2.43.0

