From: Christopher Griffin <christophergriffin05@gmail.com>
Subject: [PATCH ath-next 0/2] wifi: ath12k: two faults on a radio whose
 firmware recovery failed
Date: Thu, 10 Dec 2026 12:04:16 -0600
Message-Id: <20261210-b4-ath12k-failed-recovery-v1-0-397dbb30dd20@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAKDpGmsC/yWMywrCMBAAf6Xs2YVkq1L9Fekhj61dlVQ2sVRK/
 92ox2GYWSGzCmc4Nysoz5JlShXsroEwunRllFgZyNDRkunQ79GV0dIdBycPjqgcppn1je2B7Cm
 6tvMmQO2fyoMsv/cFaoOJlwL93+SXv3Eo3zVs2wfN5yNNhwAAAA==
X-Change-ID: 20261208-b4-ath12k-failed-recovery-35219da38b0c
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796925856; l=4354;
 i=christophergriffin05@gmail.com; s=20261024; h=from:subject:message-id;
 bh=3xUNNk/PHIWWXi1W8TPNhkpxSops1e3XfMYLuScXWYk=;
 b=ZUPyy2RWLE+5aquvMIN1RRg6pXrP6AJTj5Ey4BwvxvstNkYVKStCpC/EqzuuAQWuv/AwjgnBc
 lGPhJSgge0iDMDIsKbUwoiT96EYHJ6Fh52O2nzESLUu0eZnnglL3/dY
X-Developer-Key: i=christophergriffin05@gmail.com; a=ed25519;
 pk=oa9tkTNpiGoFWdGvpDHXLSobApmsh9BfrJRJrRJAvWA=
X-Endpoint-Received: by B4 Relay for christophergriffin05@gmail.com/20261024 with auth_id=1309
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When a firmware recovery fails, the device is left shut down:
ath12k_core_reconfigure_on_crash() has freed the DP state and the HAL
memory, and mac80211 still has the hardware and its interfaces. Two
things that follow then end in a kernel panic. Removing an interface
of that radio is one, and hostapd does that when it is stopped.
Unloading the driver is the other.

Patch 1: ath12k_mac_vdev_delete() gives a TX bank profile back, and
the profiles are freed. Patch 2: the unload stops the device a second
time, and ath12k_ce_cleanup_pipes() reaps a CE source ring through its
pointer into the freed HAL memory.

Both are as old as the driver and do not depend on "wifi: ath12k: stop
commands from mac80211 during firmware recovery" [1]. They were found
with it: patch 4 of that series keeps a radio alive after a failed
recovery, and these two are what came next.

Found and tested on an Arista C-460 (IPQ9574, three single-MAC QCN9274
hw2.0 cards), running OpenWrt with Linux 6.18 and ath12k from
backports 7.2 with patches 2 to 4 of [1], where the same two changes
run. On ath-next the series applies with line offsets and is
compile-tested only (x86_64, W=1).

A recovery that fails can be had on purpose there: force a crash
("echo assert > simulate_fw_crash") with an AP up on the card and
start an unpaced loop of beacon updates on its BSSes one second later.
Without patch 1 of [1] a command reaches the new firmware before its
ready event, and the recovery fails with "failed to receive wmi
unified ready event: -110". That happened five times of five.

Tests:

- Patches 2 to 4 of [1] only: hostapd removed its interfaces after two
  cards had failed their recoveries, and the kernel panicked as shown
  in patch 1.
- With patch 1: the removal, 39 s after a failed recovery, went
  through. The log had "failed to setup filter for monitor buf -108"
  and "failed to clear rx_filter for monitor status ring: (-108)" from
  the card and nothing else. Bringing the interfaces up again gave the
  other card its BSSes back and "fail to start mac operations in pdev
  idx 0 ret -108" for the dead one. Unloading the driver then
  panicked as shown in patch 2.
- With both patches, two rounds on one card. Its recovery failed; 77 s
  later hostapd's interfaces were removed and the driver was unloaded
  and loaded again. Its recovery failed again; 85 s later the driver
  was unloaded with the interfaces up, which took 3.7 s, and loaded
  again. No fault in either round. From the dead card the unloads
  logged the two monitor lines above and nothing else, and after each
  reload all three cards were up, the failed one included.

Not touched here:

- The radio stays down until the driver is loaded again, and mac80211
  is not told. Its interfaces can be removed, and bringing them up
  fails with -ESHUTDOWN.
- The unload runs the rest of ath12k_core_stop() for such a device
  too, and ath12k_pci_remove() calls ath12k_hal_srng_deinit() for it
  once more. Its frees are guarded, but lockdep_unregister_key() is
  then called for keys that are not registered, which lockdep warns
  about. The test kernel has neither lockdep nor KASAN.
- ath12k_dp_deinit_bank_profiles() frees the profiles without
  tx_bank_lock. An interface that is removed while a recovery is under
  way, between ath12k_dp_cmn_device_deinit() and
  ath12k_dp_cmn_device_init(), finds NULL with patch 1 unless it comes
  in the very moment of the free. Not seen.
- ath11k has the same code in both places
  (ath11k_core_reconfigure_on_crash() frees the HAL memory in its
  error path, ath11k_ce_cleanup_pipes() reaps the source rings). Not
  tested, not changed.

[1] https://lore.kernel.org/linux-wireless/20261210-b4-ath12k-recovery-ce-rings-v1-0-013c29fd2719@gmail.com/

---
Christopher Griffin (2):
      wifi: ath12k: do not put a bank profile after a failed recovery
      wifi: ath12k: do not reap the CE rings after a failed recovery

 drivers/net/wireless/ath/ath12k/ce.c | 8 ++++++--
 drivers/net/wireless/ath/ath12k/dp.c | 6 +++++-
 2 files changed, 11 insertions(+), 3 deletions(-)
---
base-commit: 3a63af4482e09a10b0084e6b0d974f3767247e61
change-id: 20261208-b4-ath12k-failed-recovery-35219da38b0c

Best regards,
--  
Christopher Griffin <christophergriffin05@gmail.com>

