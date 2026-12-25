From: Daejun Park <daejun7.park@samsung.com>
Date: Fri, 25 Dec 2026 16:23:19 +0900
Subject: [PATCH 09/10] xfs: use cycle numbers to find an overwritten log
 tail
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261225-xfs-log-recovery-fixes-v1-9-7845129e2819@samsung.com>
References: <20261225-xfs-log-recovery-fixes-v1-0-7845129e2819@samsung.com>
In-Reply-To: <20261225-xfs-log-recovery-fixes-v1-0-7845129e2819@samsung.com>
To: Carlos Maiolino <cem@kernel.org>
Cc: linux-xfs@vger.kernel.org, Brian Foster <bfoster@redhat.com>, 
 Ravi Singh <ravising@redhat.com>, Dave Chinner <dgc@kernel.org>, 
 Christoph Hellwig <hch@lst.de>, "Darrick J. Wong" <djwong@kernel.org>, 
 eadavis@qq.com, alhouseenyousef@gmail.com, 
 syzbot+b7dfbed0c6c2b5e9fd34@syzkaller.appspotmail.com, pdaejun@gmail.com, 
 stable@vger.kernel.org, Daejun Park <daejun7.park@samsung.com>
X-Mailer: b4 0.13.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798183391; l=14063;
 i=daejun7.park@samsung.com; s=20261006; h=from:subject:message-id;
 bh=nRDFEmDYy5343Adw3vQU9UPatbAhZyO83onVu3EiaAo=;
 b=nwEKZXpykVtjFy3uGyfCWv+QKnV3929uAx8Gh0FFGV0O9Js981GO7ehZq49xbc+IdIvYDNSyU
 MDSJXhYQrJSCARFN5Wd79wNNrCiOzP/LvGOGiziIZV91TpqySGhVqC0
X-Developer-Key: i=daejun7.park@samsung.com; a=ed25519;
 pk=4yUfDqGRZTIj0Ik43z1GoMZRWCNm/rgX6uJuM9dtNIg=
X-Endpoint-Received: by B4 Relay for daejun7.park@samsung.com/20261006 with auth_id=1122
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Log writes in flight at a crash can overwrite the log tail. Recovery
then looks for a new tail by CRC, and can pick a wrong one or search
forever. The mount fails, or fsynced changes are lost.

Find the overwritten blocks by their cycle numbers, before the head
check can walk into them. A corrupt tail that was not overwritten now
fails the mount, unless the head check removes it as a torn write.

The exception for the unmount record of an old mkfs is not needed any
more.

Cc: <stable@vger.kernel.org> # v4.14
Fixes: 4a4f66eac468 ("xfs: fix log recovery corruption error due to tail overwrite")
Fixes: a4c9b34d6a17 ("xfs: handle -EFSCORRUPTED during head/tail verification")
Signed-off-by: Daejun Park <daejun7.park@samsung.com>
---
Three kinds of logs still do not recover:

- If 2 MiB or more in a row are lost (256 KiB on a v1 log), recovery
  does not find the log writes past them. If these have overwritten the
  tail, the mount fails. If not, a later recovery can still fail, replay
  them or lose changes. The base kernel recovers a few of these.
- If the last good record reaches its own tail, the mount fails. Patch 3
  describes how a kernel can write such a record.
- If a new write over the old tail is torn inside 512 bytes, the mount
  fails. On a small log, it can also lose changes. The base kernel
  recovers a few of these, too.

Stale blocks that an older kernel left in the log can still make the
mount fail, lose changes or replay newer records, as before.

A tail LSN that does not point at a record header is refused now.

A corrupt cycle number that is one too high looks like a new write. Up to
2 MiB past the head, recovery now drops the records before it. Until now
it failed the mount beyond eight times the h_size. One that is too low
looks like a lost write, see patch 8.

The series applies before or after "xfs: keep the log tail behind
everything that recovery needs" [1]. That one fixes a tail LSN that is
already wrong in the log, and keeps the metadata behind a skipped tail
stable.

The exception for an old mkfs from patch 7 goes away, because the tail is
now checked after the second xlog_check_unmount_rec() call.

[1] https://lore.kernel.org/r/20261224-xfs-log-tail-v1-0-4d020fec59b8@samsung.com
---
 fs/xfs/xfs_log_recover.c | 255 +++++++++++++++++++++++++++++++----------------
 1 file changed, 169 insertions(+), 86 deletions(-)

