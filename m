From: Daejun Park <daejun7.park@samsung.com>
Date: Fri, 25 Dec 2026 16:23:13 +0900
Subject: [PATCH 03/10] xfs: fail the mount if the last log record contains
 its own tail
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261225-xfs-log-recovery-fixes-v1-3-7845129e2819@samsung.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798183391; l=2266;
 i=daejun7.park@samsung.com; s=20261006; h=from:subject:message-id;
 bh=FGI50vRBocKl8ccd+2+LLlkQoYJV8r2IaFIvSH4iSvg=;
 b=I7qAoyGCK1oEwwds47kIGfQBI9Z24jMND1007dLI7dNTwFP2ORFGFPR51Y8KT+06qk44RPa55
 lWXQwYdSe/sCUR/vSXwHgWi7bFbsE9sLB+7MnzzWkVWlpShfB8arLVw
X-Developer-Key: i=daejun7.park@samsung.com; a=ed25519;
 pk=4yUfDqGRZTIj0Ik43z1GoMZRWCNm/rgX6uJuM9dtNIg=
X-Endpoint-Received: by B4 Relay for daejun7.park@samsung.com/20261006 with auth_id=1122
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

If the last log record contains its own tail, the check for torn writes
finds no record and starts at an uninitialized block number. Recovery
can then drop good records, and fsynced changes are lost.

A kernel can write such a record when the log is nearly full.

Fail the mount instead.

Reported-by: syzbot+b7dfbed0c6c2b5e9fd34@syzkaller.appspotmail.com
Closes: https://syzkaller.appspot.com/bug?extid=b7dfbed0c6c2b5e9fd34
Suggested-by: Edward Adam Davis <eadavis@qq.com>
Cc: <stable@vger.kernel.org> # v4.5
Fixes: 7088c4136fa1 ("xfs: detect and trim torn writes during log recovery")
Signed-off-by: Daejun Park <daejun7.park@samsung.com>
---
cc9af5e461ea ("xfs: use null daddr for unset first bad log block") closed
this syzbot report. But it set first_bad, and the report is about
tmp_rhead_blk.

Edward posted this check in April, and Brian asked what such a log looks
like [1]. An iclog takes its tail LSN, and then later checkpoints fill the
rest of it. Without the check, the mount fails later, or recovery takes a
wrong head and loses changes.

I saw such records from a running kernel on 2 MiB and 3 MiB logs with
logbsize=256k. In my crash states, the base kernel failed the same mounts
as this patch. The writer needs its own fix.

[1] https://lore.kernel.org/r/adO_Rm7EN4vwWaYX@bfoster
---
 fs/xfs/xfs_log_recover.c | 9 ++++++---
 1 file changed, 6 insertions(+), 3 deletions(-)

diff --git a/fs/xfs/xfs_log_recover.c b/fs/xfs/xfs_log_recover.c
index ad7c8a0f4e..f35d6d8e18 100644
--- a/fs/xfs/xfs_log_recover.c
+++ b/fs/xfs/xfs_log_recover.c
@@ -1048,12 +1048,15 @@ xlog_verify_head(
 	tmp_buffer = xlog_alloc_buffer(log, 1);
 	if (!tmp_buffer)
 		return -ENOMEM;
-	error = xlog_rseek_logrec_hdr(log, *head_blk, *tail_blk,
+	found = xlog_rseek_logrec_hdr(log, *head_blk, *tail_blk,
 				      XLOG_MAX_ICLOGS, tmp_buffer,
 				      &tmp_rhead_blk, &tmp_rhead, &tmp_wrapped);
 	kvfree(tmp_buffer);
-	if (error < 0)
-		return error;
+	if (found < 0)
+		return found;
+	/* No header from tail to head: the last record contains its tail. */
+	if (XFS_IS_CORRUPT(log->l_mp, !found))
+		return -EFSCORRUPTED;
 
 	/*
 	 * Now run a CRC verification pass over the records starting at the

-- 
2.43.0

