From: Athira Palliprath <palliprath@chromium.org>
Date: Sat, 19 Dec 2026 06:33:20 +0000
Subject: [PATCH v3 3/3] mmc: block: Reset card before final CQE recovery
 retry
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261219-cqe-recovery-fix-v3-3-936ad520277c@chromium.org>
References: <20261219-cqe-recovery-fix-v3-0-936ad520277c@chromium.org>
In-Reply-To: <20261219-cqe-recovery-fix-v3-0-936ad520277c@chromium.org>
To: Adrian Hunter <adrian.hunter@intel.com>, 
 Ritesh Harjani <ritesh.list@gmail.com>, Ulf Hansson <ulfh@kernel.org>
Cc: linux-mmc@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Athira Palliprath <palliprath@chromium.org>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797662005; l=5275;
 i=palliprath@chromium.org; h=from:subject:message-id;
 bh=V7d6PHNwLj6DrJKvosICNi0oA7mDkhpRBCBqifgucJw=;
 b=KGN2fi7reU9E6Q+7apphzzsaOfvbcwpDxH0PqWpAKV7vQEvdtteCcxUtVC+mu+XFh28O3ZPlz
 H/C1dUX4ENTCOZ9xg+lzIQIfWjE/BLQ+RITurZNeqzF8XEPnuRamKAJ
X-Developer-Key: i=palliprath@chromium.org; a=ed25519;
 pk=tumKET4w5oWCmHTf0TugEzwRThbeZ+jP/wMfBOM/w9U=
X-Endpoint-Received: by B4 Relay for palliprath@chromium.org/default with auth_id=1651
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Unlike non-CQE mmc_blk_mq_rw_recovery(), which explicitly performs
mmc_blk_reset() before the final retry, CQE recovery retries
MMC_CQE_RETRIES times and ends the request with BLK_STS_IOERR without
ever calling mmc_hw_reset() as long as CMD48 (which ignores CRC)
succeeds.

Mark mq->cqe_reset_needed in mmc_blk_cqe_complete_rq() when a failing
data request (mrq->data != NULL) is requeued for its final retry during
CQE recovery, so mmc_blk_cqe_recovery() executes mmc_blk_reset() before
dispatching the last attempt. Exclude DCMD requests (such as
REQ_OP_FLUSH, where mrq->data == NULL) so a failed cache flush cannot
trigger a reset that discards volatile write cache and lets the final
retry complete with BLK_STS_OK.

Pass an explicit in_recovery flag to mmc_blk_cqe_complete_rq() so
softirq completions via mmc_blk_mq_complete() do not race with
mq->in_recovery or mq->cqe_reset_needed toggled by recovery work.

Also move mmc_blk_reset_success(mq->blkdata, MMC_BLK_CQE_RECOVERY) out
of mmc_blk_cqe_recovery() and into successful non-recovery CQE
completions (under mq->lock, gated on !mq->recovery_needed and
!host->hsq_enabled). Previously,
commit a051246b786a ("mmc: block: Fix CQE recovery reset success")
cleared MMC_BLK_CQE_RECOVERY unconditionally when resets only ran on
mmc_cqe_recovery() errors; clearing it only after a successful CQE
completion preserves reset throttling now that retry exhaustion can
trigger mmc_blk_reset().

Signed-off-by: Athira Palliprath <palliprath@chromium.org>
---
 drivers/mmc/core/block.c | 22 +++++++++++++++-------
 drivers/mmc/core/queue.h |  1 +
 2 files changed, 16 insertions(+), 7 deletions(-)

