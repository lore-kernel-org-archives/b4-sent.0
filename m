From: Daejun Park <daejun7.park@samsung.com>
Date: Fri, 25 Dec 2026 16:23:20 +0900
Subject: [PATCH 10/10] xfs: clear all stale log blocks that recovery finds
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261225-xfs-log-recovery-fixes-v1-10-7845129e2819@samsung.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798183391; l=3692;
 i=daejun7.park@samsung.com; s=20261006; h=from:subject:message-id;
 bh=yhH8RMrHkpjKD2+fHrDale6HrF//2fPZCTbnMGEfI64=;
 b=MptWYZDuCWCeyrbLidxjiWZAw1Vq8/qgaHEUUAJsDQVFmdi8RTl+9pRuxywny5IlGog9dVyNM
 OWDESqPFDrkCrZbn1NVWGZwhHQEFQfvp+S9uMwzminaqKZf64zGWgIe
X-Developer-Key: i=daejun7.park@samsung.com; a=ed25519;
 pk=4yUfDqGRZTIj0Ik43z1GoMZRWCNm/rgX6uJuM9dtNIg=
X-Endpoint-Received: by B4 Relay for daejun7.park@samsung.com/20261006 with auth_id=1122
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Recovery clears the blocks past the head, so that another recovery never
replays the newer records there. It stops after 2 MiB or at the old
tail, even if it has moved the tail forward.

Clear all stale blocks that the tail check found. Look for them past a
clean log, too, because a crash soon after a mount can leave them there.

Cc: <stable@vger.kernel.org> # v4.14
Fixes: 4a4f66eac468 ("xfs: fix log recovery corruption error due to tail overwrite")
Fixes: eef983ffeae7 ("xfs: journal IO cache flush reductions")
Signed-off-by: Daejun Park <daejun7.park@samsung.com>
---
 fs/xfs/xfs_log_recover.c | 34 +++++++++++++++++++++++-----------
 1 file changed, 23 insertions(+), 11 deletions(-)

diff --git a/fs/xfs/xfs_log_recover.c b/fs/xfs/xfs_log_recover.c
index 91ef765e63..9341da860e 100644
--- a/fs/xfs/xfs_log_recover.c
+++ b/fs/xfs/xfs_log_recover.c
@@ -38,7 +38,8 @@ xlog_find_zeroed(
 STATIC int
 xlog_clear_stale_blocks(
 	struct xlog	*,
-	xfs_lsn_t);
+	xfs_lsn_t,
+	int);
 STATIC int
 xlog_do_recovery_pass(
         struct xlog *, xfs_daddr_t, xfs_daddr_t, int, xfs_daddr_t *);
@@ -1424,6 +1425,14 @@ xlog_find_tail(
 	if (error)
 		goto done;
 
+	/*
+	 * Look for stale blocks when the in-core head is set, because that
+	 * tells which blocks are stale.
+	 */
+	error = xlog_find_stale_blocks(log, *head_blk, &stale_blks);
+	if (error)
+		goto done;
+
 	/*
 	 * Verify the log head if the log is not clean (e.g., we have anything
 	 * but an unmount record at the head). This uses CRC verification to
@@ -1437,10 +1446,6 @@ xlog_find_tail(
 	if (!clean) {
 		xfs_daddr_t	orig_head = *head_blk;
 
-		error = xlog_find_stale_blocks(log, *head_blk, &stale_blks);
-		if (error)
-			goto done;
-
 		/* keep the head check out of the stale blocks */
 		error = xlog_skip_stale_blocks(log, *head_blk, tail_blk,
 					       stale_blks);
@@ -1504,7 +1509,7 @@ xlog_find_tail(
 	 * We can't recover this device anyway, so it won't matter.
 	 */
 	if (!xfs_readonly_buftarg(log->l_targ))
-		error = xlog_clear_stale_blocks(log, tail_lsn);
+		error = xlog_clear_stale_blocks(log, tail_lsn, stale_blks);
 
 done:
 	kvfree(buffer);
@@ -1662,11 +1667,13 @@ xlog_write_log_records(
 
 	/*
 	 * Greedily allocate a buffer big enough to handle the full
-	 * range of basic blocks to be written.  If that fails, try
-	 * a smaller size.  We need to be able to write at least a
-	 * log sector, or we're out of luck.
+	 * range of basic blocks to be written, but not more than for
+	 * max iclog bufs. If that fails, try a smaller size. We need
+	 * to be able to write at least a log sector, or we're out of
+	 * luck.
 	 */
-	bufblks = roundup_pow_of_two(blocks);
+	bufblks = roundup_pow_of_two(min_t(int, blocks,
+					   XLOG_TOTAL_REC_SHIFT(log)));
 	while (bufblks > log->l_logBBsize)
 		bufblks >>= 1;
 	while (!(buffer = xlog_alloc_buffer(log, bufblks))) {
@@ -1731,7 +1738,8 @@ xlog_write_log_records(
 STATIC int
 xlog_clear_stale_blocks(
 	struct xlog	*log,
-	xfs_lsn_t	tail_lsn)
+	xfs_lsn_t	tail_lsn,
+	int		stale_blks)
 {
 	int		tail_cycle, head_cycle;
 	int		tail_block, head_block;
@@ -1792,8 +1800,12 @@ xlog_clear_stale_blocks(
 	 * We take the smaller so that we don't overwrite the tail and
 	 * we don't waste all day writing from the head to the tail
 	 * for no reason.
+	 *
+	 * But clear all stale blocks that were found. If they reach over this
+	 * tail, recovery starts past them.
 	 */
 	max_distance = min(max_distance, tail_distance);
+	max_distance = max(max_distance, stale_blks);
 
 	if ((head_block + max_distance) <= log->l_logBBsize) {
 		/*

-- 
2.43.0

