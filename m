From: Daejun Park <daejun7.park@samsung.com>
Date: Fri, 25 Dec 2026 16:23:14 +0900
Subject: [PATCH 04/10] xfs: fix clearing of an unaligned stale log block
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261225-xfs-log-recovery-fixes-v1-4-7845129e2819@samsung.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798183391; l=3578;
 i=daejun7.park@samsung.com; s=20261006; h=from:subject:message-id;
 bh=zmZW4GJFK624129rKLKl5a3qxRK3E7kmdx/rgEt4Ksw=;
 b=+gxa+Teg60EtpbxzVS2tIkYojA0HjDwOKmFKyicKeDU38pz32/s/Cvbszk97OU06cUOup7bkg
 U4fEkiBFnxyBEq0Ldv2pppFZN+IzsQA8Hmw5enirtkSNw2mFJtN8XPD
X-Developer-Key: i=daejun7.park@samsung.com; a=ed25519;
 pk=4yUfDqGRZTIj0Ik43z1GoMZRWCNm/rgX6uJuM9dtNIg=
X-Endpoint-Received: by B4 Relay for daejun7.park@samsung.com/20261006 with auth_id=1122
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

If the log head is not aligned to a log sector, recovery clears the
wrong blocks past it. It leaves stale blocks behind, writes wrong block
numbers and can overwrite the tail. Commit 52a8a1ba883d ("xfs: fix
undersized l_iclog_roundoff values") describes such logs.

Write whole log sectors, and first read the blocks in them that must not
change.

Cc: <stable@vger.kernel.org>
Fixes: 1da177e4c3f4 ("Linux-2.6.12-rc2")
Signed-off-by: Daejun Park <daejun7.park@samsung.com>
---
No released mkfs.xfs makes such a log. I made some by lowering the log
sector size in the superblock. On the base kernel, recovery wrote a wrong
block number into most of the blocks that it cleared. With the next patch
but without this one, some of these logs did not mount anymore.
---
 fs/xfs/xfs_log_recover.c | 54 ++++++++++++++++++------------------------------
 1 file changed, 20 insertions(+), 34 deletions(-)

diff --git a/fs/xfs/xfs_log_recover.c b/fs/xfs/xfs_log_recover.c
index f35d6d8e18..df7d543f13 100644
--- a/fs/xfs/xfs_log_recover.c
+++ b/fs/xfs/xfs_log_recover.c
@@ -1512,12 +1512,11 @@ xlog_write_log_records(
 {
 	char		*offset;
 	char		*buffer;
-	int		balign, ealign;
 	int		sectbb = log->l_sectBBsize;
 	int		end_block = start_block + blocks;
 	int		bufblks;
 	int		error = 0;
-	int		i, j = 0;
+	int		i;
 
 	/*
 	 * Greedily allocate a buffer big enough to handle the full
@@ -1534,52 +1533,39 @@ xlog_write_log_records(
 			return -ENOMEM;
 	}
 
-	/* We may need to do a read at the start to fill in part of
-	 * the buffer in the starting sector not covered by the first
-	 * write below.
-	 */
-	balign = round_down(start_block, sectbb);
-	if (balign != start_block) {
-		error = xlog_bread_noalign(log, start_block, 1, buffer);
-		if (error)
-			goto out_free_buffer;
-
-		j = start_block - balign;
-	}
-
-	for (i = start_block; i < end_block; i += bufblks) {
-		int		bcount, endcount;
-
-		bcount = min(bufblks, end_block - start_block);
-		endcount = bcount - j;
+	while (start_block < end_block) {
+		int		stop = min(start_block + bufblks, end_block);
+		int		balign = round_down(start_block, sectbb);
+		int		ealign = round_down(stop, sectbb);
 
-		/* We may need to do a read at the end to fill in part of
-		 * the buffer in the final sector not covered by the write.
-		 * If this is the same sector as the above read, skip it.
+		/*
+		 * We write whole log sectors. Read the first and the last one
+		 * if they have blocks that must not change.
 		 */
-		ealign = round_down(end_block, sectbb);
-		if (j == 0 && (start_block + endcount > ealign)) {
+		if (balign != start_block) {
+			error = xlog_bread_noalign(log, balign, sectbb, buffer);
+			if (error)
+				break;
+		}
+		if (ealign != stop) {
 			error = xlog_bread_noalign(log, ealign, sectbb,
-					buffer + BBTOB(ealign - start_block));
+					buffer + BBTOB(ealign - balign));
 			if (error)
 				break;
-
 		}
 
 		offset = buffer + xlog_align(log, start_block);
-		for (; j < endcount; j++) {
-			xlog_add_record(log, offset, cycle, i+j,
-					tail_cycle, tail_block);
+		for (i = start_block; i < stop; i++) {
+			xlog_add_record(log, offset, cycle, i, tail_cycle,
+					tail_block);
 			offset += BBSIZE;
 		}
-		error = xlog_bwrite(log, start_block, endcount, buffer);
+		error = xlog_bwrite(log, balign, stop - balign, buffer);
 		if (error)
 			break;
-		start_block += endcount;
-		j = 0;
+		start_block = stop;
 	}
 
-out_free_buffer:
 	kvfree(buffer);
 	return error;
 }

-- 
2.43.0

