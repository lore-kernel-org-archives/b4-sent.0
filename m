From: Daejun Park <daejun7.park@samsung.com>
Date: Fri, 25 Dec 2026 16:23:12 +0900
Subject: [PATCH 02/10] xfs: fail the mount if the tail of a dirty log is at
 its head
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261225-xfs-log-recovery-fixes-v1-2-7845129e2819@samsung.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798183391; l=1714;
 i=daejun7.park@samsung.com; s=20261006; h=from:subject:message-id;
 bh=ZPHe1mTX3a/8wmt3E8oBNmIxj/X+JLP1PLCrF4Jxduw=;
 b=E2QjHb9W1FDr18mmTjayROJSAyEhqAO1sLU7yD4Wts6uoj+MPnxv6E2TJ2N2tPu1pGK8n4/Yc
 jOfadOWkd//DAMbi65srWg+pZl6E/2I2ooHIWjUbg1TBLKJwcS1uCGK
X-Developer-Key: i=daejun7.park@samsung.com; a=ed25519;
 pk=4yUfDqGRZTIj0Ik43z1GoMZRWCNm/rgX6uJuM9dtNIg=
X-Endpoint-Received: by B4 Relay for daejun7.park@samsung.com/20261006 with auth_id=1122
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Recovery can find the tail of a dirty log at its head, for example if
the log is full. It then takes the log as empty. On a read-only device,
the mount succeeds without the changes in the log. With a corrupt tail
LSN, this can happen on any device.

Fail the mount instead.

Cc: <stable@vger.kernel.org> # v4.5
Fixes: 1da177e4c3f4 ("Linux-2.6.12-rc2")
Signed-off-by: Daejun Park <daejun7.park@samsung.com>
---
 fs/xfs/xfs_log_recover.c | 15 +++++++--------
 1 file changed, 7 insertions(+), 8 deletions(-)

diff --git a/fs/xfs/xfs_log_recover.c b/fs/xfs/xfs_log_recover.c
index ea4292dfb6..ad7c8a0f4e 100644
--- a/fs/xfs/xfs_log_recover.c
+++ b/fs/xfs/xfs_log_recover.c
@@ -959,6 +959,13 @@ xlog_verify_tail(
 	if (*tail_blk != tmp_tail)
 		*tail_blk = tmp_tail;
 
+	/* A dirty log is not empty. */
+	if (XFS_IS_CORRUPT(log->l_mp, orig_tail == head_blk ||
+				      *tail_blk == head_blk)) {
+		error = -EFSCORRUPTED;
+		goto out;
+	}
+
 	/*
 	 * Run a CRC check from the tail to the head. We can't just check
 	 * MAX_ICLOGS records past the tail because the tail may point to stale
@@ -1085,17 +1092,9 @@ xlog_verify_head(
 		 * Reset the head block to the starting block of the first bad
 		 * log record and set the tail block based on the last good
 		 * record.
-		 *
-		 * Bail out if the updated head/tail match as this indicates
-		 * possible corruption outside of the acceptable
-		 * (XLOG_MAX_ICLOGS) range. This is a job for xfs_repair...
 		 */
 		*head_blk = first_bad;
 		*tail_blk = BLOCK_LSN(be64_to_cpu((*rhead)->h_tail_lsn));
-		if (*head_blk == *tail_blk) {
-			ASSERT(0);
-			return 0;
-		}
 	}
 	if (error)
 		return error;

-- 
2.43.0