diff --git a/fs/xfs/xfs_log_recover.c b/fs/xfs/xfs_log_recover.c
index c4f5c94a1c..91ef765e63 100644
--- a/fs/xfs/xfs_log_recover.c
+++ b/fs/xfs/xfs_log_recover.c
@@ -956,116 +956,102 @@ xlog_seek_logrec_hdr(
 }
 
 /*
- * Calculate distance from head to tail (i.e., unused space in the log).
+ * Calculate distance from head to tail (i.e., unused space in the log). The log
+ * is dirty, so it is full if the tail is at the head.
  */
-static inline int
+static inline xfs_daddr_t
 xlog_tail_distance(
 	struct xlog	*log,
 	xfs_daddr_t	head_blk,
 	xfs_daddr_t	tail_blk)
 {
-	if (head_blk < tail_blk)
+	if (head_blk <= tail_blk)
 		return tail_blk - head_blk;
 
 	return tail_blk + (log->l_logBBsize - head_blk);
 }
 
 /*
- * Verify the log tail. This is particularly important when torn or incomplete
- * writes have been detected near the front of the log and the head has been
- * walked back accordingly.
- *
- * We also have to handle the case where the tail was pinned and the head
- * blocked behind the tail right before a crash. If the tail had been pushed
- * immediately prior to the crash and the subsequent checkpoint was only
- * partially written, it's possible it overwrote the last referenced tail in the
- * log with garbage. This is not a coherency problem because the tail must have
- * been pushed before it can be overwritten, but appears as log corruption to
- * recovery because we have no way to know the tail was updated if the
- * subsequent checkpoint didn't write successfully.
+ * We have to handle the case where the tail was pinned and the head blocked
+ * behind the tail right before a crash. If the tail had been pushed immediately
+ * prior to the crash and the subsequent checkpoint was only partially written,
+ * it's possible it overwrote the last referenced tail in the log with garbage.
+ * This is not a coherency problem because the tail must have been pushed before
+ * it can be overwritten, but appears as log corruption to recovery because we
+ * have no way to know the tail was updated if the subsequent checkpoint didn't
+ * write successfully.
  *
- * Therefore, CRC check the log from tail to head. If a failure occurs and the
- * offending record is within max iclog bufs from the head, walk the tail
- * forward and retry until a valid tail is found or corruption is detected out
- * of the range of a possible overwrite.
+ * Therefore, the first record to recover is past all stale blocks that follow
+ * the head. If these reach over the tail, move it to the next record.
  */
-STATIC int
-xlog_verify_tail(
+static int
+xlog_skip_stale_blocks(
 	struct xlog		*log,
 	xfs_daddr_t		head_blk,
 	xfs_daddr_t		*tail_blk,
-	int			hsize)
+	int			stale_blks)
 {
 	struct xlog_rec_header	*thead;
+	xfs_daddr_t		orig_tail = *tail_blk;
 	char			*buffer;
-	xfs_daddr_t		first_bad;
-	int			error = 0;
 	bool			wrapped;
-	xfs_daddr_t		tmp_tail;
-	xfs_daddr_t		orig_tail = *tail_blk;
+	int			error;
+
+	if (stale_blks <= xlog_tail_distance(log, head_blk, orig_tail))
+		return 0;
 
 	buffer = xlog_alloc_buffer(log, 1);
 	if (!buffer)
 		return -ENOMEM;
 
-	/*
-	 * Make sure the tail points to a record (returns positive count on
-	 * success).
-	 */
+	*tail_blk = head_blk + stale_blks;
+	if (*tail_blk >= log->l_logBBsize)
+		*tail_blk -= log->l_logBBsize;
+
+	/* skip to the next record; returns positive count on success */
 	error = xlog_seek_logrec_hdr(log, head_blk, *tail_blk, 1, buffer,
-			&tmp_tail, &thead, &wrapped);
+				     tail_blk, &thead, &wrapped);
+	kvfree(buffer);
 	if (error < 0)
-		goto out;
-	if (*tail_blk != tmp_tail)
-		*tail_blk = tmp_tail;
+		return error;
 
-	/* A dirty log is not empty. */
-	if (XFS_IS_CORRUPT(log->l_mp, orig_tail == head_blk ||
-				      *tail_blk == head_blk)) {
-		error = -EFSCORRUPTED;
-		goto out;
-	}
+	xfs_warn(log->l_mp,
+		"Tail block (0x%llx) overwrite detected. Updated to 0x%llx",
+		 orig_tail, *tail_blk);
+	return 0;
+}
 
