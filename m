From: Daejun Park <daejun7.park@samsung.com>
Date: Fri, 25 Dec 2026 16:23:17 +0900
Subject: [PATCH 07/10] xfs: recover log records of different sizes
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261225-xfs-log-recovery-fixes-v1-7-7845129e2819@samsung.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798183391; l=8913;
 i=daejun7.park@samsung.com; s=20261006; h=from:subject:message-id;
 bh=7rC28Ko+zJTev/AhbpRGnKrDaucT9YF5thiIAMuRlFQ=;
 b=JNmw/xwcHuSaNtlLczMeshNAqqN+3iiXyti9cUCIhjCY23sb4rWJrH52Jnym/NAwFh4gTQeYs
 ARNW2P2VEb+BDoeNXpzxafIrFIUufhc36InZcgWMWmOS+LMsFAXWJa4
X-Developer-Key: i=daejun7.park@samsung.com; a=ed25519;
 pk=4yUfDqGRZTIj0Ik43z1GoMZRWCNm/rgX6uJuM9dtNIg=
X-Endpoint-Received: by B4 Relay for daejun7.park@samsung.com/20261006 with auth_id=1122
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Recovery uses the h_size of the tail record for the whole log. But a
mount after a crash can use another logbsize. After another crash,
recovery then drops fsynced data as a torn write, or the mount fails.

Use the h_size of each record. With some log stripe units, a record is
longer than that. Accept it if its header has a cycle number for each
block. Also accept the longer unmount record of an old mkfs.

Cc: <stable@vger.kernel.org>
Fixes: 1da177e4c3f4 ("Linux-2.6.12-rc2")
Signed-off-by: Daejun Park <daejun7.park@samsung.com>
---
The ASSERT(log->l_sectBBsize == 1) for v1 logs goes away with its branch.
mkfs.xfs makes no v1 log with larger sectors.

The "invalid iclog size" warning goes away with the fixup.

If the log stripe unit does not divide logbsize, the writer can make a
record that is longer than its h_size. If the record still fits its
header, which is possible with logbsize=16k, it is recovered now. I
tested that only with edited headers, because the writer also overruns
its buffer on such a log. If the record does not fit, its data is broken.
Recovery then drops it as a torn write, or fails the mount. The writer
needs its own fix.
---
 fs/xfs/xfs_log_recover.c | 158 +++++++++++++++++------------------------------
 1 file changed, 56 insertions(+), 102 deletions(-)

