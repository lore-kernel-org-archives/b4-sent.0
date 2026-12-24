From: Daejun Park <daejun7.park@samsung.com>
Date: Thu, 24 Dec 2026 10:04:37 +0900
Subject: [PATCH 4/4] xfs: don't log a tail lsn before its metadata is
 stable
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261224-xfs-log-tail-v1-4-4d020fec59b8@samsung.com>
References: <20261224-xfs-log-tail-v1-0-4d020fec59b8@samsung.com>
In-Reply-To: <20261224-xfs-log-tail-v1-0-4d020fec59b8@samsung.com>
To: Carlos Maiolino <cem@kernel.org>, linux-xfs@vger.kernel.org
Cc: Dave Chinner <dgc@kernel.org>, "Darrick J. Wong" <djwong@kernel.org>, 
 Christoph Hellwig <hch@lst.de>, Long Li <leo.lilong@huawei.com>, 
 linux-kernel@vger.kernel.org, pdaejun@gmail.com, stable@vger.kernel.org, 
 Daejun Park <daejun7.park@samsung.com>
X-Mailer: b4 0.13.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798074273; l=4038;
 i=daejun7.park@samsung.com; s=20261006; h=from:subject:message-id;
 bh=GXxkkUvRqsuDsI4Yhw5kBFRsqXAZL6B8sf61w2sXRXQ=;
 b=zpQd/ZWs/SWT4MVgnuI17pS4J9vjzanY659CnKbr5mfku23mmcpmp2lpOOpa2AdmpHFlv6G3H
 OPWGdRA60rMBd41tL7SyN7auSG03HoZS9XAkx5nEWfamKsIgoiNQV3g
X-Developer-Key: i=daejun7.park@samsung.com; a=ed25519;
 pk=4yUfDqGRZTIj0Ik43z1GoMZRWCNm/rgX6uJuM9dtNIg=
X-Endpoint-Received: by B4 Relay for daejun7.park@samsung.com/20261006 with auth_id=1122
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Recovery starts at the tail lsn of the last log record it finds. An
iclog can log a new tail without a flush of the metadata behind it. A
power failure then loses that metadata, and recovery does not replay it.

If an iclog does not flush the metadata, log the newest tail that a
completed flush covers. The previous patch keeps the log behind that
older tail from being overwritten.

Fixes: eef983ffeae7 ("xfs: journal IO cache flush reductions")
Fixes: fe8b1951cd81 ("xfs: optimize cache flushing for CIL commits on multi-device file systems")
Cc: stable@vger.kernel.org # v5.14
Signed-off-by: Daejun Park <daejun7.park@samsung.com>
---
 fs/xfs/xfs_log.c      | 22 ++++++++++++++++++----
 fs/xfs/xfs_log_priv.h |  4 +++-
 2 files changed, 21 insertions(+), 5 deletions(-)

diff --git a/fs/xfs/xfs_log.c b/fs/xfs/xfs_log.c
index 935472fc38..8113ed9d9d 100644
--- a/fs/xfs/xfs_log.c
+++ b/fs/xfs/xfs_log.c
@@ -491,6 +491,9 @@ xlog_lowest_logged_tail(
 }
 
 /*
+ * Recovery starts at the tail of the last iclog it finds. Only log a tail if
+ * this iclog, or one that has completed, flushed the metadata behind it.
+ *
  * Flush early enough that recovery finds a newer tail before the oldest one is
  * overwritten. If the log is too full for that, xlog_verify_tail() skips the
  * overwritten log buffers, and needs the metadata behind the new tail to be
@@ -503,6 +506,8 @@ xlog_iclog_check_tail(
 {
 	struct xfs_mount	*mp = log->l_mp;
 	xfs_lsn_t		head_lsn = be64_to_cpu(iclog->ic_header->h_lsn);
+	xfs_lsn_t		tail_lsn =
+				be64_to_cpu(iclog->ic_header->h_tail_lsn);
 	unsigned int		flush = XLOG_ICL_NEED_FLUSH;
 
 	/*
@@ -519,6 +524,9 @@ xlog_iclog_check_tail(
 	iclog->ic_stable_tail_lsn = NULLCOMMITLSN;
 	if (iclog->ic_flags & (flush | XLOG_ICL_NEED_FLUSH))
 		iclog->ic_stable_tail_lsn = xlog_lowest_logged_tail(log);
+	else if (XFS_LSN_CMP(log->l_flushed_tail_lsn, tail_lsn) < 0)
+		iclog->ic_header->h_tail_lsn =
+				cpu_to_be64(log->l_flushed_tail_lsn);
 }
 
 /*
@@ -535,9 +543,9 @@ xlog_iclog_check_tail(
  *
  * Hence if NEED_FUA is set and the current iclog tail lsn is empty, write the
  * current tail into iclog. Once the iclog tail is set, future operations must
- * not modify it, otherwise they potentially violate ordering constraints for
- * the checkpoint commit that wrote the initial tail lsn value. The tail lsn in
- * the iclog will get zeroed on activation of the iclog after sync, so we
+ * not move it forward, otherwise they potentially violate ordering constraints
+ * for the checkpoint commit that wrote the initial tail lsn value. The tail lsn
+ * in the iclog will get zeroed on activation of the iclog after sync, so we
  * always capture the tail lsn on the iclog on the first NEED_FUA release
  * regardless of the number of active reference counts on this iclog.
  */
@@ -2645,8 +2653,14 @@ xlog_state_done_syncing(
 	if (!xlog_is_shutdown(log)) {
 		ASSERT(iclog->ic_state == XLOG_STATE_SYNCING);
 		iclog->ic_state = XLOG_STATE_DONE_SYNC;
-		if (iclog->ic_stable_tail_lsn != NULLCOMMITLSN)
+		if (iclog->ic_stable_tail_lsn != NULLCOMMITLSN) {
+			xfs_lsn_t	lsn;
+
+			lsn = be64_to_cpu(iclog->ic_header->h_tail_lsn);
 			log->l_stable_tail_lsn = iclog->ic_stable_tail_lsn;
+			if (XFS_LSN_CMP(lsn, log->l_flushed_tail_lsn) > 0)
+				log->l_flushed_tail_lsn = lsn;
+		}
 	}
 
 	/*
diff --git a/fs/xfs/xfs_log_priv.h b/fs/xfs/xfs_log_priv.h
index f427807b41..a45c7b7a7d 100644
--- a/fs/xfs/xfs_log_priv.h
+++ b/fs/xfs/xfs_log_priv.h
@@ -449,7 +449,9 @@ struct xlog {
 	int			l_prev_block;   /* previous logical log block */
 
 	xfs_lsn_t		l_done_tail_lsn; /* tail in last done iclog */
-	xfs_lsn_t		l_stable_tail_lsn; /* oldest recoverable tail */
+	xfs_lsn_t		l_flushed_tail_lsn; /* newest flushed tail */
+	/* oldest recoverable tail, never newer than l_flushed_tail_lsn */
+	xfs_lsn_t		l_stable_tail_lsn;
 
 	/*
 	 * l_tail_lsn is atomic so it can be set and read without needing to

-- 
2.43.0

