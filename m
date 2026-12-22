From: Ernest Borowski <ernest.borowski.git@proton.me>
Date: Tue, 22 Dec 2026 17:40:44 +0100
Subject: [PATCH v14 19/23] ntfs: check and reserve free clusters in one
 step
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261222-b4-ntfs-delalloc-fixes-v14-19-bd44bfa84fa7@proton.me>
References: <20261222-b4-ntfs-delalloc-fixes-v14-0-bd44bfa84fa7@proton.me>
In-Reply-To: <20261222-b4-ntfs-delalloc-fixes-v14-0-bd44bfa84fa7@proton.me>
To: Namjae Jeon <linkinjeon@kernel.org>, Hyunchul Lee <hyc.lee@gmail.com>, 
 Baolin Liu <liubaolin12138@163.com>
Cc: Christian Brauner <brauner@kernel.org>, Christoph Hellwig <hch@lst.de>, 
 "Darrick J. Wong" <djwong@kernel.org>, ntfs@lists.linux.dev, 
 linux-fsdevel@vger.kernel.org, linux-xfs@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Zhan Xusheng <zhanxusheng1024@gmail.com>, 
 stable@vger.kernel.org, Baolin Liu <liubaolin@kylinos.cn>, 
 Ernest Borowski <ernest.borowski.git@proton.me>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=20212;
 i=ernest.borowski.git@proton.me; s=default; h=from:subject:message-id;
 bh=er0TfLZJINxUT/hIVDMqHiciVYq2b0u/39/Lk2/YbEQ=;
 b=owGbwMvMwCVWzJ65uCpJ5D/jabUkhmyt5X9miZ5lFBb26zu1K/h5XUTXpj+W/x1t2F8cOv666
 eBHrfcuHaUsDGJcDLJiiiwd/2+E+IR8+7QsTqsPZg4rE8gQBi5OAZjIynBGhkOdpldsc66ETH+k
 ++2xy5VeltTvexxKtG/+19FgMHJK/8zI0FXvWfb9GouyY92iFaa5SQ68c1rerawpzFL/EztxYgg
 zBwA=
X-Developer-Key: i=ernest.borowski.git@proton.me; a=openpgp;
 fpr=88FFD8544C54F6F2A65E2A8E730769A37A6214FF
X-Endpoint-Received: by B4 Relay for ernest.borowski.git@proton.me/default with auth_id=1589
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

ntfs_write_simple_iomap_begin_non_resident() checks how many clusters
are free with ntfs_available_clusters_count(), but adds the clusters
it needs to dirty_clusters with ntfs_hold_dirty_clusters() only after
it has changed the runlist and dropped its locks. Two buffered writes
to different files can both pass the check for the same free clusters.
Both writes succeed, and writeback of one of them later fails with
-ENOSPC, so its data is lost. Calls to ntfs_cluster_alloc() outside
delayed allocation have the same race. They compare free_clusters minus
dirty_clusters with the count they need before they take clusters from
the bitmap, and a buffered write can reserve those clusters in between.

Replace ntfs_available_clusters_count() with ntfs_reserve_clusters(),
which checks and reserves in one step under a new spinlock,
cluster_count_lock. Every change of free_clusters and dirty_clusters now
takes that lock. The counters stay atomic64_t for the readers that need
only an estimate and do not take it.
ntfs_write_simple_iomap_begin_non_resident() now reserves its clusters
before it changes the runlist, and releases the reservation if that
change fails.

ntfs_cluster_alloc() outside delayed allocation and the extension
of the MFT bitmap now reserve their clusters with
ntfs_reserve_clusters() first, so they cannot take clusters that
a buffered write has reserved. After the bitmap search,
ntfs_take_reserved_clusters() subtracts the allocated clusters from
free_clusters and from dirty_clusters in one step, so the free space
other callers see does not change in between. Delayed allocation uses
it as well, in place of lowering free_clusters in the search and
dropping its reservation at the end. Lowering free_clusters cluster
by cluster during the search, while the reservation is still
in dirty_clusters, would count those clusters as used twice, and
a concurrent reservation could fail with -ENOSPC. On exit,
ntfs_cluster_alloc() releases the part of the reservation it did
not use.

