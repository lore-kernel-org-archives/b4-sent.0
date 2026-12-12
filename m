From: Pavee Zheng <pavee.zheng@gmail.com>
Date: Sat, 12 Dec 2026 23:08:06 +0800
Subject: [PATCH] writeback: pin bdi in inode_switch_wbs_work_fn() for root
 wb
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261212-writeback-pin-bdi-root-wb-v1-1-7d677ac2f421@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMywrCMBBG4Vcps3agE2/gq4iLJv2jo5CUSbRC6
 bsbdfktzlmowBSFTt1ChpcWzalBNh2F25CuYB2byfXuIE4cz6YVfggPnjSxH5Ut58qzZ9lBcIz
 Yx21PrZ8MUd+/9/nyd3n6O0L9DmldP5jl+XV9AAAA
X-Change-ID: 20261212-writeback-pin-bdi-root-wb-14e1e7fe5f30
To: Alexander Viro <viro@zeniv.linux.org.uk>, 
 Christian Brauner <brauner@kernel.org>, Jan Kara <jack@suse.cz>, 
 Tejun Heo <tj@kernel.org>
Cc: Baokun Li <libaokun@linux.alibaba.com>, 
 Liz Fong-Jones <lizf@honeycomb.io>, linux-fsdevel@vger.kernel.org, 
 cgroups@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Pavee Zheng <pavee.zheng@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797088087; l=5362;
 i=pavee.zheng@gmail.com; s=20261203; h=from:subject:message-id;
 bh=65BjsXJhvbMPg8YUGA7vZLBktOydTETNz66t48b+aIM=;
 b=YVCrVmTtIeaOk0yKq8n1pmnYBdsNfv0YmJM88d7UOh07j0UXl2DDQnRCtkhBmoVTyKeWGtLv/
 7x+K4/MoaxKD5HQnGozb+fO31Nyb492kmJrSN1IlRytUxNRGWBepfVI
X-Developer-Key: i=pavee.zheng@gmail.com; a=ed25519;
 pk=tKWX/JHvHgKJscWsVefc3+t39eSysVDI8/ZkQl1Rlyo=