-	/*
-	 * Run a CRC check from the tail to the head. We can't just check
-	 * MAX_ICLOGS records past the tail because the tail may point to stale
-	 * blocks cleared during the search for the head/tail. These blocks are
-	 * overwritten with zero-length records and thus record count is not a
-	 * reliable indicator of the iclog state before a crash.
-	 */
-	first_bad = 0;
-	error = xlog_do_recovery_pass(log, head_blk, *tail_blk,
-				      XLOG_RECOVER_CRCPASS, &first_bad);
-	while ((error == -EFSBADCRC || error == -EFSCORRUPTED) && first_bad) {
-		int	tail_distance;
+/*
+ * Verify the log tail. This is particularly important when torn or incomplete
+ * writes have been detected near the front of the log and the head has been
+ * walked back accordingly.
+ */
+STATIC int
+xlog_verify_tail(
+	struct xlog		*log,
+	xfs_daddr_t		head_blk,
+	xfs_daddr_t		*tail_blk,
+	int			stale_blks)
+{
+	int			error;
 
-		/*
-		 * Is corruption within range of the head? If so, retry from
-		 * the next record. Otherwise return an error.
-		 */
-		tail_distance = xlog_tail_distance(log, head_blk, first_bad);
-		if (tail_distance > BTOBB(XLOG_MAX_ICLOGS * hsize))
-			break;
+	if (XFS_IS_CORRUPT(log->l_mp, *tail_blk >= log->l_logBBsize))
+		return -EFSCORRUPTED;
 
-		/* skip to the next record; returns positive count on success */
-		error = xlog_seek_logrec_hdr(log, head_blk, first_bad, 2,
-				buffer, &tmp_tail, &thead, &wrapped);
-		if (error < 0)
-			goto out;
+	error = xlog_skip_stale_blocks(log, head_blk, tail_blk, stale_blks);
+	if (error)
+		return error;
 
-		*tail_blk = tmp_tail;
-		first_bad = 0;
-		error = xlog_do_recovery_pass(log, head_blk, *tail_blk,
-					      XLOG_RECOVER_CRCPASS, &first_bad);
-	}
+	/* A dirty log is not empty. */
+	if (XFS_IS_CORRUPT(log->l_mp, *tail_blk == head_blk))
+		return -EFSCORRUPTED;
 
-	if (!error && *tail_blk != orig_tail)
-		xfs_warn(log->l_mp,
-		"Tail block (0x%llx) overwrite detected. Updated to 0x%llx",
-			 orig_tail, *tail_blk);
-out:
-	kvfree(buffer);
-	return error;
+	/*
+	 * Run a CRC check from the tail to the head. A failure is corruption
+	 * now, not an overwrite.
+	 */
+	return xlog_do_recovery_pass(log, head_blk, *tail_blk,
+				     XLOG_RECOVER_CRCPASS, NULL);
 }
 
 /*
@@ -1079,7 +1065,7 @@ xlog_verify_tail(
  * range as torn writes as a matter of policy. More records can be unflushed,
  * but one further back that is torn inside a sector fails the mount. In the
  * event of CRC failure, the head is walked back to the last good record in the
- * log and the tail is updated from that record and verified.
+ * log and the tail is updated from that record.
  */
 STATIC int
 xlog_verify_head(
@@ -1159,11 +1145,7 @@ xlog_verify_head(
 		*head_blk = first_bad;
 		*tail_blk = BLOCK_LSN(be64_to_cpu((*rhead)->h_tail_lsn));
 	}
-	if (error)
-		return error;
-
-	return xlog_verify_tail(log, *head_blk, tail_blk,
-				be32_to_cpu((*rhead)->h_size));
+	return error;
 }
 
 /*
@@ -1185,6 +1167,87 @@ xlog_wrap_logbno(
 	return mod;
 }
 
+/*
+ * Is this an empty record header that recovery wrote to clear this block? The
+ * LSN tells it from a new header that is torn over an empty block.
+ */
+static bool
+xlog_is_cleared_block(
+	struct xlog_rec_header	*rhead,
+	xfs_daddr_t		blk)
+{
+	return rhead->h_magicno == cpu_to_be32(XLOG_HEADER_MAGIC_NUM) &&
+	       !rhead->h_len &&
+	       be64_to_cpu(rhead->h_lsn) ==
+			xlog_assign_lsn(be32_to_cpu(rhead->h_cycle), blk);
+}
+
+/*
+ * Find the stale blocks past the head and return how far they reach.
+ *
+ * These are blocks of log writes that were in flight at the crash, when a write
+ * before them was lost. Every log block has a cycle number, and only a write
+ * that is newer than the head has the one that the next write to the same block
+ * will use. This finds torn writes, too.
+ *
+ * Blocks that a previous recovery has cleared count as well, because they can
+ * cover the tail that is in the last record.
+ *
+ * Look within max iclog bufs from the head. More iclogs than that can be
+ * unflushed, so look as far again past each stale block. If that much is lost
+ * in a row, the writes past it are not found.
+ */
+static int
+xlog_find_stale_blocks(
+	struct xlog		*log,
+	xfs_daddr_t		head_blk,
+	int			*stale_blks)
+{
+	struct xlog_rec_header	*rhead;
+	const int		bufblks = XLOG_REC_SHIFT(log);
+	char			*buffer;
+	char			*offset;
+	xfs_daddr_t		blk;
+	uint			cycle;
+	int			step = bufblks;
+	int			i, j, count;
+
+	*stale_blks = 0;
+	buffer = xlog_alloc_buffer(log, bufblks);
+	if (!buffer)
+		return -ENOMEM;
+
+	for (i = 0; i < *stale_blks + XLOG_TOTAL_REC_SHIFT(log) &&
+	     i < log->l_logBBsize; i += count) {
+		blk = xlog_wrap_logbno(log, head_blk + i);
+		count = min_t(int, step - (blk & (step - 1)),
+			      log->l_logBBsize - max_t(int, blk, i));
+
+		/*
+		 * Skip the sectors that are not readable, so that a media error
+		 * in the free part of the log does not fail the mount.
+		 */
+		if (xlog_bread(log, blk, count, buffer, &offset)) {
+			if (step > log->l_sectBBsize) {
+				step = log->l_sectBBsize;
+				count = 0;
+			}
+			continue;
+		}
+
+		cycle = log->l_curr_cycle + (blk < head_blk);
+		for (j = 1; j <= count; j++, offset += BBSIZE) {
+			rhead = (struct xlog_rec_header *)offset;
+			if (xlog_get_cycle(offset) == cycle ||
+			    xlog_is_cleared_block(rhead, blk + j - 1))
+				*stale_blks = i + j;
+		}
+	}
+
+	kvfree(buffer);
+	return 0;
+}
+
 /*
  * Check whether the head of the log points to an unmount record. In other
  * words, determine whether the log is clean. If so, update the in-core state
@@ -1304,6 +1367,7 @@ xlog_find_tail(
 	int			error;
 	xfs_daddr_t		rhead_blk;
 	xfs_lsn_t		tail_lsn;
+	int			stale_blks;
 	bool			wrapped = false;
 	bool			clean = false;
 
@@ -1373,6 +1437,16 @@ xlog_find_tail(
 	if (!clean) {
 		xfs_daddr_t	orig_head = *head_blk;
 
+		error = xlog_find_stale_blocks(log, *head_blk, &stale_blks);
+		if (error)
+			goto done;
+
+		/* keep the head check out of the stale blocks */
+		error = xlog_skip_stale_blocks(log, *head_blk, tail_blk,
+					       stale_blks);
+		if (error)
+			goto done;
+
 		error = xlog_verify_head(log, head_blk, tail_blk, buffer,
 					 &rhead_blk, &rhead, &wrapped);
 		if (error)
