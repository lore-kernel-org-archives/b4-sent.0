From: Ernest Borowski <ernest.borowski.git@proton.me>
Date: Tue, 22 Dec 2026 01:26:11 +0100
Subject: [PATCH v13 22/22] ntfs: release delalloc reservations of a punched
 or collapsed range
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261222-b4-ntfs-delalloc-fixes-v13-22-6c1c5ef47a43@proton.me>
References: <20261222-b4-ntfs-delalloc-fixes-v13-0-6c1c5ef47a43@proton.me>
In-Reply-To: <20261222-b4-ntfs-delalloc-fixes-v13-0-6c1c5ef47a43@proton.me>
To: Namjae Jeon <linkinjeon@kernel.org>, Hyunchul Lee <hyc.lee@gmail.com>, 
 Baolin Liu <liubaolin12138@163.com>
Cc: Christian Brauner <brauner@kernel.org>, Christoph Hellwig <hch@lst.de>, 
 "Darrick J. Wong" <djwong@kernel.org>, ntfs@lists.linux.dev, 
 linux-fsdevel@vger.kernel.org, linux-xfs@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Zhan Xusheng <zhanxusheng1024@gmail.com>, 
 stable@vger.kernel.org, Ernest Borowski <ernest.borowski.git@proton.me>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=4921;
 i=ernest.borowski.git@proton.me; s=default; h=from:subject:message-id;
 bh=aF9ijncQgg105VTKwVAn8Zm8cNeiJ23SVaXz5sIS5rQ=;
 b=owGbwMvMwCVWzJ65uCpJ5D/jabUkhmzNwxPn5t7cuene/h9nWW4ej7TUP3Q9qWH67uCqpT7l1
 qtq7v0N7ShlYRDjYpAVU2Tp+H8jxCfk26dlcVp9MHNYmUCGMHBxCsBEDOcx/HdQd+327eULsbxT
 XSn942fs41mtwmGHmG4vCGnnnfC2vY6R4XLs8dqFsqqvP2toijwW/ioR1sbQF5W2iFGl17m64GY
 kKwA=
X-Developer-Key: i=ernest.borowski.git@proton.me; a=openpgp;
 fpr=88FFD8544C54F6F2A65E2A8E730769A37A6214FF
X-Endpoint-Received: by B4 Relay for ernest.borowski.git@proton.me/default with auth_id=1589
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When writeback fails to allocate a cluster, iomap leaves its folios
clean, while the cluster stays delalloc and keeps its reservation.
A hole punch or a collapse of the range then takes the delalloc run out
of the runlist. Only runs with clusters on disk are freed, so the
reservation is lost, and the volume has less free space until it is
unmounted.

Reproducer: write 32 KiB into a hole and fsync() with an injected
allocation failure. After the fsync() has failed, punch or collapse
the range and unlink the file. With 4 KiB clusters, three clusters were
lost.

Release the reservation of the delalloc runs that are taken out, as
truncate and eviction do.

Fixes: 495e90fa3348 ("ntfs: update attrib operations")
Cc: stable@vger.kernel.org
Signed-off-by: Ernest Borowski <ernest.borowski.git@proton.me>
---
 fs/ntfs/attrib.c | 35 ++++++++++++++++++-----------------
 1 file changed, 18 insertions(+), 17 deletions(-)

