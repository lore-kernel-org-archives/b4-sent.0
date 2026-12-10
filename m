From: Christopher Griffin <christophergriffin05@gmail.com>
Date: Thu, 10 Dec 2026 12:04:08 -0600
Subject: [PATCH ath-next 4/4] wifi: ath12k: check the firmware state again
 after waiting for a reset
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261210-b4-ath12k-recovery-ce-rings-v1-4-013c29fd2719@gmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796925844; l=3248;
 i=christophergriffin05@gmail.com; s=20261024; h=from:subject:message-id;
 bh=rugxT9ryFxlKRgrsBqT7x3/NyYXPq6/ixtoF7LaCIDM=;
 b=MbIIKMlunlRilz8lJnQKBsXjF/+M3ael3qjlQzdvkrYdFbx4lj6gvInb5J2e+qXpuVwJ1Ramb
 AFQKNpoiRaoBWr5M3XHIZe1TOGZe24r4WIVywnDrb4+h101VaPObiPb
X-Developer-Key: i=christophergriffin05@gmail.com; a=ed25519;
 pk=oa9tkTNpiGoFWdGvpDHXLSobApmsh9BfrJRJrRJAvWA=
X-Endpoint-Received: by B4 Relay for christophergriffin05@gmail.com/20261024 with auth_id=1309
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

ath12k_core_reset() does nothing unless
ATH12K_FLAG_QMI_FW_READY_COMPLETE is set. If another reset is still in
progress, it then waits up to 20 seconds for that one to complete and
goes on with its own reset when it does not.

The recovery it waits for can fail in that time. When
ath12k_core_qmi_firmware_ready() returns an error to
ath12k_core_reconfigure_on_crash(), ath12k_qmi_firmware_stop() has
cleared the flag and ath12k_hal_srng_deinit() frees the HAL memory.
The waiting worker runs into its timeout, resets the device and powers
it up. The FW_READY event that follows finds the flag clear and takes
the path of a first start, which calls
ath12k_core_qmi_firmware_ready() without ath12k_hal_srng_init(), and
ath12k_hal_srng_setup() reads hal->srng_config, which is NULL (fault
address 0x104):

 pc : ath12k_wifi7_hal_srng_get_ring_id+0x10/0x80 [ath12k_wifi7]
 lr : ath12k_hal_srng_setup+0x5c/0x28c [ath12k]
 Call trace:
  ath12k_wifi7_hal_srng_get_ring_id+0x10/0x80 [ath12k_wifi7] (P)
  ath12k_ce_init_pipes+0x5c/0x1b8 [ath12k]
  ath12k_core_qmi_firmware_ready+0x50/0x784 [ath12k]
  ath12k_qmi_driver_event_work+0x26c/0x2b8 [ath12k]
  process_one_work+0x170/0x300
 Kernel panic - not syncing: Oops: Fatal exception

Seen on QCN9274 each time the firmware crashed again while
ath12k_core_start() was bringing it up after a crash: the second crash
queues the second reset worker while the flag is still set, and the
recovery fails a few seconds into its wait. Once the same sequence
ended in ath12k_ce_send() instead, on the stale ring pointer of the
first patch: a beacon update came between the FW_READY event and
ath12k_ce_init_pipes().

Test the flag again after the wait and leave the device alone when it
is clear, as the function does for a reset that is queued later. The
radio stays down, like after any other failed recovery.

The change and this message were written with Claude, an AI coding
assistant.

Tested-on: QCN9274 hw2.0 PCI WLAN.WBE.1.6-01243-QCAHKSWPL_SILICONZ-1

Fixes: d889913205cf ("wifi: ath12k: driver for Qualcomm Wi-Fi 7 devices")
Signed-off-by: Christopher Griffin <christophergriffin05@gmail.com>
---
 drivers/net/wireless/ath/ath12k/core.c | 11 +++++++++++
 1 file changed, 11 insertions(+)

diff --git a/drivers/net/wireless/ath/ath12k/core.c b/drivers/net/wireless/ath/ath12k/core.c
index e4f78a8edf5a0..f74222a03ace3 100644
--- a/drivers/net/wireless/ath/ath12k/core.c
+++ b/drivers/net/wireless/ath/ath12k/core.c
@@ -1829,6 +1829,17 @@ static void ath12k_core_reset(struct work_struct *work)
 			return;
 		}
 
+		/* The recovery this worker waited for may have failed in the
+		 * meantime. Then it has shut the firmware down and freed the
+		 * HAL memory, and the device cannot be reset from that state.
+		 */
+		if (!test_bit(ATH12K_FLAG_QMI_FW_READY_COMPLETE, &ab->dev_flags)) {
+			ath12k_warn(ab, "ignore reset dev flags 0x%lx\n",
+				    ab->dev_flags);
+			atomic_dec(&ab->reset_count);
+			return;
+		}
+
 		ab->reset_fail_timeout = jiffies + ATH12K_RESET_FAIL_TIMEOUT_HZ;
 		/* Record the continuous recovery fail count when recovery failed*/
 		fail_cont_count = atomic_inc_return(&ab->fail_cont_count);

-- 
2.43.0

