From: Daejun Park <daejun7.park@samsung.com>
Date: Fri, 25 Dec 2026 16:23:18 +0900
Subject: [PATCH 08/10] xfs: handle more than eight unflushed iclogs in log
 recovery
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261225-xfs-log-recovery-fixes-v1-8-7845129e2819@samsung.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798183391; l=9022;
 i=daejun7.park@samsung.com; s=20261006; h=from:subject:message-id;
 bh=sAIx3EbtA5ErnIqyVwmaTQM/ySRXweHQy3qqifXklV0=;
 b=BE7hmXuiUMGW1LgeAxpWd6DgvxdTCoXYlUA/PlUo3lZLaeX23e0LY8UOHV1MhZd0r7aELKYSn
 NaKnPDJ7kbBBBBZeuULpf4OCAZYUMyyD3Wt1kJJy7EKEA/qMPqZl33M
X-Developer-Key: i=daejun7.park@samsung.com; a=ed25519;
 pk=4yUfDqGRZTIj0Ik43z1GoMZRWCNm/rgX6uJuM9dtNIg=
X-Endpoint-Received: by B4 Relay for daejun7.park@samsung.com/20261006 with auth_id=1122
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Recovery looks for a lost log write only within 2 MiB of the head. But a
checkpoint flushes the log device only before its first and its commit
iclog. If the first lost write is further back, the mount fails or
replays the wrong records.

Look back to the tail LSN of the last record, too, and warn if this scan
finds a lost write. If the device loses a flushed write, recovery now
drops the changes after it at any distance from the head.

Cc: <stable@vger.kernel.org> # v5.14
Fixes: eef983ffeae7 ("xfs: journal IO cache flush reductions")
Signed-off-by: Daejun Park <daejun7.park@samsung.com>
---
A mount that recovers the log now reads the blocks from the tail to the
head four times, not three times. With the whole series, every mount
also reads at least 2 MiB past the head, and 2 MiB past the last stale
or cleared block that it finds there.
---
 fs/xfs/xfs_log_recover.c | 122 ++++++++++++++++++++++++++++++++++-------------
 1 file changed, 89 insertions(+), 33 deletions(-)

