From: Christopher Griffin <christophergriffin05@gmail.com>
Date: Sat, 26 Dec 2026 12:41:54 -0600
Subject: [PATCH ath-next] wifi: ath12k: fix a NULL peer table lookup during
 firmware recovery
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261226-b4-ath12k-peer-table-recovery-v1-1-a4594ae44415@gmail.com>
X-B4-Tracking: v=1; b=H4sIAHEKMGsC/yXMUQ6CMBCE4auQfXYTW0HUqxAf2jJI1RSyLQRCu
 LtVH/9M5tsoQjwi3YqNBLOPfgg51KEg15vwAPs2N+mjPiutK7Ylm9Qr/eIREE7GvsECN8yQldt
 Lfao61OZqS8rGKOj88vMbyj8OWBLd/0uc7BMufXna9w/M1RDniwAAAA==
X-Change-ID: 20261225-b4-ath12k-peer-table-recovery-d8735fe7a9b4
To: Jeff Johnson <jjohnson@kernel.org>
Cc: Harsh Kumar Bijlani <harsh.bijlani@oss.qualcomm.com>, 
 Baochen Qiang <baochen.qiang@oss.qualcomm.com>, 
 Vasanthakumar Thiagarajan <vasanthakumar.thiagarajan@oss.qualcomm.com>, 
 Jose Ignacio Tornos Martinez <jtornosm@redhat.com>, 
 Jeff Johnson <jeff.johnson@oss.qualcomm.com>, 
 linux-wireless@vger.kernel.org, ath12k@lists.infradead.org, 
 linux-kernel@vger.kernel.org, 
 Christopher Griffin <christophergriffin05@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798310514; l=6191;
 i=christophergriffin05@gmail.com; s=20261024; h=from:subject:message-id;
 bh=DE2aONu5piEdTsn/fSFbGqHz3DvxmH+lkLtleeSzwKI=;
 b=Dzks8YJH83Fw+7DWmDEarjE1GCoKXe/9rW/vdZ2Qa77Lj1xkIzhyBM9FSGs1aRMtPbZAf4uWh
 9DiJhjBlYDbBMirdBpcKSHI4x6cdguETQHWtABkwTxKjj4i8Bik/9zZ
X-Developer-Key: i=christophergriffin05@gmail.com; a=ed25519;
 pk=oa9tkTNpiGoFWdGvpDHXLSobApmsh9BfrJRJrRJAvWA=
X-Endpoint-Received: by B4 Relay for christophergriffin05@gmail.com/20261024 with auth_id=1309
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When the firmware of a radio crashes, ath12k_core_reconfigure_on_crash()
runs ath12k_dp_cmn_device_deinit(), which frees the address table of the
link peers and sets dp->rhead_peer_addr to NULL. ath12k_dp_setup() makes
a new table once the firmware is up again. In between, mac80211 still
has its stations, so a request for station info looks a peer up in the
NULL table:

  Unable to handle kernel read from unreadable memory at virtual
  address 0000000000000000
  Comm: hostapd
  pc : ath12k_dp_link_peer_find_by_addr+0x28/0x374 [ath12k]
  Call trace:
   ath12k_dp_link_peer_find_by_addr
   ath12k_dp_link_peer_get_sta_rate_info_stats
   ath12k_mac_op_sta_statistics
   sta_set_sinfo

An access point with a station on the crashed radio hits this with
nothing but hostapd running.

Return no peer when there is no table, as ath11k_peer_find_by_addr()
does. That alone leaves a use after free, because the table is freed
without dp_lock, which the lookups hold: take the pointer away under
dp_lock before the table is freed, and set the new one under it. For
the same reason initialize dp_lock only once, when the dp object is
allocated, and not again in every recovery.

Tested on an access point with an IPQ9574 and three QCN9274 (ath12k from
backports 7.2), with forced firmware crashes and one associated station.
Without this patch, 2 of 2 crashes ended in the oops above. With it, the
radio recovered from 7 of 7, each with about 2000 to 3000 station dumps
during the recovery. On ath-next this is compile-tested only.

The change and this message were written with Claude, an AI coding
assistant.

Tested-on: QCN9274 hw2.0 PCI WLAN.WBE.1.6-01243-QCAHKSWPL_SILICONZ-1

Fixes: a88cf5f71adf ("wifi: ath12k: Add hash table for ath12k_dp_link_peer")
Signed-off-by: Christopher Griffin <christophergriffin05@gmail.com>
---
This is separate from the "fixes to improve MLO station stability"
series, which guards other mac80211 callbacks during a recovery, and
from 70231dcd7822, which guards the destroy of the same table.

A second firmware crash during the recovery of the first one can still
oops in ath12k_mac_op_set_key(). That is another bug and not addressed
here.
---
 drivers/net/wireless/ath/ath12k/dp.c       |  3 ---
 drivers/net/wireless/ath/ath12k/dp_peer.c  | 27 +++++++++++++++++++++++----
 drivers/net/wireless/ath/ath12k/wifi7/dp.c |  6 ++++++
 3 files changed, 29 insertions(+), 7 deletions(-)

