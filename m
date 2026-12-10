From: Christopher Griffin <christophergriffin05@gmail.com>
Date: Thu, 10 Dec 2026 12:04:18 -0600
Subject: [PATCH ath-next 2/2] wifi: ath12k: do not reap the CE rings after
 a failed recovery
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261210-b4-ath12k-failed-recovery-v1-2-397dbb30dd20@gmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796925856; l=3582;
 i=christophergriffin05@gmail.com; s=20261024; h=from:subject:message-id;
 bh=zFqQGbBI63ILEi8HTGP1IvimTJkeup5err8BZCux+UM=;
 b=qvgswfmz6qhsM73ZFGGuwcvW2Hgwk8/fvGhDTG3rbqdAgtX4VyGkwpWotPuSmbgQSpsuizuUJ
 VHmGpGumYiXBSKLOpjWrLMJdSooPSSGyASRRGRkIweqgI9YdhyeP9ms
X-Developer-Key: i=christophergriffin05@gmail.com; a=ed25519;
 pk=oa9tkTNpiGoFWdGvpDHXLSobApmsh9BfrJRJrRJAvWA=
X-Endpoint-Received: by B4 Relay for christophergriffin05@gmail.com/20261024 with auth_id=1309
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When a firmware recovery fails, ath12k_core_reconfigure_on_crash()
frees the HAL memory with ath12k_hal_srng_deinit() and returns the
error. Nothing sets the CE rings up again after that, so a CE source
ring keeps the tp_addr that ath12k_hal_srng_setup() gave it, a pointer
into hal->rdp, and that block is freed.

Unloading the driver stops such a device once more.
ath12k_core_hw_group_cleanup() calls ath12k_core_stop() for every
device of the group, and ath12k_hif_stop() ends in
ath12k_ce_cleanup_pipes(), which reaps the completed sends of the
pipes that run without an interrupt. For that it reads the tail
pointer of the ring:

 Unable to handle kernel paging request at virtual address ffffffc095b45110
 pc : ath12k_hal_srng_access_begin+0x8/0x30 [ath12k]
 Call trace:
  ath12k_hal_srng_access_begin+0x8/0x30 [ath12k] (P)
  ath12k_ce_cleanup_pipes+0xd0/0x104 [ath12k]
  ath12k_pci_stop+0xe0/0xf8 [ath12k]
  ath12k_rfkill_work+0x1ac/0x21c [ath12k]
  ath12k_core_hw_group_cleanup+0x7c/0xbc [ath12k]
  ath12k_pci_remove+0x6c/0x130 [ath12k]
  pci_device_remove+0x44/0xbc
  device_remove+0x4c/0x80
  __device_release_driver+0x108/0x1b8
  driver_detach+0xf4/0x15c
  bus_remove_driver+0x68/0xb8
  driver_unregister+0x30/0x60
  pci_unregister_driver+0x20/0xf0
 Kernel panic - not syncing: Oops: Fatal exception in interrupt

The module has no symbols for its static functions here: the fourth
frame is ath12k_core_stop().

The page offset 0x110 is 4 * 68, and ring 68 is
HAL_SRNG_RING_ID_CE4_SRC: the source ring of CE 4, the pipe for HTT
messages to the target and the first one with CE_ATTR_DIS_INTR. Seen
on QCN9274 when the driver was unloaded with one card of three in
that state. The AHB stop function calls ath12k_ce_cleanup_pipes() as
well.

Skip the reap when the HAL memory is not there. The recovery has
reaped the rings itself while their pointers were good, at its start
and in the error path of ath12k_core_start() if it got that far, and
the firmware has been shut down since.

With this change and the previous one the unload went through twice
on that AP, each time about 80 seconds after the recovery of one card
had failed: once after hostapd had removed its interfaces, once with
the interfaces up. Loading the driver again brought all three cards
up both times.

The change and this message were written with Claude, an AI coding
assistant.

Tested-on: QCN9274 hw2.0 PCI WLAN.WBE.1.6-01243-QCAHKSWPL_SILICONZ-1

Fixes: d889913205cf ("wifi: ath12k: driver for Qualcomm Wi-Fi 7 devices")
Signed-off-by: Christopher Griffin <christophergriffin05@gmail.com>
---
 drivers/net/wireless/ath/ath12k/ce.c | 8 ++++++--
 1 file changed, 6 insertions(+), 2 deletions(-)

diff --git a/drivers/net/wireless/ath/ath12k/ce.c b/drivers/net/wireless/ath/ath12k/ce.c
index cc8ed8451a2f1..8e7d03a6a8828 100644
--- a/drivers/net/wireless/ath/ath12k/ce.c
+++ b/drivers/net/wireless/ath/ath12k/ce.c
@@ -539,8 +539,12 @@ void ath12k_ce_cleanup_pipes(struct ath12k_base *ab)
 		pipe = &ab->ce.ce_pipe[pipe_num];
 		ath12k_ce_rx_pipe_cleanup(pipe);
 
-		/* Cleanup any src CE's which have interrupts disabled */
-		ath12k_ce_poll_send_completed(ab, pipe_num);
+		/* Cleanup any src CE's which have interrupts disabled. Not
+		 * after a firmware recovery that failed: it has freed the
+		 * HAL memory, and the rings still point into it.
+		 */
+		if (ab->hal.rdp.vaddr)
+			ath12k_ce_poll_send_completed(ab, pipe_num);
 
 		/* NOTE: Should we also clean up tx buffer in all pipes? */
 	}

-- 
2.43.0