diff --git a/drivers/mmc/core/block.c b/drivers/mmc/core/block.c
index a02bb2fee..f2981f0fc 100644
--- a/drivers/mmc/core/block.c
+++ b/drivers/mmc/core/block.c
@@ -1522,7 +1522,8 @@ static void mmc_blk_data_prep(struct mmc_queue *mq, struct mmc_queue_req *mqrq,
 
 #define MMC_CQE_RETRIES 2
 
-static void mmc_blk_cqe_complete_rq(struct mmc_queue *mq, struct request *req)
+static void mmc_blk_cqe_complete_rq(struct mmc_queue *mq, struct request *req,
+				    bool in_recovery)
 {
 	struct mmc_queue_req *mqrq = req_to_mmc_queue_req(req);
 	struct mmc_request *mrq = &mqrq->brq.mrq;
@@ -1545,6 +1546,9 @@ static void mmc_blk_cqe_complete_rq(struct mmc_queue *mq, struct request *req)
 	if (err) {
 		if (mqrq->retries++ < MMC_CQE_RETRIES) {
 			mqrq->flags |= MQRQ_XFER_SINGLE_BLOCK;
+			if (in_recovery && mrq->data &&
+			    mqrq->retries == MMC_CQE_RETRIES)
+				mq->cqe_reset_needed = true;
 			blk_mq_requeue_request(req, true);
 		} else {
 			blk_mq_end_request(req, BLK_STS_IOERR);
@@ -1554,7 +1558,7 @@ static void mmc_blk_cqe_complete_rq(struct mmc_queue *mq, struct request *req)
 			blk_mq_requeue_request(req, true);
 		else
 			__blk_mq_end_request(req, BLK_STS_OK);
-	} else if (mq->in_recovery) {
+	} else if (in_recovery) {
 		blk_mq_requeue_request(req, true);
 	} else {
 		blk_mq_end_request(req, BLK_STS_OK);
@@ -1562,6 +1566,9 @@ static void mmc_blk_cqe_complete_rq(struct mmc_queue *mq, struct request *req)
 
 	spin_lock_irqsave(&mq->lock, flags);
 
+	if (!in_recovery && !err && !mq->recovery_needed && !host->hsq_enabled)
+		mmc_blk_reset_success(mq->blkdata, MMC_BLK_CQE_RECOVERY);
+
 	mq->in_flight[issue_type] -= 1;
 
 	put_card = (mmc_tot_in_flight(mq) == 0);
@@ -1586,9 +1593,10 @@ void mmc_blk_cqe_recovery(struct mmc_queue *mq)
 	pr_debug("%s: CQE recovery start\n", mmc_hostname(host));
 
 	err = mmc_cqe_recovery(host);
-	if (err)
+	if (err || mq->cqe_reset_needed) {
+		mq->cqe_reset_needed = false;
 		mmc_blk_reset(mq->blkdata, host, MMC_BLK_CQE_RECOVERY);
-	mmc_blk_reset_success(mq->blkdata, MMC_BLK_CQE_RECOVERY);
+	}
 
 	pr_debug("%s: CQE recovery done\n", mmc_hostname(host));
 }
@@ -1606,7 +1614,7 @@ static void mmc_blk_cqe_req_done(struct mmc_request *mrq)
 	 * completion path cannot be used during recovery.
 	 */
 	if (mq->in_recovery)
-		mmc_blk_cqe_complete_rq(mq, req);
+		mmc_blk_cqe_complete_rq(mq, req, true);
 	else if (likely(!blk_should_fake_timeout(req->q)))
 		blk_mq_complete_request(req);
 }
@@ -2080,7 +2088,7 @@ static void mmc_blk_hsq_req_done(struct mmc_request *mrq)
 	 * completion path cannot be used during recovery.
 	 */
 	if (mq->in_recovery)
-		mmc_blk_cqe_complete_rq(mq, req);
+		mmc_blk_cqe_complete_rq(mq, req, true);
 	else if (likely(!blk_should_fake_timeout(req->q)))
 		blk_mq_complete_request(req);
 }
@@ -2091,7 +2099,7 @@ void mmc_blk_mq_complete(struct request *req)
 	struct mmc_host *host = mq->card->host;
 
 	if (host->cqe_enabled)
-		mmc_blk_cqe_complete_rq(mq, req);
+		mmc_blk_cqe_complete_rq(mq, req, false);
 	else if (likely(!blk_should_fake_timeout(req->q)))
 		mmc_blk_mq_complete_rq(mq, req);
 }
diff --git a/drivers/mmc/core/queue.h b/drivers/mmc/core/queue.h
index dd7211e3a..8745f5baf 100644
--- a/drivers/mmc/core/queue.h
+++ b/drivers/mmc/core/queue.h
@@ -87,6 +87,7 @@ struct mmc_queue {
 	bool			busy;
 	bool			recovery_needed;
 	bool			in_recovery;
+	bool			cqe_reset_needed;
 	bool			rw_wait;
 	bool			waiting;
 	struct work_struct	recovery_work;

-- 
2.98.0.rc2.307.g244b56dba8-goog

