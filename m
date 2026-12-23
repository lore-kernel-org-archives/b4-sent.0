From: Xiubo Li <xiubo.li@clyso.com>
Date: Wed, 23 Dec 2026 09:55:41 +0100
Subject: [PATCH v3 2/2] ceph: don't wait forever for undrainable dirty refs
 in vmtruncate
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261223-b4-ceph-fix-null-oldest-snapc-new-v3-2-40b4e2512a43@clyso.com>
References: <20261223-b4-ceph-fix-null-oldest-snapc-new-v3-0-40b4e2512a43@clyso.com>
In-Reply-To: <20261223-b4-ceph-fix-null-oldest-snapc-new-v3-0-40b4e2512a43@clyso.com>
To: Ilya Dryomov <idryomov@gmail.com>, Alex Markuze <amarkuze@redhat.com>, 
 Viacheslav Dubeyko <slava@dubeyko.com>, Sage Weil <sage@newdream.net>
Cc: ceph-devel@vger.kernel.org, linux-kernel@vger.kernel.org, 
 stable@vger.kernel.org, Xiubo Li <xiubo.li@clyso.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798016148; l=4661;
 i=xiubo.li@clyso.com; s=20260625; h=from:subject:message-id;
 bh=Mghd57X0oOnymv7B2fXdn69laqRkrGRBxqydAEzMmic=;
 b=gCMkBEp46ywyuHDyl4zfqw9XFe9NPDq3OzOcCV+5EkylER/JRgcTKZpQwT7g74bkGb61aPw2A
 hiVJGOP/AoLDbSaHPF8Yunl3ZMRsS4FiOgN2f1NXIsiqADvbfymciia
X-Developer-Key: i=xiubo.li@clyso.com; a=ed25519;
 pk=V3NGr0AgAopiUhaLY51ipBkLN5LlcLhjOEfLEq1RoZ8=
X-Endpoint-Received: by B4 Relay for xiubo.li@clyso.com/20260625 with auth_id=840
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When a session is lost, ceph_purge_inode_cap() removes all cap_snaps
of the inode, but the dirty folios referencing their snap contexts
survive in the page cache.  Their refs are left in i_wrbuffer_ref
while no cap_snap owns them, so i_wrbuffer_ref_head stays below
i_wrbuffer_ref forever, and the flush in __ceph_do_pending_vmtruncate()
can never drain them: ceph_writepages_start() writes back only the
folios of the oldest context with dirty data, which is never theirs,
and with no cap_snap and no head refs left get_oldest_context()
returns NULL and it bails out with -ENODATA without writing anything.
The retry loop then spins forever while holding i_truncate_mutex,
starving concurrent truncates and unlinks on the same inode.

Keep flushing while any cap_snap still has dirty pages, so that the
snapped data reaches the OSDs before the page cache is truncated, and
skip the flush only once none has: then only orphaned refs are left,
whose cap_snaps are gone and which no flush can write back.
truncate_pagecache() below discards those of the orphaned folios
beyond the new size and drops their refs, which
ceph_put_wrbuffer_cap_refs() tolerates for a missing cap_snap.  The
ones below the new size stay orphaned; this patch only stops the
truncate from waiting for them forever.

Tested on a KASAN kernel against a vstart cluster (1 active and 2
standby MDS), with test-only injection that holds back cap_snap
writeback until released and runs a vmtruncate to 0 on the inode.  A
client eviction (without blocklisting) left 4 orphaned refs, and a
newer snapshot s2 had a cap_snap with 4 dirty pages.  The writeback was
then released and the 4 pages were read back from .snap/s2:

  kernel       vmtruncate                        .snap/s2 bytes
  base         keeps looping after s2 drained    16384/16384
  this patch   waits for s2, then skips the 4    16384/16384
               orphaned refs and returns

Skipping as soon as the refs exceed the cap_snaps' dirty pages, as an
earlier version of this patch did, returns at once and drops all 8
folios: 0/16384 bytes of s2 survive.  With a dirty cap_snap and no
orphaned refs, every variant waits for the flush and keeps the data.

Fixes: a6d37ccdd240 ("ceph: remove the capsnaps when removing caps")
Cc: stable@vger.kernel.org
Signed-off-by: Xiubo Li <xiubo.li@clyso.com>
---
 fs/ceph/inode.c | 41 +++++++++++++++++++++++++++++++++++------
 1 file changed, 35 insertions(+), 6 deletions(-)

diff --git a/fs/ceph/inode.c b/fs/ceph/inode.c
index ab5d556dc3f8..acfcae30c0be 100644
--- a/fs/ceph/inode.c
+++ b/fs/ceph/inode.c
@@ -2441,12 +2441,41 @@ void __ceph_do_pending_vmtruncate(struct inode *inode)
 	 * possibly truncate them.. so write AND block!
 	 */
 	if (ci->i_wrbuffer_ref_head < ci->i_wrbuffer_ref) {
-		spin_unlock(&ci->i_ceph_lock);
-		doutc(cl, "%p %llx.%llx flushing snaps first\n", inode,
-		      ceph_vinop(inode));
-		filemap_write_and_wait_range(&inode->i_data, 0,
-					     inode->i_sb->s_maxbytes);
-		goto retry;
+		struct ceph_cap_snap *capsnap;
+		int snap_dirty = 0;
+
+		list_for_each_entry(capsnap, &ci->i_cap_snaps, ci_item)
+			snap_dirty += capsnap->dirty_pages;
+
+		/*
+		 * i_wrbuffer_ref - i_wrbuffer_ref_head should equal
+		 * the sum of capsnap->dirty_pages.  A session loss
+		 * removes all cap_snaps (ceph_purge_inode_cap()) while
+		 * the dirty folios referencing their contexts survive
+		 * in the page cache, leaving orphaned refs that no
+		 * flush can drain: ceph_writepages_start() writes back
+		 * only the folios of the oldest context with dirty data,
+		 * which is never theirs.  While a cap_snap still has
+		 * dirty pages, flush and wait for them: its data must
+		 * reach the OSDs before the page cache is truncated.
+		 * Once none has, only orphaned refs are left and waiting
+		 * would spin forever while holding i_truncate_mutex, so
+		 * go on: truncate_pagecache() below discards those of
+		 * the folios beyond the new size and drops their refs,
+		 * which ceph_put_wrbuffer_cap_refs() tolerates for the
+		 * missing cap_snap.  Those below it stay orphaned.
+		 */
+		if (snap_dirty) {
+			spin_unlock(&ci->i_ceph_lock);
+			doutc(cl, "%p %llx.%llx flushing snaps first\n", inode,
+			      ceph_vinop(inode));
+			filemap_write_and_wait_range(&inode->i_data, 0,
+						     inode->i_sb->s_maxbytes);
+			goto retry;
+		}
+		doutc(cl, "%p %llx.%llx %d orphaned dirty refs\n", inode,
+		      ceph_vinop(inode),
+		      ci->i_wrbuffer_ref - ci->i_wrbuffer_ref_head);
 	}
 
 	/* there should be no reader or writer */

-- 
2.53.0