When __ntfs_cluster_free() fails and sets the bits it has cleared again,
the rollback no longer adds those clusters to free_clusters and
the error path no longer subtracts them afterwards. In between,
a concurrent ntfs_reserve_clusters() could reserve clusters that were
already in use again.

For delayed allocation, ntfs_cluster_alloc() now reads free_clusters
after taking lcnbmp_lock, which every bitmap allocation and free holds,
instead of before, so other allocations or frees cannot make the count
stale while it waits for the lock. The new spinlock is used instead
of lcnbmp_lock for the reservations because lcnbmp_lock would make
buffered writes wait for the bitmap search of other allocations and
for fsync(), which writes $Bitmap under that lock.

With 8 processes filling holes of their own files one cluster at a time
on a volume with 32 free clusters, half with buffered writes and half
with fallocate(), the processes together got 33 clusters within
25 rounds, and fsync() of one file failed with ENOSPC. With this patch
they never got more than the 32 free clusters, in over 3000 rounds
at cluster sizes of 512, 4096 and 65536 bytes.

Fixes: b041ca562526 ("ntfs: update iomap and address space operations")
Cc: stable@vger.kernel.org
Reported-by: Baolin Liu <liubaolin@kylinos.cn>
Closes: https://lore.kernel.org/all/d9e5e344-a073-4c1b-b73d-2f2aaecf4066@163.com/
Signed-off-by: Ernest Borowski <ernest.borowski.git@proton.me>
---
 fs/ntfs/file.c     |  4 +--
 fs/ntfs/iomap.c    |  7 ++---
 fs/ntfs/lcnalloc.c | 91 ++++++++++++++++++++++++++++++++++++++----------------
 fs/ntfs/mft.c      |  7 +++--
 fs/ntfs/super.c    | 51 ++++++++++++++++++++----------
 fs/ntfs/volume.h   | 42 ++++++++++++++++++++++++-
 6 files changed, 147 insertions(+), 55 deletions(-)

