From: Athira Palliprath <palliprath@chromium.org>
Date: Mon, 07 Dec 2026 09:55:31 +0000
Subject: [PATCH v2 3/3] mmc: block: Reset card before final CQE recovery
 retry
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261207-cqe-recovery-fix-v2-3-e5fe843058aa@chromium.org>
References: <20261207-cqe-recovery-fix-v2-0-e5fe843058aa@chromium.org>
In-Reply-To: <20261207-cqe-recovery-fix-v2-0-e5fe843058aa@chromium.org>
To: Adrian Hunter <adrian.hunter@intel.com>, 
 Ritesh Harjani <ritesh.list@gmail.com>, Ulf Hansson <ulfh@kernel.org>
Cc: linux-mmc@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Athira Palliprath <palliprath@chromium.org>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796637331; l=2108;
 i=palliprath@chromium.org; h=from:subject:message-id;
 bh=TssmgbBHFGGCOeX6x94hK+tlLVj/MbKuxJl50m/eUL0=;
 b=mHomIGvL4syEDFjZLsFI0ehHBo6lQJQC7jNxyikF5Ao6pSzBVq29VLMV2TjeCwSChJZK3F+Ea
 pCbh6/1OzVxC6T+qf4QonFmb4oOwSJ1U70tYTC4ZqXNBWBGjLzHEvVQ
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
request is requeued for its final retry during CQE recovery, so
mmc_blk_cqe_recovery() executes mmc_blk_reset() before dispatching the
last attempt.

Signed-off-by: Athira Palliprath <palliprath@chromium.org>
---
 drivers/mmc/core/block.c | 6 +++++-
 drivers/mmc/core/queue.h | 1 +
 2 files changed, 6 insertions(+), 1 deletion(-)

diff --git a/drivers/mmc/core/block.c b/drivers/mmc/core/block.c
index a02bb2fee..f6efec29a 100644
--- a/drivers/mmc/core/block.c
+++ b/drivers/mmc/core/block.c
@@ -1545,6 +1545,8 @@ static void mmc_blk_cqe_complete_rq(struct mmc_queue *mq, struct request *req)
 	if (err) {
 		if (mqrq->retries++ < MMC_CQE_RETRIES) {
 			mqrq->flags |= MQRQ_XFER_SINGLE_BLOCK;
+			if (mq->in_recovery && mqrq->retries == MMC_CQE_RETRIES)
+				mq->cqe_reset_needed = true;
 			blk_mq_requeue_request(req, true);
 		} else {
 			blk_mq_end_request(req, BLK_STS_IOERR);
@@ -1586,8 +1588,10 @@ void mmc_blk_cqe_recovery(struct mmc_queue *mq)
 	pr_debug("%s: CQE recovery start\n", mmc_hostname(host));
 
 	err = mmc_cqe_recovery(host);
-	if (err)
+	if (err || mq->cqe_reset_needed) {
+		mq->cqe_reset_needed = false;
 		mmc_blk_reset(mq->blkdata, host, MMC_BLK_CQE_RECOVERY);
+	}
 	mmc_blk_reset_success(mq->blkdata, MMC_BLK_CQE_RECOVERY);
 
 	pr_debug("%s: CQE recovery done\n", mmc_hostname(host));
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
2.56.1.915.g69d5ec7298-goog