diff --git a/fs/xfs/xfs_log_recover.c b/fs/xfs/xfs_log_recover.c
index 6457dcfece..c4f5c94a1c 100644
--- a/fs/xfs/xfs_log_recover.c
+++ b/fs/xfs/xfs_log_recover.c
@@ -287,7 +287,8 @@ xlog_find_cycle_start(
 		if (error)
 			return error;
 		mid_cycle = xlog_get_cycle(offset);
-		if (mid_cycle == cycle)
+		/* cycle - 1 is a lost write in the last half */
+		if (mid_cycle == cycle || mid_cycle == cycle - 1)
 			end_blk = mid_blk;   /* last_half_cycle == mid_cycle */
 		else
 			first_blk = mid_blk; /* first_half_cycle == mid_cycle */
@@ -326,11 +327,13 @@ xlog_find_verify_cycle(
 
 	/*
 	 * Greedily allocate a buffer big enough to handle the full
-	 * range of basic blocks we'll be examining.  If that fails,
-	 * try a smaller size.  We need to be able to read at least
-	 * a log sector, or we're out of luck.
+	 * range of basic blocks we'll be examining, but not more than
+	 * for max iclog bufs. If that fails, try a smaller size. We
+	 * need to be able to read at least a log sector, or we're out
+	 * of luck.
 	 */
-	bufblks = roundup_pow_of_two(nbblks);
+	bufblks = roundup_pow_of_two(min_t(int, nbblks,
+					   XLOG_TOTAL_REC_SHIFT(log)));
 	while (bufblks > log->l_logBBsize)
 		bufblks >>= 1;
 	while (!(buffer = xlog_alloc_buffer(log, bufblks))) {
@@ -352,6 +355,9 @@ xlog_find_verify_cycle(
 			cycle = xlog_get_cycle(buf);
 			if (cycle == stop_on_cycle_no) {
 				*new_blk = i+j;
+				xfs_warn(log->l_mp,
+"Lost log write detected at log block 0x%llx. Truncating head block.",
+					 *new_blk);
 				goto out;
 			}
 
@@ -482,6 +488,64 @@ xlog_find_verify_log_record(
 	return error;
 }
 
+/*
+ * Return how many blocks before the head can contain a lost log write. This is
+ * not more than scan_blks.
+ *
+ * Iclogs can reach the disk in any order, and a checkpoint flushes the log
+ * device only before its first and its commit iclog. So there is no fixed limit
+ * for the number of unflushed iclogs. But a commit iclog uses FUA, and flushes
+ * the other iclogs of its checkpoint first. The tail only moves over
+ * checkpoints that have completed in order. Hence no write before the tail of
+ * the last record is lost, unless an earlier recovery moved the tail past
+ * writes that were only in the cache of the log device. So do not return less
+ * than max iclog bufs.
+ *
+ * Skip an old header in the place of a lost write. Its tail is so old that the
+ * scan would read blocks which recovery does not need. If there is no header in
+ * max iclog bufs, check all blocks.
+ */
+static int
+xlog_find_scan_blks(
+	struct xlog		*log,
+	xfs_daddr_t		head_blk,
+	uint			cycle,		/* of the block before head */
+	char			*buffer,
+	int			scan_blks)
+{
+	const int		limit = min_t(int, scan_blks,
+					      XLOG_TOTAL_REC_SHIFT(log));
+	struct xlog_rec_header	*rhead;
+	char			*offset;
+	xfs_daddr_t		blk;
+	xfs_lsn_t		tail_lsn;
+	u64			blks;
+	int			i;
+
+	for (i = 1; i <= limit; i++) {
+		blk = head_blk - i;
+		if (blk < 0)
+			blk += log->l_logBBsize;
+		/* If the scan needs this block, it returns the error. */
+		if (xlog_bread(log, blk, 1, buffer, &offset))
+			return limit;
+
+		rhead = (struct xlog_rec_header *)offset;
+		if (rhead->h_magicno != cpu_to_be32(XLOG_HEADER_MAGIC_NUM) ||
+		    be32_to_cpu(rhead->h_cycle) != cycle - (blk > head_blk))
+			continue;
+
+		/* A corrupt tail LSN can give any number here. */
+		tail_lsn = be64_to_cpu(rhead->h_tail_lsn);
+		blks = (u64)(cycle - CYCLE_LSN(tail_lsn)) * log->l_logBBsize +
+				head_blk - BLOCK_LSN(tail_lsn);
+		if (blks && blks < scan_blks)
+			return max_t(int, blks, limit);
+		break;
+	}
+	return scan_blks;
+}
+
 /*
  * Head is defined to be the point of the log where the next log write
  * could go.  This means that incomplete LR writes at the end are
@@ -616,18 +680,13 @@ xlog_find_head(
 	}
 
 	/*
-	 * Now validate the answer.  Scan back some number of maximum possible
-	 * blocks and make sure each one has the expected cycle number.  The
-	 * maximum is determined by the total possible amount of buffering
-	 * in the in-core log.  The following number can be made tighter if
-	 * we actually look at the block size of the filesystem.
+	 * Now validate the answer. Scan back to the tail of the log, or max
+	 * iclog bufs if that is further, and make sure each block has the
+	 * expected cycle number.
 	 */
-	num_scan_bblks = min_t(int, log_bbnum, XLOG_TOTAL_REC_SHIFT(log));
+	num_scan_bblks = xlog_find_scan_blks(log, head_blk, stop_on_cycle + 1,
+					     buffer, log_bbnum);
 	if (head_blk >= num_scan_bblks) {
-		/*
-		 * We are guaranteed that the entire check can be performed
-		 * in one buffer.
-		 */
 		start_blk = head_blk - num_scan_bblks;
 		if ((error = xlog_find_verify_cycle(log,
 						start_blk, num_scan_bblks,
@@ -1014,13 +1073,13 @@ xlog_verify_tail(
  *
  * Storage without sector atomicity guarantees can result in torn writes in the
  * log in the event of a crash. Our only means to detect this scenario is via
- * CRC verification. While we can't always be certain that CRC verification
- * failure is due to a torn write vs. an unrelated corruption, we do know that
- * only a certain number (XLOG_MAX_ICLOGS) of log records can be written out at
- * one time. Therefore, CRC verify up to XLOG_MAX_ICLOGS records at the head of
- * the log and treat failures in this range as torn writes as a matter of
- * policy. In the event of CRC failure, the head is walked back to the last good
- * record in the log and the tail is updated from that record and verified.
+ * CRC verification. We can't always be certain that CRC verification failure is
+ * due to a torn write vs. an unrelated corruption. Therefore, CRC verify up to
+ * XLOG_MAX_ICLOGS records at the head of the log and treat failures in this
+ * range as torn writes as a matter of policy. More records can be unflushed,
+ * but one further back that is torn inside a sector fails the mount. In the
+ * event of CRC failure, the head is walked back to the last good record in the
+ * log and the tail is updated from that record and verified.
  */
 STATIC int
 xlog_verify_head(
@@ -1395,7 +1454,7 @@ xlog_find_zeroed(
 	char		*offset;
 	uint	        first_cycle, last_cycle;
 	xfs_daddr_t	new_blk, last_blk, start_blk;
-	xfs_daddr_t     num_scan_bblks;
+	int		num_scan_bblks;
 	int	        error, log_bbnum = log->l_logBBsize;
 	int		ret = 1;
 
@@ -1433,16 +1492,12 @@ xlog_find_zeroed(
 		goto out_free_buffer;
 
 	/*
-	 * Validate the answer.  Because there is no way to guarantee that
-	 * the entire log is made up of log records which are the same size,
-	 * we scan over the defined maximum blocks.  At this point, the maximum
-	 * is not chosen to mean anything special.   XXXmiken
+	 * Validate the answer. Scan back to the tail of the log, or max iclog
+	 * bufs if that is further. Only a log in its first cycle has zeroed
+	 * blocks.
 	 */
-	num_scan_bblks = XLOG_TOTAL_REC_SHIFT(log);
-	ASSERT(num_scan_bblks <= INT_MAX);
-
-	if (last_blk < num_scan_bblks)
-		num_scan_bblks = last_blk;
+	num_scan_bblks = xlog_find_scan_blks(log, last_blk, 1, buffer,
+					     last_blk);
 	start_blk = last_blk - num_scan_bblks;
 
 	/*
@@ -1452,7 +1507,7 @@ xlog_find_zeroed(
 	 *                       ^ binary search ends here
 	 */
 	if ((error = xlog_find_verify_cycle(log, start_blk,
-					 (int)num_scan_bblks, 0, &new_blk)))
+					 num_scan_bblks, 0, &new_blk)))
 		goto out_free_buffer;
 	if (new_blk != -1)
 		last_blk = new_blk;
@@ -1461,6 +1516,7 @@ xlog_find_zeroed(
 	 * Potentially backup over partial log record write.  We don't need
 	 * to search the end of the log because we know it is zero.
 	 */
+	start_blk = max_t(xfs_daddr_t, 0, last_blk - XLOG_REC_SHIFT(log));
 	error = xlog_find_verify_log_record(log, start_blk, &last_blk, 0);
 	if (error == 1)
 		error = -EIO;

-- 
2.43.0

