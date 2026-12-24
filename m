From: Daejun Park <daejun7.park@samsung.com>
Date: Thu, 24 Dec 2026 10:04:35 +0900
Subject: [PATCH 2/4] xfs: don't move the log tail past a checkpoint that is
 still being written
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261224-xfs-log-tail-v1-2-4d020fec59b8@samsung.com>
References: <20261224-xfs-log-tail-v1-0-4d020fec59b8@samsung.com>
In-Reply-To: <20261224-xfs-log-tail-v1-0-4d020fec59b8@samsung.com>
To: Carlos Maiolino <cem@kernel.org>, linux-xfs@vger.kernel.org
Cc: Dave Chinner <dgc@kernel.org>, "Darrick J. Wong" <djwong@kernel.org>, 
 Christoph Hellwig <hch@lst.de>, Long Li <leo.lilong@huawei.com>, 
 linux-kernel@vger.kernel.org, pdaejun@gmail.com, stable@vger.kernel.org, 
 Daejun Park <daejun7.park@samsung.com>
X-Mailer: b4 0.13.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798074273; l=2326;
 i=daejun7.park@samsung.com; s=20261006; h=from:subject:message-id;
 bh=/o47+I6oTim31OnUC/Hk7zJUFiX7s9EWv805gsNoUn0=;
 b=PVCxbYbmvOQi4c0tH3/sRU+4dbQJfRwjoKCqe1O5Gvr0IAgWzGwesRAyZL8rU0479U/8hLtzO
 EVGbxj6wtDuD23hjd443Xor9g3CLedNoww2Tmnccr/ufpNLWn2FoZfU
X-Developer-Key: i=daejun7.park@samsung.com; a=ed25519;
 pk=4yUfDqGRZTIj0Ik43z1GoMZRWCNm/rgX6uJuM9dtNIg=
X-Endpoint-Received: by B4 Relay for daejun7.park@samsung.com/20261006 with auth_id=1122
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Checkpoints overlap. If the AIL gets empty while a later checkpoint is
still being written, the log tail moves past the start of that
checkpoint. After a crash, recovery skips it without an error, and
fsynced changes are lost.

Don't move the tail of an empty AIL past the start of a later
checkpoint.

Fixes: 39823d0fac94 ("xfs: CIL work is serialised, not pipelined")
Cc: stable@vger.kernel.org # v5.15
Signed-off-by: Daejun Park <daejun7.park@samsung.com>
---
 fs/xfs/xfs_log_cil.c | 28 +++++++++++++++++++++++++++-
 1 file changed, 27 insertions(+), 1 deletion(-)

diff --git a/fs/xfs/xfs_log_cil.c b/fs/xfs/xfs_log_cil.c
index 55a3e6e8fb..07a4b4b851 100644
--- a/fs/xfs/xfs_log_cil.c
+++ b/fs/xfs/xfs_log_cil.c
@@ -799,6 +799,30 @@ xlog_cil_ail_insert_batch(
 	}
 }
 
+/*
+ * Return the log tail to use if the AIL gets empty after @ctx was inserted.
+ * Checkpoints overlap, so a later one can start before the commit record of
+ * @ctx. One without a start_lsn cannot, as it has not released its first iclog
+ * yet.
+ */
+static xfs_lsn_t
+xlog_cil_empty_ail_tail(
+	struct xfs_cil_ctx	*ctx)
+{
+	struct xfs_cil		*cil = ctx->cil;
+	struct xfs_cil_ctx	*next;
+	xfs_lsn_t		tail_lsn = ctx->commit_lsn;
+
+	spin_lock(&cil->xc_push_lock);
+	list_for_each_entry(next, &cil->xc_committing, committing) {
+		if (next->sequence > ctx->sequence && next->start_lsn &&
+		    XFS_LSN_CMP(next->start_lsn, tail_lsn) < 0)
+			tail_lsn = next->start_lsn;
+	}
+	spin_unlock(&cil->xc_push_lock);
+	return tail_lsn;
+}
+
 /*
  * Take the checkpoint's log vector chain of items and insert the attached log
  * items into the AIL. This uses bulk insertion techniques to minimise AIL lock
@@ -848,6 +872,7 @@ xlog_cil_ail_insert(
 	struct xfs_log_vec	*lv;
 	struct xfs_ail_cursor	cur;
 	xfs_lsn_t		old_head;
+	xfs_lsn_t		tail_lsn;
 	int			i = 0;
 
 	/*
@@ -949,9 +974,10 @@ xlog_cil_ail_insert(
 		xlog_cil_ail_insert_batch(ailp, &cur, log_items, i,
 				ctx->start_lsn);
 
+	tail_lsn = xlog_cil_empty_ail_tail(ctx);
 	spin_lock(&ailp->ail_lock);
 	xfs_trans_ail_cursor_done(&cur);
-	ailp->ail_tail_lsn = ctx->commit_lsn;
+	ailp->ail_tail_lsn = tail_lsn;
 	/* xfs_ail_update_finish() drops the ail_lock */
 	xfs_ail_update_finish(ailp, NULLCOMMITLSN);
 }

-- 
2.43.0