X-Endpoint-Received: by B4 Relay for pavee.zheng@gmail.com/20261203 with auth_id=1729
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Commit 31c1d19ead2c ("writeback: use a per-sb counter to drain inode wb
switches at umount") replaced flush_workqueue(isw_wq) in
cgroup_writeback_umount() with a per-sb counter drained via
cgroup_writeback_unpin(sb).  However, process_inode_switch_wbs() calls
cgroup_writeback_unpin(sb) before calling wb_put(new_wb), and
inode_switch_wbs_work_fn() subsequently calls wb_put(new_wb).

For non-root cgwbs, inode_switch_wbs_work_fn() grabs a percpu_ref on
new_wb via wb_get(new_wb), which pins new_wb->bdi until
cgwb_release_workfn() drops it.  For the root writeback (&bdi->wb),
wb->refcnt is unused, so wb_get() and wb_put() do not keep bdi alive
(while wb_put() still dereferences wb->bdi).  Once
cgroup_writeback_unpin(sb) wakes umount, generic_shutdown_super() can
unregister and free bdi via bdi_put(sb->s_bdi) -> release_bdi() ->
kfree(bdi) before process_inode_switch_wbs() and
inode_switch_wbs_work_fn() finish accessing &bdi->wb:

  BUG: KASAN: slab-use-after-free in inode_switch_wbs_work_fn+0xf9c/0x1330
  Read of size 8 at addr ffff00000c632068 by task kworker/0:2/67
  Workqueue: inode_switch_wbs inode_switch_wbs_work_fn
  Call trace:
   __asan_load8
   inode_switch_wbs_work_fn
   process_one_work
  Freed by task 93:
   kfree
   release_bdi
   bdi_put
   generic_shutdown_super
   kill_anon_super
   btrfs_kill_super

In inode_switch_wbs_work_fn(), when new_wb is &bdi->wb and list is
non-empty (at which point every queued isw still holds
cgroup_writeback_pin(sb) and pinned inodes referencing a non-root
old_wb, keeping bdi alive), pin bdi directly with bdi_get() instead of
wb_get(), and drop it with bdi_put() after processing all items.

Fixes: 31c1d19ead2c ("writeback: use a per-sb counter to drain inode wb switches at umount")
Cc: stable@vger.kernel.org
Signed-off-by: Pavee Zheng <pavee.zheng@gmail.com>
---
This issue was investigated and the patch drafted with the assistance of
an AI coding assistant, and the change has been reviewed and verified by
the submitter.

Notes for vfs-7.5.writeback merge:
- This patch is based on vfs.fixes (0ca54c94c5b1) so it applies cleanly
  to v7.4 and stable backports (v7.2+).  When merging with commit
  55b4a5cc4655 ("writeback: switch a replaced cgwb's inodes to its
  successor") in vfs-7.5.writeback, cgwb_kick_replaced(new_wb) belongs
  in the non-root `else` branch alongside wb_put(new_wb), as &bdi->wb
  leaves wb->refcnt and wb->replaced_work uninitialized.

Testing:
- Built arm64 kernel with CONFIG_KASAN=y, CONFIG_PROVE_LOCKING=y,
  CONFIG_DEBUG_ATOMIC_SLEEP=y, CONFIG_CGROUP_WRITEBACK=y, and
  CONFIG_BTRFS_FS=y (plus W=1 builds of fs/fs-writeback.o with
  CONFIG_CGROUP_WRITEBACK=y and =n) and booted under QEMU (4 vCPUs).
- Unpatched (vfs/vfs.git vfs.fixes 0ca54c94c5b1): writing and syncing
  files on a btrfs loop mount inside non-root cgroups and then
  offlining those cgroups caused cleanup_offline_cgwb() to queue
  attached inodes back to the root wb while racing umount(); widening
  the post-unpin window before wb_put(new_wb) in
  process_inode_switch_wbs() with a temporary debug delay reproduced
  the KASAN slab-use-after-free in inode_switch_wbs_work_fn() after
  release_bdi() freed bdi.
- Patched: 20/20 iterations with the same temporary delay and 20/20
  iterations on the clean patched kernel passed with zero KASAN or
  lockdep warnings (tainted=0), along with a remount data-integrity
  check.
- Scope note: runtime testing was performed on arm64 QEMU only; x86_64
  runtime testing and xfstests were not run.
---
 fs/fs-writeback.c | 19 ++++++++++++++++---
 1 file changed, 16 insertions(+), 3 deletions(-)

diff --git a/fs/fs-writeback.c b/fs/fs-writeback.c
index 15260cf2a29b..af2e2bf3e0d3 100644
--- a/fs/fs-writeback.c
+++ b/fs/fs-writeback.c
@@ -593,7 +593,9 @@ void inode_switch_wbs_work_fn(struct work_struct *work)
 	struct bdi_writeback *new_wb = container_of(work, struct bdi_writeback,
 						    switch_work);
 	struct inode_switch_wbs_context *isw, *next_isw;
+	struct backing_dev_info *bdi;
 	struct llist_node *list;
+	bool is_root;
 
 	list = llist_del_all(&new_wb->switch_wbs_ctxs);
 	/*
@@ -603,11 +605,18 @@ void inode_switch_wbs_work_fn(struct work_struct *work)
 	if (WARN_ON_ONCE(!list))
 		return;
 
+	bdi = new_wb->bdi;
+	is_root = (new_wb == &bdi->wb);
+
 	/*
 	 * Grab our reference to wb so that it cannot get freed under us
-	 * after we process all the isw items.
+	 * after we process all the isw items.  For the root wb, wb_get()
+	 * is a no-op, so pin its parent bdi directly instead.
 	 */
-	wb_get(new_wb);
+	if (is_root)
+		bdi_get(bdi);
+	else
+		wb_get(new_wb);
 	/*
 	 * In addition to synchronizing among switchers, I_WB_SWITCH
 	 * tells the RCU protected stat update paths to grab the i_page
@@ -619,7 +628,11 @@ void inode_switch_wbs_work_fn(struct work_struct *work)
 
 	llist_for_each_entry_safe(isw, next_isw, list, list)
 		process_inode_switch_wbs(new_wb, isw);
-	wb_put(new_wb);
+
+	if (is_root)
+		bdi_put(bdi);
+	else
+		wb_put(new_wb);
 }
 
 static bool inode_prepare_wbs_switch(struct inode *inode,

---
base-commit: 0ca54c94c5b1c4280fe344ac848faec1e425f095
change-id: 20261212-writeback-pin-bdi-root-wb-14e1e7fe5f30

Best regards,
--  
Pavee Zheng <pavee.zheng@gmail.com>