diff --git a/fs/xfs/xfs_log_recover.c b/fs/xfs/xfs_log_recover.c
index f3995b08f2..6457dcfece 100644
--- a/fs/xfs/xfs_log_recover.c
+++ b/fs/xfs/xfs_log_recover.c
@@ -2987,6 +2987,21 @@ xlog_valid_rec_header(
 	if (XFS_IS_CORRUPT(mp, hlen <= 0 || hlen > bufsize))
 		return -EFSCORRUPTED;
 
+	if (xfs_has_logv2(mp)) {
+		u32	h_size = be32_to_cpu(rhead->h_size);
+
+		/*
+		 * h_size gives the size of the header, which has to fit too.
+		 * With some log stripe units, a record is longer than h_size.
+		 * But the header needs a cycle number for each block, except
+		 * in the unmount record of an old mkfs.
+		 */
+		if (XFS_IS_CORRUPT(mp, h_size > bufsize ||
+			    (hlen > round_up(h_size, XLOG_HEADER_CYCLE_SIZE) &&
+			     rhead->h_num_logops != cpu_to_be32(1))))
+			return -EFSCORRUPTED;
+	}
+
 	if (XFS_IS_CORRUPT(mp, blkno > log->l_logBBsize || blkno > INT_MAX))
 		return -EFSCORRUPTED;
 
@@ -2994,40 +3009,40 @@ xlog_valid_rec_header(
 }
 
 /*
- * Read and check the header of the record at blk_no, which can wrap around the
- * physical end of the log.
+ * Read and check the header of the record at blk_no. The first block tells how
+ * many blocks the header has.
  */
 static int
 xlog_read_rec_header(
 	struct xlog		*log,
 	xfs_daddr_t		blk_no,
-	int			hblks,
-	int			h_size,
+	int			bufsize,
 	char			*hbp,
 	struct xlog_rec_header	**rhead)
 {
-	char			*offset = hbp;
-	int			split_hblks = 0;
+	char			*offset;
+	int			hblks, split_hblks;
 	int			error;
 
-	if (blk_no + hblks <= log->l_logBBsize) {
-		/* Read header in one read */
-		error = xlog_bread(log, blk_no, hblks, hbp, &offset);
-		if (error)
-			return error;
-	} else {
-		/* This LR is split across physical log end */
-		if (blk_no != log->l_logBBsize) {
-			/* some data before physical log end */
-			ASSERT(blk_no <= INT_MAX);
-			split_hblks = log->l_logBBsize - (int)blk_no;
-			ASSERT(split_hblks > 0);
-			error = xlog_bread(log, blk_no, split_hblks, hbp,
-					   &offset);
-			if (error)
-				return error;
-		}
+	error = xlog_bread(log, blk_no, 1, hbp, &offset);
+	if (error)
+		return error;
+	*rhead = (struct xlog_rec_header *)offset;
+	error = xlog_valid_rec_header(log, *rhead, blk_no, bufsize);
+	if (error)
+		return error;
+
+	hblks = xlog_logrec_hblks(log, *rhead);
+	if (hblks == 1)
+		return 0;
 
+	/* Check for header wrapping around physical end-of-log */
+	split_hblks = min_t(xfs_daddr_t, hblks, log->l_logBBsize - blk_no);
+	error = xlog_bread(log, blk_no, split_hblks, hbp, &offset);
+	if (error)
+		return error;
+	*rhead = (struct xlog_rec_header *)offset;
+	if (hblks > split_hblks) {
 		/*
 		 * Note: this black magic still works with large sector sizes
 		 * (non-512) only because:
@@ -3043,9 +3058,8 @@ xlog_read_rec_header(
 			return error;
 	}
 
-	*rhead = (struct xlog_rec_header *)offset;
-	return xlog_valid_rec_header(log, *rhead, split_hblks ? blk_no : 0,
-				     h_size);
+	/* The first block was read again. Check the copy that is used. */
+	return xlog_valid_rec_header(log, *rhead, blk_no, bufsize);
 }
 
 /*
@@ -3064,15 +3078,16 @@ xlog_do_recovery_pass(
 	int			pass,
 	xfs_daddr_t		*first_bad)	/* out: first bad log rec */
 {
+	const int		bufsize = BBTOB(XLOG_REC_SHIFT(log));
 	struct xlog_rec_header	*rhead;
 	xfs_daddr_t		blk_no, rblk_no;
 	xfs_daddr_t		rhead_blk;
 	char			*offset;
 	char			*hbp, *dbp;
-	int			error = 0, h_size, h_len;
+	int			error = 0;
 	int			error2 = 0;
 	int			bblks, split_bblks;
-	int			hblks = 1;
+	int			hblks;
 	int			i;
 	struct hlist_head	rhash[XLOG_RHASH_SIZE];
 	LIST_HEAD		(buffer_list);
@@ -3083,73 +3098,16 @@ xlog_do_recovery_pass(
 	for (i = 0; i < XLOG_RHASH_SIZE; i++)
 		INIT_HLIST_HEAD(&rhash[i]);
 
-	hbp = xlog_alloc_buffer(log, hblks);
-	if (!hbp)
-		return -ENOMEM;
-
 	/*
-	 * Read the header of the tail block and get the iclog buffer size from
-	 * h_size.  Use this to tell how many sectors make up the log header.
+	 * Size the buffers for the largest record the log can have. Records in
+	 * the same log can have different sizes, because a mount after a crash
+	 * can use another logbsize.
 	 */
-	if (xfs_has_logv2(log->l_mp)) {
-		/*
-		 * When using variable length iclogs, read first sector of
-		 * iclog header and extract the header size from it.  Get a
-		 * new hbp that is the correct size.
-		 */
-		error = xlog_bread(log, tail_blk, 1, hbp, &offset);
-		if (error)
-			goto bread_err1;
-
-		rhead = (struct xlog_rec_header *)offset;
-
-		/*
-		 * xfsprogs has a bug where record length is based on lsunit but
-		 * h_size (iclog size) is hardcoded to 32k. Now that we
-		 * unconditionally CRC verify the unmount record, this means the
-		 * log buffer can be too small for the record and cause an
-		 * overrun.
-		 *
-		 * Detect this condition here. Use lsunit for the buffer size as
-		 * long as this looks like the mkfs case. Otherwise, return an
-		 * error to avoid a buffer overrun.
-		 */
-		h_size = be32_to_cpu(rhead->h_size);
-		h_len = be32_to_cpu(rhead->h_len);
-		if (h_len > h_size && h_len <= log->l_mp->m_logbsize &&
-		    rhead->h_num_logops == cpu_to_be32(1)) {
-			xfs_warn(log->l_mp,
-		"invalid iclog size (%d bytes), using lsunit (%d bytes)",
-				 h_size, log->l_mp->m_logbsize);
-			h_size = log->l_mp->m_logbsize;
-		}
-
-		error = xlog_valid_rec_header(log, rhead, tail_blk, h_size);
-		if (error)
-			goto bread_err1;
-
-		/*
-		 * This open codes xlog_logrec_hblks so that we can reuse the
-		 * fixed up h_size value calculated above.  Without that we'd
-		 * still allocate the buffer based on the incorrect on-disk
-		 * size.
-		 */
-		if (h_size > XLOG_HEADER_CYCLE_SIZE &&
-		    (rhead->h_version & cpu_to_be32(XLOG_VERSION_2))) {
-			hblks = DIV_ROUND_UP(h_size, XLOG_HEADER_CYCLE_SIZE);
-			if (hblks > 1) {
-				kvfree(hbp);
-				hbp = xlog_alloc_buffer(log, hblks);
-				if (!hbp)
-					return -ENOMEM;
-			}
-		}
-	} else {
-		ASSERT(log->l_sectBBsize == 1);
-		h_size = XLOG_BIG_RECORD_BSIZE;
-	}
-
-	dbp = xlog_alloc_buffer(log, BTOBB(h_size));
+	hbp = xlog_alloc_buffer(log,
+			DIV_ROUND_UP(bufsize, XLOG_HEADER_CYCLE_SIZE));
+	if (!hbp)
+		return -ENOMEM;
+	dbp = xlog_alloc_buffer(log, BTOBB(bufsize));
 	if (!dbp) {
 		kvfree(hbp);
 		return -ENOMEM;
@@ -3163,11 +3121,12 @@ xlog_do_recovery_pass(
 		 * we can't do a sequential recovery.
 		 */
 		while (blk_no < log->l_logBBsize) {
-			error = xlog_read_rec_header(log, blk_no, hblks, h_size,
-						     hbp, &rhead);
+			error = xlog_read_rec_header(log, blk_no, bufsize, hbp,
+						     &rhead);
 			if (error)
 				goto bread_err2;
 
+			hblks = xlog_logrec_hblks(log, rhead);
 			bblks = (int)BTOBB(be32_to_cpu(rhead->h_len));
 			blk_no += hblks;
 
@@ -3239,14 +3198,10 @@ xlog_do_recovery_pass(
 
 	/* read first part of physical log */
 	while (blk_no < head_blk) {
-		error = xlog_bread(log, blk_no, hblks, hbp, &offset);
-		if (error)
-			goto bread_err2;
-
-		rhead = (struct xlog_rec_header *)offset;
-		error = xlog_valid_rec_header(log, rhead, blk_no, h_size);
+		error = xlog_read_rec_header(log, blk_no, bufsize, hbp, &rhead);
 		if (error)
 			goto bread_err2;
+		hblks = xlog_logrec_hblks(log, rhead);
 
 		/* blocks in data section */
 		bblks = (int)BTOBB(be32_to_cpu(rhead->h_len));
@@ -3266,7 +3221,6 @@ xlog_do_recovery_pass(
 
  bread_err2:
 	kvfree(dbp);
- bread_err1:
 	kvfree(hbp);
 
 	/*

-- 
2.43.0

