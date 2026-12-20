From: Athira Palliprath <palliprath@chromium.org>
Date: Sun, 20 Dec 2026 03:25:44 +0000
Subject: [PATCH v4 2/4] mmc: queue: Wait for in-flight queue_rq before CQE
 recovery
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261220-cqe-recovery-fix-v4-2-2515595659a4@chromium.org>
References: <20261220-cqe-recovery-fix-v4-0-2515595659a4@chromium.org>
In-Reply-To: <20261220-cqe-recovery-fix-v4-0-2515595659a4@chromium.org>
To: Adrian Hunter <adrian.hunter@intel.com>, 
 Ritesh Harjani <ritesh.list@gmail.com>, Ulf Hansson <ulfh@kernel.org>
Cc: linux-mmc@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Athira Palliprath <palliprath@chromium.org>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797737146; l=4370;
 i=palliprath@chromium.org; h=from:subject:message-id;
 bh=jkdr1wDJpkTBbFKFI8CLAOxlsuHAbAXRosLTq0jcUUE=;
 b=joUEGuH020QT5iE04mDhu8cu48sox3pdCL6/eNgx3yrOrIMJGnAzU/38AGcuwRaYIetw4iYTO
 mNQF02WBLa8CZwW1qInjxLkfaaUT7AtTe3kwWB1Njv1fA8EVk6DnuqW
X-Developer-Key: i=palliprath@chromium.org; a=ed25519;
 pk=tumKET4w5oWCmHTf0TugEzwRThbeZ+jP/wMfBOM/w9U=
X-Endpoint-Received: by B4 Relay for palliprath@chromium.org/default with auth_id=1651
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Because mmc_mq_queue_rq() runs in preemptible context (BLK_MQ_F_BLOCKING)
after releasing mq->lock with mq->busy set, and mmc_mq_recovery_handler()
claims the card with the shared &mq->ctx without waiting for mq->busy to
clear, an already-in-progress mmc_mq_queue_rq() can run concurrently with
mmc_blk_cqe_recovery().

In that window, a preempted cqhci_request() can re-enable CQHCI, unhalt
CQHCI_CTL, or even ring CQHCI_TDBR once cqhci_recovery_finish() clears
recovery_halt while mmc_cqe_recovery() or mmc_blk_reset() is still using
the bus.

Wait for mq->busy to clear in mmc_mq_recovery_handler() on the CQE path
before claiming the card and starting recovery, and wake mq->wait when
mmc_mq_queue_rq() clears mq->busy while recovery_needed is set. Any CQE
request or cqhci_wait_for_idle() already in flight is guaranteed to
return -EBUSY promptly because recovery_halt is set and wait_queue is
woken before recovery_work is scheduled, and mq->recovery_needed blocks
any new mmc_mq_queue_rq() from setting mq->busy until recovery finishes.

Fixes: 1e8e55b67030 ("mmc: block: Add CQE support")
Signed-off-by: Athira Palliprath <palliprath@chromium.org>
---
 drivers/mmc/core/queue.c | 37 +++++++++++++++++++++++++++++++------
 1 file changed, 31 insertions(+), 6 deletions(-)

diff --git a/drivers/mmc/core/queue.c b/drivers/mmc/core/queue.c
index 5d187e063..451e1c701 100644
--- a/drivers/mmc/core/queue.c
+++ b/drivers/mmc/core/queue.c
@@ -73,7 +73,7 @@ enum mmc_issue_type mmc_issue_type(struct mmc_queue *mq, struct request *req)
 static void __mmc_cqe_recovery_notifier(struct mmc_queue *mq)
 {
 	if (!mq->recovery_needed) {
-		mq->recovery_needed = true;
+		WRITE_ONCE(mq->recovery_needed, true);
 		schedule_work(&mq->recovery_work);
 	}
 }
@@ -140,6 +140,15 @@ static void mmc_mq_recovery_handler(struct work_struct *work)
 	struct request_queue *q = mq->queue;
 	struct mmc_host *host = mq->card->host;
 
+	if (host->cqe_enabled && !host->hsq_enabled) {
+		/*
+		 * Wait for any in-progress mmc_mq_queue_rq() to finish so
+		 * cqe_request() cannot race with CQE recovery or card reset.
+		 * Pairs with smp_store_release() in mmc_mq_queue_rq().
+		 */
+		wait_event(mq->wait, !smp_load_acquire(&mq->busy));
+	}
+
 	mmc_get_card(mq->card, &mq->ctx);
 
 	mq->in_recovery = true;
@@ -152,7 +161,7 @@ static void mmc_mq_recovery_handler(struct work_struct *work)
 	mq->in_recovery = false;
 
 	spin_lock_irq(&mq->lock);
-	mq->recovery_needed = false;
+	WRITE_ONCE(mq->recovery_needed, false);
 	spin_unlock_irq(&mq->lock);
 
 	if (host->hsq_enabled)
@@ -259,7 +268,7 @@ static blk_status_t mmc_mq_queue_rq(struct blk_mq_hw_ctx *hctx,
 
 	spin_lock_irq(&mq->lock);
 
-	if (mq->recovery_needed || mq->busy) {
+	if (mq->recovery_needed || READ_ONCE(mq->busy)) {
 		spin_unlock_irq(&mq->lock);
 		return BLK_STS_RESOURCE;
 	}
@@ -291,7 +300,7 @@ static blk_status_t mmc_mq_queue_rq(struct blk_mq_hw_ctx *hctx,
 	}
 
 	/* Parallel dispatch of requests is not supported at the moment */
-	mq->busy = true;
+	WRITE_ONCE(mq->busy, true);
 
 	mq->in_flight[issue_type] += 1;
 	get_card = (mmc_tot_in_flight(mq) == 1);
@@ -330,17 +339,33 @@ static blk_status_t mmc_mq_queue_rq(struct blk_mq_hw_ctx *hctx,
 
 	if (issued != MMC_REQ_STARTED) {
 		bool put_card = false;
+		bool wake;
 
 		spin_lock_irq(&mq->lock);
 		mq->in_flight[issue_type] -= 1;
 		if (mmc_tot_in_flight(mq) == 0)
 			put_card = true;
-		mq->busy = false;
+		/* Pairs with smp_load_acquire() in mmc_mq_recovery_handler() */
+		smp_store_release(&mq->busy, false);
+		wake = mq->recovery_needed;
 		spin_unlock_irq(&mq->lock);
+		if (unlikely(wake) && host->cqe_enabled && !host->hsq_enabled)
+			wake_up_all(&mq->wait);
 		if (put_card)
 			mmc_put_card(card, &mq->ctx);
 	} else {
-		WRITE_ONCE(mq->busy, false);
+		/* Pairs with smp_load_acquire() in mmc_mq_recovery_handler() */
+		smp_store_release(&mq->busy, false);
+		if (host->cqe_enabled && !host->hsq_enabled) {
+			/*
+			 * Ensure mq->busy is cleared before reading
+			 * mq->recovery_needed, pairing with wait_event() in
+			 * mmc_mq_recovery_handler().
+			 */
+			smp_mb();
+			if (unlikely(READ_ONCE(mq->recovery_needed)))
+				wake_up_all(&mq->wait);
+		}
 	}
 
 	return ret;

-- 
2.98.0.rc2.307.g244b56dba8-goog