diff --git a/fs/ntfs/file.c b/fs/ntfs/file.c
index db896df7096..da8ce1cccce 100644
--- a/fs/ntfs/file.c
+++ b/fs/ntfs/file.c
@@ -1634,9 +1634,7 @@ static int ntfs_allocate_range(struct ntfs_inode *ni, int mode, loff_t offset,
 		need_space = end_vcn - need_space;
 	else
 		need_space = end_vcn - start_vcn;
-	if (need_space > 0 &&
-	    need_space > (atomic64_read(&vol->free_clusters) -
-			  atomic64_read(&vol->dirty_clusters))) {
+	if (need_space > 0 && need_space > ntfs_available_clusters(vol)) {
 		err = -ENOSPC;
 		goto out;
 	}
diff --git a/fs/ntfs/iomap.c b/fs/ntfs/iomap.c
index dccda08fac9..1aa7db32630 100644
--- a/fs/ntfs/iomap.c
+++ b/fs/ntfs/iomap.c
@@ -618,7 +618,7 @@ static int ntfs_write_simple_iomap_begin_non_resident(struct inode *inode, loff_
 	if (lcn <= LCN_DELALLOC) {
 		if (lcn < LCN_DELALLOC) {
 			max_clu_count =
-				ntfs_available_clusters_count(vol, max_clu_count);
+				ntfs_reserve_clusters(vol, max_clu_count, true);
 			if (max_clu_count < 0) {
 				err = max_clu_count;
 				up_write(&ni->runlist.lock);
@@ -636,6 +636,7 @@ static int ntfs_write_simple_iomap_begin_non_resident(struct inode *inode, loff_
 			rlc = kmalloc(sizeof(struct runlist_element) * 2,
 					GFP_NOFS);
 			if (!rlc) {
+				ntfs_release_dirty_clusters(vol, max_clu_count);
 				up_write(&ni->runlist.lock);
 				mutex_unlock(&mrec_ni->mrec_lock);
 				return -ENOMEM;
@@ -653,6 +654,7 @@ static int ntfs_write_simple_iomap_begin_non_resident(struct inode *inode, loff_
 					&new_rl_count);
 			if (IS_ERR(rl)) {
 				ntfs_error(vol->sb, "Failed to merge runlists");
+				ntfs_release_dirty_clusters(vol, max_clu_count);
 				up_write(&ni->runlist.lock);
 				mutex_unlock(&mrec_ni->mrec_lock);
 				kfree(rlc);
@@ -680,9 +682,6 @@ static int ntfs_write_simple_iomap_begin_non_resident(struct inode *inode, loff_
 		up_write(&ni->runlist.lock);
 		mutex_unlock(&mrec_ni->mrec_lock);
 
-		if (lcn < LCN_DELALLOC)
-			ntfs_hold_dirty_clusters(vol, max_clu_count);
-
 		iomap->flags = 0;
 		if (lcn <= LCN_HOLE) {
 			loff_t end = offset + length;
diff --git a/fs/ntfs/lcnalloc.c b/fs/ntfs/lcnalloc.c
index 2fbc24e4c64..b2fc807abc1 100644
--- a/fs/ntfs/lcnalloc.c
+++ b/fs/ntfs/lcnalloc.c
@@ -19,6 +19,31 @@
 #include "bitmap.h"
 #include "ntfs.h"
 
+/*
+ * Clear the bitmap bits of the clusters described by @rl and return the number
+ * of clusters freed in @nr_freed, without adding them to the free clusters.
+ */
+static int ntfs_clear_rl_bits(struct ntfs_volume *vol,
+			      const struct runlist_element *rl, s64 *nr_freed)
+{
+	int ret = 0;
+
+	*nr_freed = 0;
+	for (; rl && rl->length; rl++) {
+		int err;
+
+		if (rl->lcn < 0)
+			continue;
+		err = ntfs_bitmap_clear_run(vol->lcnbmp_ino, rl->lcn,
+					    rl->length);
+		if (likely(!err))
+			*nr_freed += rl->length;
+		else if (!ret || ret == -ENOMEM)
+			ret = err;
+	}
+	return ret;
+}
+
 /*
  * ntfs_cluster_free_from_rl_nolock - free clusters from runlist
  * @vol:	mounted ntfs volume on which to free the clusters
@@ -36,9 +61,8 @@
 int ntfs_cluster_free_from_rl_nolock(struct ntfs_volume *vol,
 		const struct runlist_element *rl)
 {
-	struct inode *lcnbmp_vi = vol->lcnbmp_ino;
-	int ret = 0;
-	s64 nr_freed = 0;
+	s64 nr_freed;
+	int ret;
 
 	ntfs_debug("Entering.");
 	if (!rl)
@@ -47,17 +71,7 @@ int ntfs_cluster_free_from_rl_nolock(struct ntfs_volume *vol,
 	if (!NVolFreeClusterKnown(vol))
 		wait_event(vol->free_waitq, NVolFreeClusterKnown(vol));
 
-	for (; rl->length; rl++) {
-		int err;
-
-		if (rl->lcn < 0)
-			continue;
-		err = ntfs_bitmap_clear_run(lcnbmp_vi, rl->lcn, rl->length);
-		if (likely(!err))
-			nr_freed += rl->length;
-		else if (!ret || ret == -ENOMEM)
-			ret = err;
-	}
+	ret = ntfs_clear_rl_bits(vol, rl, &nr_freed);
 	ntfs_inc_free_clusters(vol, nr_freed);
 	ntfs_debug("Done.");
 	return ret;
@@ -189,7 +203,7 @@ struct runlist_element *ntfs_cluster_alloc(struct ntfs_volume *vol, const s64 st
 {
 	s64 zone_start, zone_end, bmp_pos, bmp_initial_pos, last_read_pos, lcn;
 	s64 prev_lcn = 0, prev_run_len = 0, mft_zone_size;
-	s64 clusters, free_clusters;
+	s64 clusters, taken = 0;
 	loff_t i_size;
 	struct inode *lcnbmp_vi;
 	struct runlist_element *rl = NULL;
@@ -219,14 +233,20 @@ struct runlist_element *ntfs_cluster_alloc(struct ntfs_volume *vol, const s64 st
 
 	if (!NVolFreeClusterKnown(vol))
 		wait_event(vol->free_waitq, NVolFreeClusterKnown(vol));
-	free_clusters = atomic64_read(&vol->free_clusters);
+
+	/*
+	 * Delayed allocation has reserved its clusters already. Reserve the
+	 * others here, so that a buffered write cannot reserve the same free
+	 * clusters while the bitmap search below takes them.
+	 */
+	if (!is_dealloc && ntfs_reserve_clusters(vol, count, false) < 0) {
+		memalloc_nofs_restore(memalloc_flags);
+		return ERR_PTR(-ENOSPC);
+	}
 
 	/* Take the lcnbmp lock for writing. */
 	down_write(&vol->lcnbmp_lock);
-	if (is_dealloc == false)
-		free_clusters -= atomic64_read(&vol->dirty_clusters);
-
-	if (free_clusters < count) {
+	if (is_dealloc && atomic64_read(&vol->free_clusters) < count) {
 		err = -ENOSPC;
 		goto out_restore;
 	}
@@ -416,7 +436,7 @@ struct runlist_element *ntfs_cluster_alloc(struct ntfs_volume *vol, const s64 st
 			need_writeback = 1;
 			ntfs_debug("*byte 0x%x, need_writeback is set.",
 					(unsigned int)*byte);
-			ntfs_dec_free_clusters(vol, 1);
+			taken++;
 			ntfs_set_lcn_empty_bits(vol, index, 1, 1);
 
 			/*
@@ -749,6 +769,15 @@ switch_to_data1_zone:		search_zone = 2;
 	ntfs_debug("After outer while loop.");
 out:
 	ntfs_debug("At out.");
+	/*
+	 * Count what the bitmap search took in one step, after it: lowering
+	 * the free clusters cluster by cluster would make an allocation that
+	 * reserves meanwhile see the delalloc clusters of this one twice.
+	 * A failed delalloc allocation keeps its reservation, which covers
+	 * the clusters until the rollback below has freed them again.
+	 */
+	if (!is_dealloc || !err)
+		ntfs_take_reserved_clusters(vol, taken);
 	/* Add runlist terminator element. */
 	if (likely(rl)) {
 		rl[rlpos].vcn = rl[rlpos - 1].vcn + rl[rlpos - 1].length;
@@ -770,8 +799,6 @@ switch_to_data1_zone:		search_zone = 2;
 			err = -EIO;
 			goto out_restore;
 		}
-		if (is_dealloc == true)
-			ntfs_release_dirty_clusters(vol, rl->length);
 		ntfs_debug("Done.");
 		goto out_restore;
 	}
@@ -780,6 +807,7 @@ switch_to_data1_zone:		search_zone = 2;
 			"Failed to allocate clusters, aborting (error %i).",
 			err);
 	if (rl) {
+		s64 nr_freed;
 		int err2;
 
 		if (err == -ENOSPC)
@@ -787,7 +815,11 @@ switch_to_data1_zone:		search_zone = 2;
 					rl[0].lcn, count - clusters);
 		/* Deallocate all allocated clusters. */
 		ntfs_debug("Attempting rollback...");
-		err2 = ntfs_cluster_free_from_rl_nolock(vol, rl);
+		err2 = ntfs_clear_rl_bits(vol, rl, &nr_freed);
+		if (is_dealloc)
+			ntfs_dec_free_clusters(vol, taken - nr_freed);
+		else
+			ntfs_inc_free_clusters(vol, nr_freed);
 		if (err2) {
 			ntfs_error(vol->sb,
 				"Failed to rollback (error %i). Leaving inconsistent metadata! Unmount and run chkdsk.",
@@ -801,6 +833,9 @@ switch_to_data1_zone:		search_zone = 2;
 				vol->data1_zone_pos);
 
 out_restore:
+	/* Release what the bitmap search did not take. */
+	if (!is_dealloc && taken < count)
+		ntfs_release_dirty_clusters(vol, count - taken);
 	up_write(&vol->lcnbmp_lock);
 	memalloc_nofs_restore(memalloc_flags);
 
@@ -1005,8 +1040,12 @@ s64 __ntfs_cluster_free(struct ntfs_inode *ni, const s64 start_vcn, s64 count,
 		/* Update the total done clusters. */
 		total_freed += to_free;
 	}
-	ntfs_inc_free_clusters(vol, real_freed);
+	/*
+	 * A rollback marks clusters in use again that the failed free has
+	 * cleared but not counted as free yet, so the count stays as it is.
+	 */
 	if (likely(!is_rollback)) {
+		ntfs_inc_free_clusters(vol, real_freed);
 		up_write(&vol->lcnbmp_lock);
 		memalloc_nofs_restore(memalloc_flags);
 	}
@@ -1073,8 +1112,6 @@ s64 __ntfs_cluster_free(struct ntfs_inode *ni, const s64 start_vcn, s64 count,
 			"Failed to rollback (error %i).  Leaving inconsistent metadata!  Unmount and run chkdsk.",
 			(int)delta);
 		NVolSetErrors(vol);
-	} else {
-		ntfs_dec_free_clusters(vol, delta);
 	}
 	up_write(&vol->lcnbmp_lock);
 	memalloc_nofs_restore(memalloc_flags);
diff --git a/fs/ntfs/mft.c b/fs/ntfs/mft.c
index c998fc1d1e9..0efe1d9d3ab 100644
--- a/fs/ntfs/mft.c
+++ b/fs/ntfs/mft.c
@@ -1410,15 +1410,16 @@ static int ntfs_mft_bitmap_extend_allocation_nolock(struct ntfs_volume *vol)
 	tb = 1 << (lcn & 7ull);
 	/*
 	 * A page skipped by the initial scan has no free bits recorded.
-	 * Honor that and the space reserved for delayed allocation.
+	 * Honor that, and reserve the cluster like ntfs_cluster_alloc()
+	 * does, so that delayed allocation cannot reserve it meanwhile.
 	 */
 	if (*b != 0xff && !(*b & tb) &&
 	    vol->lcn_empty_bits_per_page[ll >> PAGE_SHIFT] &&
-	    ntfs_available_clusters_count(vol, 1) > 0) {
+	    ntfs_reserve_clusters(vol, 1, false) > 0) {
 		/* Next cluster is free, allocate it. */
 		*b |= tb;
 		folio_mark_dirty(folio);
-		ntfs_dec_free_clusters(vol, 1);
+		ntfs_take_reserved_clusters(vol, 1);
 		ntfs_set_lcn_empty_bits(vol, ll >> PAGE_SHIFT, 1, 1);
 		folio_unlock(folio);
 		kunmap_local(b);
diff --git a/fs/ntfs/super.c b/fs/ntfs/super.c
index 71c62314c22..e857af85de8 100644
--- a/fs/ntfs/super.c
+++ b/fs/ntfs/super.c
@@ -2397,10 +2397,13 @@ s64 get_nr_free_clusters(struct ntfs_volume *vol)
 		nr_free += 64 - (vol->nr_clusters & 63);
 
 	/* If errors occurred we may well have gone below zero, fix this. */
-	if (nr_free < 0)
+	if (nr_free < 0) {
 		nr_free = 0;
-	else
+	} else {
+		spin_lock(&vol->cluster_count_lock);
 		atomic64_set(&vol->free_clusters, nr_free);
+		spin_unlock(&vol->cluster_count_lock);
+	}
 
 	NVolSetFreeClusterKnown(vol);
 	wake_up_all(&vol->free_waitq);
@@ -2408,27 +2411,41 @@ s64 get_nr_free_clusters(struct ntfs_volume *vol)
 	return nr_free;
 }
 
-/*
- * @nr_clusters is the number of clusters requested for allocation.
+/**
+ * ntfs_reserve_clusters - reserve free clusters
+ * @vol:	volume to reserve on
+ * @nr_clusters: number of clusters wanted
+ * @partial:	reserve fewer clusters when not @nr_clusters are free
+ *
+ * Add @nr_clusters to the clusters reserved on @vol if that many are free
+ * and not reserved yet. The check and the update are one step under
+ * cluster_count_lock, and every allocation reserves its clusters before
+ * it takes them from the bitmap, so no two callers can reserve the same
+ * free clusters. ntfs_release_dirty_clusters() drops the reservation, and
+ * ntfs_take_reserved_clusters() turns it into an allocation.
  *
- * Return the number of clusters available for allocation within
- * the range of @nr_clusters, which is counts that considered
- * for delayed allocation.
+ * Return: the number of clusters reserved, at least 1, or -ENOSPC.
  */
-s64 ntfs_available_clusters_count(struct ntfs_volume *vol, s64 nr_clusters)
+s64 ntfs_reserve_clusters(struct ntfs_volume *vol, s64 nr_clusters,
+			  bool partial)
 {
-	s64 free_clusters;
+	s64 avail;
 
-	/* wait event */
 	if (!NVolFreeClusterKnown(vol))
 		wait_event(vol->free_waitq, NVolFreeClusterKnown(vol));
 
-	free_clusters = atomic64_read(&vol->free_clusters) -
+	spin_lock(&vol->cluster_count_lock);
+	avail = atomic64_read(&vol->free_clusters) -
 		atomic64_read(&vol->dirty_clusters);
-	if (free_clusters <= 0)
-		return -ENOSPC;
-	else if (free_clusters < nr_clusters)
-		nr_clusters = free_clusters;
+	if (avail < nr_clusters) {
+		if (!partial || avail <= 0) {
+			spin_unlock(&vol->cluster_count_lock);
+			return -ENOSPC;
+		}
+		nr_clusters = avail;
+	}
+	atomic64_add(nr_clusters, &vol->dirty_clusters);
+	spin_unlock(&vol->cluster_count_lock);
 
 	return nr_clusters;
 }
@@ -2553,8 +2570,7 @@ static int ntfs_statfs(struct dentry *dentry, struct kstatfs *sfs)
 		wait_event(vol->free_waitq, NVolFreeClusterKnown(vol));
 
 	/* Free data blocks in filesystem in units of f_bsize. */
-	size = atomic64_read(&vol->free_clusters) -
-		atomic64_read(&vol->dirty_clusters);
+	size = ntfs_available_clusters(vol);
 	if (size < 0LL)
 		size = 0LL;
 
@@ -3011,6 +3027,7 @@ static int ntfs_init_fs_context(struct fs_context *fc)
 	NVolSetCaseSensitive(vol);
 	init_rwsem(&vol->mftbmp_lock);
 	init_rwsem(&vol->lcnbmp_lock);
+	spin_lock_init(&vol->cluster_count_lock);
 	mutex_init(&vol->volume_label_lock);
 
 	fc->s_fs_info = vol;
diff --git a/fs/ntfs/volume.h b/fs/ntfs/volume.h
index ed5c0ccb9cd..10441a36eb7 100644
--- a/fs/ntfs/volume.h
+++ b/fs/ntfs/volume.h
@@ -89,6 +89,8 @@
  * @bad_clusters: Number of clusters recorded in $BadClus:$Bad.
  * @free_mft_records: Track the free mft records.
  * @dirty_clusters: Number of clusters that are dirty.
+ * @cluster_count_lock: Serializes changes of @free_clusters and
+ *		@dirty_clusters, so that a reservation sees both in one state.
  * @sparse_compression_unit: Size of compression/sparse unit in clusters.
  * @lcn_empty_bits_per_page: Number of empty bits per page in the LCN bitmap.
  * @precalc_work: Work structure for background pre-calculation tasks.
@@ -163,6 +165,7 @@ struct ntfs_volume {
 	atomic64_t free_clusters;
 	atomic64_t free_mft_records;
 	atomic64_t dirty_clusters;
+	spinlock_t cluster_count_lock;	/* free_clusters, dirty_clusters */
 	u8 sparse_compression_unit;
 	unsigned int *lcn_empty_bits_per_page;
 	struct work_struct precalc_work;
@@ -266,14 +269,18 @@ static inline void ntfs_inc_free_clusters(struct ntfs_volume *vol, s64 nr)
 {
 	if (!NVolFreeClusterKnown(vol))
 		wait_event(vol->free_waitq, NVolFreeClusterKnown(vol));
+	spin_lock(&vol->cluster_count_lock);
 	atomic64_add(nr, &vol->free_clusters);
+	spin_unlock(&vol->cluster_count_lock);
 }
 
 static inline void ntfs_dec_free_clusters(struct ntfs_volume *vol, s64 nr)
 {
 	if (!NVolFreeClusterKnown(vol))
 		wait_event(vol->free_waitq, NVolFreeClusterKnown(vol));
+	spin_lock(&vol->cluster_count_lock);
 	atomic64_sub(nr, &vol->free_clusters);
+	spin_unlock(&vol->cluster_count_lock);
 }
 
 static inline void ntfs_inc_free_mft_records(struct ntfs_volume *vol, s64 nr)
@@ -300,17 +307,50 @@ static inline void ntfs_set_lcn_empty_bits(struct ntfs_volume *vol, unsigned lon
 
 static __always_inline void ntfs_hold_dirty_clusters(struct ntfs_volume *vol, s64 nr_clusters)
 {
+	spin_lock(&vol->cluster_count_lock);
 	atomic64_add(nr_clusters, &vol->dirty_clusters);
+	spin_unlock(&vol->cluster_count_lock);
 }
 
 static __always_inline void ntfs_release_dirty_clusters(struct ntfs_volume *vol, s64 nr_clusters)
 {
+	spin_lock(&vol->cluster_count_lock);
 	if (atomic64_read(&vol->dirty_clusters) < nr_clusters)
 		atomic64_set(&vol->dirty_clusters, 0);
 	else
 		atomic64_sub(nr_clusters, &vol->dirty_clusters);
+	spin_unlock(&vol->cluster_count_lock);
 }
 
-s64 ntfs_available_clusters_count(struct ntfs_volume *vol, s64 nr_clusters);
+/*
+ * Allocate reserved clusters: they stop being free and reserved in one
+ * step, so the free clusters others see do not drop meanwhile.
+ */
+static inline void ntfs_take_reserved_clusters(struct ntfs_volume *vol,
+					       s64 nr_clusters)
+{
+	spin_lock(&vol->cluster_count_lock);
+	atomic64_sub(nr_clusters, &vol->free_clusters);
+	if (atomic64_read(&vol->dirty_clusters) < nr_clusters)
+		atomic64_set(&vol->dirty_clusters, 0);
+	else
+		atomic64_sub(nr_clusters, &vol->dirty_clusters);
+	spin_unlock(&vol->cluster_count_lock);
+}
+
+/* Free clusters that are not reserved. */
+static inline s64 ntfs_available_clusters(struct ntfs_volume *vol)
+{
+	s64 avail;
+
+	spin_lock(&vol->cluster_count_lock);
+	avail = atomic64_read(&vol->free_clusters) -
+		atomic64_read(&vol->dirty_clusters);
+	spin_unlock(&vol->cluster_count_lock);
+	return avail;
+}
+
+s64 ntfs_reserve_clusters(struct ntfs_volume *vol, s64 nr_clusters,
+			  bool partial);
 s64 get_nr_free_clusters(struct ntfs_volume *vol);
 #endif /* _LINUX_NTFS_VOLUME_H */

-- 
2.56.1