@@ -1388,9 +1462,20 @@ xlog_find_tail(
 						       &clean);
 			if (error)
 				goto done;
+
+			error = xlog_find_stale_blocks(log, *head_blk,
+						       &stale_blks);
+			if (error)
+				goto done;
 		}
 	}
 
+	if (!clean) {
+		error = xlog_verify_tail(log, *head_blk, tail_blk, stale_blks);
+		if (error)
+			goto done;
+	}
+
 	/*
 	 * Note that the unmount was clean. If the unmount was not clean, we
 	 * need to know this to rebuild the superblock counters from the perag
@@ -3049,12 +3134,10 @@ xlog_valid_rec_header(
 		/*
 		 * h_size gives the size of the header, which has to fit too.
 		 * With some log stripe units, a record is longer than h_size.
-		 * But the header needs a cycle number for each block, except
-		 * in the unmount record of an old mkfs.
+		 * But the header needs a cycle number for each block.
 		 */
 		if (XFS_IS_CORRUPT(mp, h_size > bufsize ||
-			    (hlen > round_up(h_size, XLOG_HEADER_CYCLE_SIZE) &&
-			     rhead->h_num_logops != cpu_to_be32(1))))
+			    hlen > round_up(h_size, XLOG_HEADER_CYCLE_SIZE)))
 			return -EFSCORRUPTED;
 	}
 

-- 
2.43.0

