From: Bin Luo <luob87709@gmail.com>
To: Alasdair Kergon <agk@redhat.com>, Mike Snitzer <snitzer@kernel.org>, 
 Mikulas Patocka <mpatocka@redhat.com>, 
 Benjamin Marzinski <bmarzins@redhat.com>
Cc: dm-devel@lists.linux.dev, linux-kernel@vger.kernel.org, 
 stable@vger.kernel.org
Subject: [PATCH] dm snapshot: pin merging snapshot across snapshot_resume()
Date: Tue, 22 Dec 2026 10:34:01 +0800
Message-ID: <20261222023401.412-1-luob87709@gmail.com>
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
MIME-Version: 1.0
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797906841; l=4640;
 i=luob87709@gmail.com; h=from:subject:message-id;
 bh=gS5nm+VK3jU+gPZk9Rkl7c1lXZVCMUS3s4UVl813LR8=;
 b=gZmH1WHF1u8n2SkJ0nk3M2nAdTNLvTMPybYgyzTJV/5yXp9S/HSLxQCpQaL5h5zz01giC1U8S
 yQSC6BFLG99Bpa5RKcJFn4hDjCTHONIOjTOY06fdM5lr/jYzOrb5egU
X-Developer-Key: i=luob87709@gmail.com; a=ed25519;
 pk=qac/JyfPpjPD91IsbcZY5AvHG2LdM5meIPeVzh4kuN0=
X-Endpoint-Received: by B4 Relay for luob87709@gmail.com/default with auth_id=1739
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Bin Luo <luob87709@gmail.com>

In snapshot_resume(), when no snapshot-origin target is registered for the
origin device, __find_snapshots_sharing_cow() is called under
down_read(&_origins_lock) to look up a merging snapshot (snap_merging).
snapshot_resume() then calls dm_hold(origin_md) and releases _origins_lock
before calling dm_internal_suspend_fast(origin_md) and dereferencing
snap_merging (testing RUNNING_MERGE, and potentially calling stop_merge()
and start_merge()).

However, dm_hold(origin_md) only pins struct mapped_device and does not
prevent a concurrent table teardown (such as DM_TABLE_CLEAR destroying an
inactive snapshot-merge table, DM_TABLE_LOAD + DM_DEV_SUSPEND swapping out
an active snapshot-merge table, or a failing snapshot_ctr() unwinding via
unregister_snapshot()) from running snapshot_dtr() / unregister_snapshot()
and freeing snap_merging while snapshot_resume() still holds a raw pointer
to it.

This triggers a slab-use-after-free in snapshot_resume():

  BUG: KASAN: slab-use-after-free in snapshot_resume+0x2a4/0x1230
  Read of size 8 at addr ffff888010008b60 by task dmsnap_qa_test/104
  ...
  Allocated by task 103:
   snapshot_ctr+...
   dm_table_add_target+...
   table_load+...
  Freed by task 103:
   kfree+...
   snapshot_dtr+...
   dm_table_destroy+...
   table_clear+...

Pin snap_merging with a per-snapshot reference count (resume_users) while
still holding _origins_lock in snapshot_resume(), and drop that reference
after dm_internal_resume_fast(origin_md) completes (and before
dm_put(origin_md)). In unregister_snapshot(), after removing the snapshot
from the origin list and releasing _origins_lock, drop the initial
reference and wait on resume_done until all active snapshot_resume()
callers have finished using the snapshot.

Also clear snap_merging whenever origin_md is cleared (self-resume or
dm_hold() failure) so the reference count is only taken when origin_md is
held.

Fixes: 09ee96b21456 ("dm snapshot: suspend merging snapshot when doing exception handover")
Cc: stable@vger.kernel.org
Signed-off-by: Bin Luo <luob87709@gmail.com>
---
 drivers/md/dm-snap.c | 26 ++++++++++++++++++++++++--
 1 file changed, 24 insertions(+), 2 deletions(-)

diff --git a/drivers/md/dm-snap.c b/drivers/md/dm-snap.c
index 000000000000..111111111111 100644
--- a/drivers/md/dm-snap.c
+++ b/drivers/md/dm-snap.c
@@ -6,6 +6,7 @@
  */
 
 #include <linux/blkdev.h>
+#include <linux/completion.h>
 #include <linux/device-mapper.h>
 #include <linux/delay.h>
 #include <linux/fs.h>
@@ -15,6 +16,7 @@
 #include <linux/list_bl.h>
 #include <linux/mempool.h>
 #include <linux/module.h>
+#include <linux/refcount.h>
 #include <linux/slab.h>
 #include <linux/vmalloc.h>
 #include <linux/log2.h>
@@ -80,6 +82,13 @@ struct dm_snapshot {
 
 	atomic_t pending_exceptions_count;
 
+	/*
+	 * Pin snapshot against teardown while snapshot_resume() operates
+	 * on a merging snapshot outside _origins_lock.
+	 */
+	refcount_t resume_users;
+	struct completion resume_done;
+
 	spinlock_t pe_allocation_lock;
 
 	/* Protected by "pe_allocation_lock" */
@@ -619,6 +628,9 @@ static void unregister_snapshot(struct dm_snapshot *s)
 	}
 
 	up_write(&_origins_lock);
+
+	if (!refcount_dec_and_test(&s->resume_users))
+		wait_for_completion(&s->resume_done);
 }
 
 /*
@@ -1316,6 +1328,8 @@ static int snapshot_ctr(struct dm_target *ti, unsigned int argc, char **argv)
 	s->snapshot_overflowed = 0;
 	s->active = 0;
 	atomic_set(&s->pending_exceptions_count, 0);
+	refcount_set(&s->resume_users, 1);
+	init_completion(&s->resume_done);
 	spin_lock_init(&s->pe_allocation_lock);
 	s->exception_start_sequence = 0;
 	s->exception_complete_sequence = 0;
@@ -2248,11 +2262,17 @@ static void snapshot_resume(struct dm_target *ti)
 		if (snap_merging)
 			origin_md = dm_table_get_md(snap_merging->ti->table);
 	}
-	if (origin_md == dm_table_get_md(ti->table))
+	if (origin_md == dm_table_get_md(ti->table)) {
 		origin_md = NULL;
+		snap_merging = NULL;
+	}
 	if (origin_md) {
-		if (dm_hold(origin_md))
+		if (dm_hold(origin_md)) {
 			origin_md = NULL;
+			snap_merging = NULL;
+		} else if (snap_merging) {
+			refcount_inc(&snap_merging->resume_users);
+		}
 	}
 
 	up_read(&_origins_lock);
@@ -2282,6 +2302,8 @@ static void snapshot_resume(struct dm_target *ti)
 		if (must_restart_merging)
 			start_merge(snap_merging);
 		dm_internal_resume_fast(origin_md);
+		if (snap_merging && refcount_dec_and_test(&snap_merging->resume_users))
+			complete(&snap_merging->resume_done);
 		dm_put(origin_md);
 	}
 
-- 
2.43.0

