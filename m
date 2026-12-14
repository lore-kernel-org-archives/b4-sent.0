From: Bin Luo <luob87709@gmail.com>
To: mkp@kernel.org
Cc: linux-scsi@vger.kernel.org, target-devel@vger.kernel.org, 
 linux-kernel@vger.kernel.org, stable@vger.kernel.org
Subject: [PATCH] scsi: target: core: fix use-after-free when disabling dev
 entries
Date: Mon, 14 Dec 2026 13:08:30 +0800
Message-ID: <20261214050830.386-1-luob87709@gmail.com>
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
MIME-Version: 1.0
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797224910; l=3900;
 i=luob87709@gmail.com; h=from:subject:message-id;
 bh=JRDi0hVTNIqFMQb5ROXavtIp8lr/hpwzZFXUlxtJBT8=;
 b=/ZDANPkkQbo2g6FhBwf4orDf1vnmm+QusiPiIyDzS+EvK5tTKivkPL/id5ySqHM65yN6JffdS
 WGwLr3eBEuaDmESfUrGjZVULcpcFl2vOAdGDpZ4eI/oMJeoL1Td05kR
X-Developer-Key: i=luob87709@gmail.com; a=ed25519;
 pk=qac/JyfPpjPD91IsbcZY5AvHG2LdM5meIPeVzh4kuN0=
X-Endpoint-Received: by B4 Relay for luob87709@gmail.com/default with auth_id=1739
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Bin Luo <luob87709@gmail.com>

Both core_free_device_list_for_node() and core_clear_lun_from_tpg() hold
nacl->lun_entry_mutex without rcu_read_lock() and walk
nacl->lun_entry_hlist with hlist_for_each_entry_rcu(). Inside the loop
body, core_disable_device_list_for_node() unlinks the entry with
hlist_del_rcu(), waits for PR references, schedules
call_rcu(&orig->rcu_head, target_free_dev_entry) to kfree() the entry,
and then calls core_scsi3_free_pr_reg_from_nacl() and
target_luns_data_has_changed().

Because no RCU read-side critical section is held across the outer loop,
an RCU grace period can elapse and target_free_dev_entry() can free deve
before core_disable_device_list_for_node() returns. Advancing the loop
cursor via hlist_next_rcu(&deve->link) then reads freed memory, causing
a KASAN slab-use-after-free:

  BUG: KASAN: slab-use-after-free in core_clear_lun_from_tpg+0x166/0x190
  Read of size 8 at addr ffff88800f2db510 by task test_target_tea/114
  Call Trace:
   core_clear_lun_from_tpg+0x166/0x190
   core_tpg_remove_lun+0x74/0x420
   target_fabric_port_unlink+0xee/0x1a0
   configfs_unlink+0x30d/0x6d0

  Freed by task 114:
   kfree+0x303/0x530
   rcu_core+0x68c/0x1de0

  Last potentially related work creation:
   __call_rcu_common.constprop.0+0x7b/0x270
   core_disable_device_list_for_node+0x2c6/0x3c0
   core_clear_lun_from_tpg+0x10c/0x190

Since all mutations to nacl->lun_entry_hlist are serialized by
nacl->lun_entry_mutex, use hlist_for_each_entry_safe() in both
core_free_device_list_for_node() and core_clear_lun_from_tpg() so the
next pointer is saved before calling core_disable_device_list_for_node().

Also pass lockdep_is_held(&nacl->lun_entry_mutex) to
hlist_for_each_entry_rcu() in target_nacl_find_deve(), which is called
under either rcu_read_lock() or nacl->lun_entry_mutex, and update its
stale comment accordingly.

Fixes: 29a05deebf6c ("target: Convert se_node_acl->device_list[] to RCU hlist")
Cc: stable@vger.kernel.org
Signed-off-by: Bin Luo <luob87709@gmail.com>
---
 drivers/target/target_core_device.c | 11 +++++++----
 1 file changed, 7 insertions(+), 4 deletions(-)

diff --git a/drivers/target/target_core_device.c b/drivers/target/target_core_device.c
index c5d5d6a91fee..7278f4c89a98 100644
--- a/drivers/target/target_core_device.c
+++ b/drivers/target/target_core_device.c
@@ -235,9 +235,10 @@ void core_free_device_list_for_node(
 	struct se_portal_group *tpg)
 {
 	struct se_dev_entry *deve;
+	struct hlist_node *tmp;
 
 	mutex_lock(&nacl->lun_entry_mutex);
-	hlist_for_each_entry_rcu(deve, &nacl->lun_entry_hlist, link)
+	hlist_for_each_entry_safe(deve, tmp, &nacl->lun_entry_hlist, link)
 		core_disable_device_list_for_node(deve->se_lun, deve, nacl, tpg);
 	mutex_unlock(&nacl->lun_entry_mutex);
 }
@@ -257,13 +258,14 @@ void core_update_device_list_access(
 }
 
 /*
- * Called with rcu_read_lock or nacl->device_list_lock held.
+ * Called with rcu_read_lock or nacl->lun_entry_mutex held.
  */
 struct se_dev_entry *target_nacl_find_deve(struct se_node_acl *nacl, u64 mapped_lun)
 {
 	struct se_dev_entry *deve;
 
-	hlist_for_each_entry_rcu(deve, &nacl->lun_entry_hlist, link)
+	hlist_for_each_entry_rcu(deve, &nacl->lun_entry_hlist, link,
+				 lockdep_is_held(&nacl->lun_entry_mutex))
 		if (deve->mapped_lun == mapped_lun)
 			return deve;
 
@@ -490,12 +492,13 @@ void core_clear_lun_from_tpg(struct se_lun *lun, struct se_portal_group *tpg)
 {
 	struct se_node_acl *nacl;
 	struct se_dev_entry *deve;
+	struct hlist_node *tmp;
 
 	mutex_lock(&tpg->acl_node_mutex);
 	list_for_each_entry(nacl, &tpg->acl_node_list, acl_list) {
 
 		mutex_lock(&nacl->lun_entry_mutex);
-		hlist_for_each_entry_rcu(deve, &nacl->lun_entry_hlist, link) {
+		hlist_for_each_entry_safe(deve, tmp, &nacl->lun_entry_hlist, link) {
 			if (lun != deve->se_lun)
 				continue;
 
-- 
2.43.0


