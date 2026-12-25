From: Daejun Park <daejun7.park@samsung.com>
Date: Fri, 25 Dec 2026 16:23:15 +0900
Subject: [PATCH 05/10] xfs: read all blocks of an unaligned log read
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261225-xfs-log-recovery-fixes-v1-5-7845129e2819@samsung.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798183391; l=922;
 i=daejun7.park@samsung.com; s=20261006; h=from:subject:message-id;
 bh=zjw3wYLJeo56+j9Z4A5mZSGSHEAOWF0LoYPFp/nlH00=;
 b=7opb/DSedurhtUJDjgaE8O8fOMmcJcxs24zmBvoUq72WYjbiBSV5KjnYeIUmwIKrys35b9Bkj
 hDyDzt+bSdIDQYlsuRyV0LPjhEkrltOTUZ7ZnfRKVQB3yrKyoIQk1Ge
X-Developer-Key: i=daejun7.park@samsung.com; a=ed25519;
 pk=4yUfDqGRZTIj0Ik43z1GoMZRWCNm/rgX6uJuM9dtNIg=
X-Endpoint-Received: by B4 Relay for daejun7.park@samsung.com/20261006 with auth_id=1122
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

xlog_do_io() rounds the start of a read down to a log sector, but does
not make the read longer by as much. The last blocks are then missing.
If a crash tears the first log sector of a record, recovery drops the
good record before it, too, and fsynced changes are lost.

Read these blocks, too.

Cc: <stable@vger.kernel.org>
Fixes: 1da177e4c3f4 ("Linux-2.6.12-rc2")
Signed-off-by: Daejun Park <daejun7.park@samsung.com>
---
 fs/xfs/xfs_log_recover.c | 1 +
 1 file changed, 1 insertion(+)

diff --git a/fs/xfs/xfs_log_recover.c b/fs/xfs/xfs_log_recover.c
index df7d543f13..c77d524dfc 100644
--- a/fs/xfs/xfs_log_recover.c
+++ b/fs/xfs/xfs_log_recover.c
@@ -133,6 +133,7 @@ xlog_do_io(
 		return -EFSCORRUPTED;
 	}
 
+	nbblks += blk_no & (log->l_sectBBsize - 1);
 	blk_no = round_down(blk_no, log->l_sectBBsize);
 	nbblks = round_up(nbblks, log->l_sectBBsize);
 	ASSERT(nbblks > 0);

-- 
2.43.0