diff --git a/fs/ntfs/attrib.c b/fs/ntfs/attrib.c
index 26429b690ff..d670b365720 100644
--- a/fs/ntfs/attrib.c
+++ b/fs/ntfs/attrib.c
@@ -4477,24 +4477,27 @@ static int ntfs_attr_make_resident(struct ntfs_inode *ni, struct ntfs_attr_searc
 }
 
 /*
- * ntfs_release_delalloc_from - give back the reservation of delalloc runs
- * @ni:		non-resident ntfs attribute whose runlist is about to be truncated
- * @start_vcn:	first vcn that is cut off
+ * ntfs_release_delalloc_runs - give back the reservation of delalloc runs
+ * @ni:		non-resident ntfs attribute the runs belong to
+ * @rl:		runlist of @ni, or the runs that were taken out of it
+ * @start_vcn:	first vcn of @rl that goes away
  *
  * Delayed allocation reserves vol->dirty_clusters for every LCN_DELALLOC
  * cluster when the buffered write is done and only gives it back when
- * writeback allocates the clusters.  Runs cut off by a truncate, or left in
- * the runlist of an inode that is evicted, never reach writeback (their dirty
- * folios are dropped from the page cache), so their reservation has to be
- * released here or it is lost until unmount.
+ * writeback allocates the clusters.  Runs that a truncate, a hole punch or a
+ * collapse takes out, or that are left in the runlist of an inode that is
+ * evicted, never reach writeback (their dirty folios are dropped from the page
+ * cache), so their reservation has to be released here or it is lost until
+ * unmount.
  *
  * The runlist must be locked for writing, except at eviction (see
  * ntfs_release_delalloc_evicted()).  It need not be mapped completely:
  * delalloc runs only exist in fragments of the runlist that are mapped.
  */
-static void __ntfs_release_delalloc_from(struct ntfs_inode *ni, s64 start_vcn)
+static void ntfs_release_delalloc_runs(struct ntfs_inode *ni,
+				       const struct runlist_element *rl,
+				       s64 start_vcn)
 {
-	struct runlist_element *rl = ni->runlist.rl;
 	s64 nr = 0;
 
 	for (; rl && rl->length; rl++) {
@@ -4508,12 +4511,6 @@ static void __ntfs_release_delalloc_from(struct ntfs_inode *ni, s64 start_vcn)
 	ni->i_dealloc_clusters -= min_t(s64, nr, ni->i_dealloc_clusters);
 }
 
-static void ntfs_release_delalloc_from(struct ntfs_inode *ni, s64 start_vcn)
-{
-	lockdep_assert_held_write(&ni->runlist.lock);
-	__ntfs_release_delalloc_from(ni, start_vcn);
-}
-
 /*
  * The inode is being evicted, so nobody else can reach its runlist.  Release
  * without the runlist lock: eviction runs from memory reclaim, and taking the
@@ -4522,7 +4519,7 @@ static void ntfs_release_delalloc_from(struct ntfs_inode *ni, s64 start_vcn)
  */
 void ntfs_release_delalloc_evicted(struct ntfs_inode *ni)
 {
-	__ntfs_release_delalloc_from(ni, 0);
+	ntfs_release_delalloc_runs(ni, ni->runlist.rl, 0);
 }
 
 /*
@@ -4746,7 +4743,7 @@ static int ntfs_non_resident_attr_shrink(struct ntfs_inode *ni,
 		}
 		ntfs_attr_put_search_ctx(ctx);
 
-		ntfs_release_delalloc_from(ni, first_free_vcn);
+		ntfs_release_delalloc_runs(ni, ni->runlist.rl, first_free_vcn);
 
 		/* Truncate the runlist itself. */
 		if (ntfs_rl_truncate_nolock(vol, &ni->runlist, first_free_vcn)) {
@@ -6193,6 +6190,8 @@ int ntfs_non_resident_attr_collapse_range(struct ntfs_inode *ni, s64 start_vcn,
 	}
 	ni->runlist.rl = rl;
 	ni->runlist.count = new_rl_cnt;
+	/* A failed writeback leaves delalloc runs behind. */
+	ntfs_release_delalloc_runs(ni, punch_rl, 0);
 
 	ni->allocated_size -= ntfs_cluster_to_bytes(vol, len);
 	if (ni->data_size > ntfs_cluster_to_bytes(vol, start_vcn)) {
@@ -6289,6 +6288,8 @@ int ntfs_non_resident_attr_punch_hole(struct ntfs_inode *ni, s64 start_vcn, s64
 	}
 	ni->runlist.rl = rl;
 	ni->runlist.count = new_rl_count;
+	/* A failed writeback leaves delalloc runs behind. */
+	ntfs_release_delalloc_runs(ni, punch_rl, 0);
 
 	ret = ntfs_attr_update_mapping_pairs_locked(ni, 0, ni);
 	up_write(&ni->runlist.lock);

-- 
2.56.1

