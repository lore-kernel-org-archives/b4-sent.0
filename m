From: Daejun Park <daejun7.park@samsung.com>
Date: Fri, 25 Dec 2026 16:23:11 +0900
Subject: [PATCH 01/10] xfs: never replay a log record that is newer than
 the head
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261225-xfs-log-recovery-fixes-v1-1-7845129e2819@samsung.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798183391; l=1109;
 i=daejun7.park@samsung.com; s=20261006; h=from:subject:message-id;
 bh=6jagJgGpXQf8v6oi8ZRLB0q6OfmaE4lmmt4zXx3mEN4=;
 b=jZoz9S7pVUmeRTgBzjhbIG3zc09/s7X4M2sTJzhYymmjKlMdbHntl3GJPuvh9N/4nfXe5SRMc
 itAv+i90oTHC2L8BRZoHYGkElXno98+pF6qlRbR/izgJ1DWcPsl77AQ
X-Developer-Key: i=daejun7.park@samsung.com; a=ed25519;
 pk=4yUfDqGRZTIj0Ik43z1GoMZRWCNm/rgX6uJuM9dtNIg=
X-Endpoint-Received: by B4 Relay for daejun7.park@samsung.com/20261006 with auth_id=1122
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

If a crash loses a log write, the records after it stay past the head,
and can cover the tail of the last good record. If recovery reads them,
it replays changes without the ones that they depend on. That corrupts
metadata.

Fail the mount instead.

Cc: <stable@vger.kernel.org>
Fixes: 1da177e4c3f4 ("Linux-2.6.12-rc2")
Signed-off-by: Daejun Park <daejun7.park@samsung.com>
---
 fs/xfs/xfs_log_recover.c | 6 ++++++
 1 file changed, 6 insertions(+)

diff --git a/fs/xfs/xfs_log_recover.c b/fs/xfs/xfs_log_recover.c
index b370346302..ea4292dfb6 100644
--- a/fs/xfs/xfs_log_recover.c
+++ b/fs/xfs/xfs_log_recover.c
@@ -2926,6 +2926,12 @@ xlog_recover_process(
 		return 0;
 	}
 
+	/* Never replay a record that is newer than the head. */
+	if (XFS_IS_CORRUPT(log->l_mp, XFS_LSN_CMP(be64_to_cpu(rhead->h_lsn),
+			   xlog_assign_lsn(log->l_curr_cycle,
+					   log->l_curr_block)) >= 0))
+		return -EFSCORRUPTED;
+
 	/*
 	 * We're in the normal recovery path. Issue a warning if and only if the
 	 * CRC in the header is non-zero. This is an advisory warning and the

-- 
2.43.0

