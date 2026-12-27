From: Christopher Griffin <christophergriffin05@gmail.com>
Date: Sat, 26 Dec 2026 23:23:29 -0600
Subject: [PATCH ath-next] wifi: ath12k: fix a NULL ar in set_key when a
 restart fails
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261226-b4-ath12k-set-key-null-ar-v1-1-70b1d97c5a06@gmail.com>
X-B4-Tracking: v=1; b=H4sIANCgMGsC/yWMwQ6CMBAFf4Xs2U3oSoj4K8ZDWZ+yQqppi8EQ/
 t2qx8lkZqWEaEh0rFaKeFmyRyjgdhXp4MMNbJfCJLW0TqTlvmGfBycjJ2Qe8eYwTxP7yM2h03q
 vnUI9lf4ZcbXl9z5RaThgyXT+mzT3d2j+rmnbPmFh7p+HAAAA
X-Change-ID: 20261226-b4-ath12k-set-key-null-ar-489c03c9ceca
To: Jeff Johnson <jjohnson@kernel.org>
Cc: Baochen Qiang <baochen.qiang@oss.qualcomm.com>, 
 Vasanthakumar Thiagarajan <vasanthakumar.thiagarajan@oss.qualcomm.com>, 
 Jose Ignacio Tornos Martinez <jtornosm@redhat.com>, 
 Jeff Johnson <jeff.johnson@oss.qualcomm.com>, 
 linux-wireless@vger.kernel.org, ath12k@lists.infradead.org, 
 linux-kernel@vger.kernel.org, 
 Christopher Griffin <christophergriffin05@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798349008; l=4007;
 i=christophergriffin05@gmail.com; s=20261024; h=from:subject:message-id;
 bh=jznLBl2CwVABbI81BH+FZlttQQ7L8t5I951IaYxkuOw=;
 b=rnzqcsr/mxoXenluvXfxk0eBOkYTGONJkN1RtV5AZ2cCWZBgMB2mzehkN8JR8epVMTRgu8CpB
 ZSvcf6AzL/EBSlqhZaB7loIleiMVATglMWvz15qb/hWDGmXvoC6qcRF
X-Developer-Key: i=christophergriffin05@gmail.com; a=ed25519;
 pk=oa9tkTNpiGoFWdGvpDHXLSobApmsh9BfrJRJrRJAvWA=
X-Endpoint-Received: by B4 Relay for christophergriffin05@gmail.com/20261024 with auth_id=1309
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When the firmware crashes a second time while mac80211 restarts the
hardware after the first crash, ath12k_mac_vdev_create() fails with
-ESHUTDOWN and sets arvif->ar to NULL. ath12k_mac_op_sta_state() warns
about that, skips the link and returns 0, so mac80211 goes on and
installs the keys of the stations again. For a pairwise key,
ath12k_mac_op_set_key() passes arvif->ar on without a check:

  Unable to handle kernel read from unreadable memory at virtual
  address 0000000000000000
  Workqueue: events_freezable ieee80211_restart_work [mac80211]
  pc : ath12k_mac_op_set_key+0x58/0x328 [ath12k]
  lr : drv_set_key+0x8c/0x120 [mac80211]
  Call trace:
   ath12k_mac_op_set_key
   ieee80211_iter_keys_rcu
   ieee80211_reenable_keys
   ieee80211_reconfig
   ieee80211_restart_work

The commit below replaced a lookup of ar that had this check. The path
for group keys still tests arvif->is_created.

Refuse to set a pairwise key on a link that has no ar, and skip such a
link of an MLO station. No key is lost: the restart that follows the
second crash installs it again.

Tested on an access point with an IPQ9574 and three QCN9274 (ath12k from
backports 7.2), by crashing the firmware of the 5 GHz radio again within
10 ms of the restart request, with one WPA2 client. Without this patch
the one run that got there ended in the oops above. With it, 4 of 4 such
runs went through the new check and the radio was back after the next
restart, with the client in the 3 runs where that was read. MLO stations
were not tested. On ath-next this is compile-tested only.

The change and this message were written with Claude, an AI coding
assistant.

Tested-on: QCN9274 hw2.0 PCI WLAN.WBE.1.6-01243-QCAHKSWPL_SILICONZ-1

Fixes: 25e18b9d6b4b ("wifi: ath12k: modify ath12k_mac_op_set_key() for MLO")
Signed-off-by: Christopher Griffin <christophergriffin05@gmail.com>
---
This is the oops that I mentioned below the patch "wifi: ath12k: fix a
NULL peer table lookup during firmware recovery" [1]. The two patches
do not depend on each other.

The tested modules had both of them, and the series "wifi: ath11k,
ath12k: reconnect the stations of an AP after a restart" [2], which
makes the client come back with a new key.

A second crash can also hit the restart earlier, in
ath12k_mac_op_start(). mac80211 then gives up ("Hardware became
unavailable during restart") and the radio stays down. That happened in
one more run and is not addressed here.

[1] https://lore.kernel.org/r/20261226-b4-ath12k-peer-table-recovery-v1-1-a4594ae44415@gmail.com
[2] https://lore.kernel.org/r/20261226-b4-ath-recovery-reconnect-ap-clients-v1-0-4873737b2b2b@gmail.com
---
 drivers/net/wireless/ath/ath12k/mac.c | 11 +++++++++++
 1 file changed, 11 insertions(+)

diff --git a/drivers/net/wireless/ath/ath12k/mac.c b/drivers/net/wireless/ath/ath12k/mac.c
index 429925b6270d8..e8cdadcf28423 100644
--- a/drivers/net/wireless/ath/ath12k/mac.c
+++ b/drivers/net/wireless/ath/ath12k/mac.c
@@ -6465,6 +6465,10 @@ int ath12k_mac_op_set_key(struct ieee80211_hw *hw, enum set_key_cmd cmd,
 					 */
 					continue;
 
+				/* no vdev, see below */
+				if (!arvif->ar)
+					continue;
+
 				ret = ath12k_mac_set_key(arvif->ar, cmd, arvif,
 							 arsta, key);
 				if (ret)
@@ -6479,6 +6483,13 @@ int ath12k_mac_op_set_key(struct ieee80211_hw *hw, enum set_key_cmd cmd,
 		if (WARN_ON(!arvif))
 			return -EINVAL;
 
+		/* The vdev could not be created again: the firmware crashed
+		 * once more during the restart. There is no peer to set a key
+		 * for, and the next restart sets it.
+		 */
+		if (!arvif->ar)
+			return cmd == SET_KEY ? -ENOLINK : 0;
+
 		ret = ath12k_mac_set_key(arvif->ar, cmd, arvif, arsta, key);
 		if (ret)
 			return ret;

---
base-commit: 6c17058df51333bde765894cdb421862187d8c9d
change-id: 20261226-b4-ath12k-set-key-null-ar-489c03c9ceca

Best regards,
--  
Christopher Griffin <christophergriffin05@gmail.com>

