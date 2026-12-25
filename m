From: Daejun Park <daejun7.park@samsung.com>
Date: Fri, 25 Dec 2026 16:23:16 +0900
Subject: [PATCH 06/10] xfs: factor out reading a log record header
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261225-xfs-log-recovery-fixes-v1-6-7845129e2819@samsung.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798183391; l=4881;
 i=daejun7.park@samsung.com; s=20261006; h=from:subject:message-id;
 bh=0mOL6bSIAgsnY4xDMoN0O7O6cgXjuRhKZZeek4+H6RE=;
 b=v6FgwlPwIGz43tqPVHknIlKrG1GRSeSdkvD8pnFWBEO6pX3ex7ie3fD7Ub3xoY+MZS0yQCNKM
 6I9fZ40fagHBR1uX+MLHQCIJjLnLZtMOWM05/oXwu+riMN6yJQepLqn
X-Developer-Key: i=daejun7.park@samsung.com; a=ed25519;
 pk=4yUfDqGRZTIj0Ik43z1GoMZRWCNm/rgX6uJuM9dtNIg=
X-Endpoint-Received: by B4 Relay for daejun7.park@samsung.com/20261006 with auth_id=1122
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Recovery reads a record header that wraps around the end of the log in
two parts. Move that into a helper. The next patch uses it for every
header.

Drop the assert on wrapped_hblks, which was always true there. No
functional change.

Cc: <stable@vger.kernel.org> # needed by the next patch
Signed-off-by: Daejun Park <daejun7.park@samsung.com>
---
 fs/xfs/xfs_log_recover.c | 108 +++++++++++++++++++++++++----------------------
 1 file changed, 58 insertions(+), 50 deletions(-)

diff --git a/fs/xfs/xfs_log_recover.c b/fs/xfs/xfs_log_recover.c
index c77d524dfc..f3995b08f2 100644
--- a/fs/xfs/xfs_log_recover.c
+++ b/fs/xfs/xfs_log_recover.c
@@ -2993,6 +2993,61 @@ xlog_valid_rec_header(
 	return 0;
 }
 
+/*
+ * Read and check the header of the record at blk_no, which can wrap around the
+ * physical end of the log.
+ */
+static int
+xlog_read_rec_header(
+	struct xlog		*log,
+	xfs_daddr_t		blk_no,
+	int			hblks,
+	int			h_size,
+	char			*hbp,
+	struct xlog_rec_header	**rhead)
+{
+	char			*offset = hbp;
+	int			split_hblks = 0;
+	int			error;
+
+	if (blk_no + hblks <= log->l_logBBsize) {
+		/* Read header in one read */
+		error = xlog_bread(log, blk_no, hblks, hbp, &offset);
+		if (error)
+			return error;
+	} else {
+		/* This LR is split across physical log end */
+		if (blk_no != log->l_logBBsize) {
+			/* some data before physical log end */
+			ASSERT(blk_no <= INT_MAX);
+			split_hblks = log->l_logBBsize - (int)blk_no;
+			ASSERT(split_hblks > 0);
+			error = xlog_bread(log, blk_no, split_hblks, hbp,
+					   &offset);
+			if (error)
+				return error;
+		}
+
+		/*
+		 * Note: this black magic still works with large sector sizes
+		 * (non-512) only because:
+		 * - we increased the buffer size originally by 1 sector giving
+		 *   us enough extra space for the second read;
+		 * - the log start is guaranteed to be sector aligned;
+		 * - we read the log end (LR header start) _first_, then the log
+		 *   start (LR header end) - order is important.
+		 */
+		error = xlog_bread_noalign(log, 0, hblks - split_hblks,
+				offset + BBTOB(split_hblks));
+		if (error)
+			return error;
+	}
+
+	*rhead = (struct xlog_rec_header *)offset;
+	return xlog_valid_rec_header(log, *rhead, split_hblks ? blk_no : 0,
+				     h_size);
+}
+
 /*
  * Read the log from tail to head and process the log records found.
  * Handle the two cases where the tail and head are in the same cycle
@@ -3017,7 +3072,7 @@ xlog_do_recovery_pass(
 	int			error = 0, h_size, h_len;
 	int			error2 = 0;
 	int			bblks, split_bblks;
-	int			hblks = 1, split_hblks, wrapped_hblks;
+	int			hblks = 1;
 	int			i;
 	struct hlist_head	rhash[XLOG_RHASH_SIZE];
 	LIST_HEAD		(buffer_list);
@@ -3108,54 +3163,8 @@ xlog_do_recovery_pass(
 		 * we can't do a sequential recovery.
 		 */
 		while (blk_no < log->l_logBBsize) {
-			/*
-			 * Check for header wrapping around physical end-of-log
-			 */
-			offset = hbp;
-			split_hblks = 0;
-			wrapped_hblks = 0;
-			if (blk_no + hblks <= log->l_logBBsize) {
-				/* Read header in one read */
-				error = xlog_bread(log, blk_no, hblks, hbp,
-						   &offset);
-				if (error)
-					goto bread_err2;
-			} else {
-				/* This LR is split across physical log end */
-				if (blk_no != log->l_logBBsize) {
-					/* some data before physical log end */
-					ASSERT(blk_no <= INT_MAX);
-					split_hblks = log->l_logBBsize - (int)blk_no;
-					ASSERT(split_hblks > 0);
-					error = xlog_bread(log, blk_no,
-							   split_hblks, hbp,
-							   &offset);
-					if (error)
-						goto bread_err2;
-				}
-
-				/*
-				 * Note: this black magic still works with
-				 * large sector sizes (non-512) only because:
-				 * - we increased the buffer size originally
-				 *   by 1 sector giving us enough extra space
-				 *   for the second read;
-				 * - the log start is guaranteed to be sector
-				 *   aligned;
-				 * - we read the log end (LR header start)
-				 *   _first_, then the log start (LR header end)
-				 *   - order is important.
-				 */
-				wrapped_hblks = hblks - split_hblks;
-				error = xlog_bread_noalign(log, 0,
-						wrapped_hblks,
-						offset + BBTOB(split_hblks));
-				if (error)
-					goto bread_err2;
-			}
-			rhead = (struct xlog_rec_header *)offset;
-			error = xlog_valid_rec_header(log, rhead,
-					split_hblks ? blk_no : 0, h_size);
+			error = xlog_read_rec_header(log, blk_no, hblks, h_size,
+						     hbp, &rhead);
 			if (error)
 				goto bread_err2;
 
@@ -3184,7 +3193,6 @@ xlog_do_recovery_pass(
 				if (blk_no != log->l_logBBsize) {
 					/* some data is before the physical
 					 * end of log */
-					ASSERT(!wrapped_hblks);
 					ASSERT(blk_no <= INT_MAX);
 					split_bblks =
 						log->l_logBBsize - (int)blk_no;

-- 
2.43.0