diff --git a/drivers/net/wireless/ath/ath12k/dp.c b/drivers/net/wireless/ath/ath12k/dp.c
index d49576d29da9a..2a6f900cd8284 100644
--- a/drivers/net/wireless/ath/ath12k/dp.c
+++ b/drivers/net/wireless/ath/ath12k/dp.c
@@ -1537,11 +1537,8 @@ static int ath12k_dp_setup(struct ath12k_base *ab)
 	spin_lock_init(&dp->reo_cmd_lock);
 	spin_lock_init(&dp->reo_rxq_flush_lock);
 
-	spin_lock_init(&dp->dp_lock);
 	INIT_LIST_HEAD(&dp->peers);
 
-	mutex_init(&dp->link_peer_rhash_tbl_lock);
-
 	dp->reo_cmd_cache_flush_count = 0;
 	dp->idle_link_rbm =
 			ath12k_hal_get_idle_link_rbm(&ab->hal, ab->device_id);
diff --git a/drivers/net/wireless/ath/ath12k/dp_peer.c b/drivers/net/wireless/ath/ath12k/dp_peer.c
index e945e4fc7b596..0a0f25cfbc007 100644
--- a/drivers/net/wireless/ath/ath12k/dp_peer.c
+++ b/drivers/net/wireless/ath/ath12k/dp_peer.c
@@ -64,6 +64,10 @@ ath12k_dp_link_peer_find_by_addr(struct ath12k_dp *dp, const u8 *addr)
 {
 	lockdep_assert_held(&dp->dp_lock);
 
+	/* The table is gone while the device recovers from a firmware crash */
+	if (!dp->rhead_peer_addr)
+		return NULL;
+
 	return rhashtable_lookup_fast(dp->rhead_peer_addr, addr,
 				      dp->rhash_peer_addr_param);
 }
@@ -278,7 +282,9 @@ static int ath12k_dp_link_peer_rhash_addr_tbl_init(struct ath12k_dp *dp)
 		goto err_free;
 	}
 
+	spin_lock_bh(&dp->dp_lock);
 	dp->rhead_peer_addr = rhash_addr_tbl;
+	spin_unlock_bh(&dp->dp_lock);
 
 	return 0;
 
@@ -301,14 +307,21 @@ int ath12k_dp_link_peer_rhash_tbl_init(struct ath12k_dp *dp)
 
 void ath12k_dp_link_peer_rhash_tbl_destroy(struct ath12k_dp *dp)
 {
+	struct rhashtable *rhash_addr_tbl;
+
 	guard(mutex)(&dp->link_peer_rhash_tbl_lock);
 
-	if (!dp->rhead_peer_addr)
+	/* Lookups run under dp_lock: unpublish the table before freeing it */
+	spin_lock_bh(&dp->dp_lock);
+	rhash_addr_tbl = dp->rhead_peer_addr;
+	dp->rhead_peer_addr = NULL;
+	spin_unlock_bh(&dp->dp_lock);
+
+	if (!rhash_addr_tbl)
 		return;
 
-	rhashtable_destroy(dp->rhead_peer_addr);
-	kfree(dp->rhead_peer_addr);
-	dp->rhead_peer_addr = NULL;
+	rhashtable_destroy(rhash_addr_tbl);
+	kfree(rhash_addr_tbl);
 }
 
 static int ath12k_dp_link_peer_rhash_insert(struct ath12k_dp *dp,
@@ -318,6 +331,9 @@ static int ath12k_dp_link_peer_rhash_insert(struct ath12k_dp *dp,
 
 	lockdep_assert_held(&dp->dp_lock);
 
+	if (!dp->rhead_peer_addr)
+		return -ENODEV;
+
 	tmp = rhashtable_lookup_get_insert_fast(dp->rhead_peer_addr, &peer->rhash_addr,
 						dp->rhash_peer_addr_param);
 	if (!tmp)
@@ -335,6 +351,9 @@ static int ath12k_dp_link_peer_rhash_remove(struct ath12k_dp *dp,
 
 	lockdep_assert_held(&dp->dp_lock);
 
+	if (!dp->rhead_peer_addr)
+		return 0;
+
 	ret = rhashtable_remove_fast(dp->rhead_peer_addr, &peer->rhash_addr,
 				     dp->rhash_peer_addr_param);
 	if (ret && ret != -ENOENT)
diff --git a/drivers/net/wireless/ath/ath12k/wifi7/dp.c b/drivers/net/wireless/ath/ath12k/wifi7/dp.c
index fbdcb5bf05ab5..f8a6659921547 100644
--- a/drivers/net/wireless/ath/ath12k/wifi7/dp.c
+++ b/drivers/net/wireless/ath/ath12k/wifi7/dp.c
@@ -176,6 +176,12 @@ struct ath12k_dp *ath12k_wifi7_dp_device_alloc(struct ath12k_base *ab)
 	dp->ops = &ath12k_wifi7_dp_arch_ops;
 	dp->global_peer_id_supported = false;
 
+	/* Not in ath12k_dp_setup(): that runs again in a firmware recovery,
+	 * when the locks can be in use.
+	 */
+	spin_lock_init(&dp->dp_lock);
+	mutex_init(&dp->link_peer_rhash_tbl_lock);
+
 	return dp;
 }
 

---
base-commit: 6c17058df51333bde765894cdb421862187d8c9d
change-id: 20261225-b4-ath12k-peer-table-recovery-d8735fe7a9b4

Best regards,
--  
Christopher Griffin <christophergriffin05@gmail.com>

