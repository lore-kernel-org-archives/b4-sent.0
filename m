From: Athira Palliprath <palliprath@chromium.org>
Date: Thu, 24 Dec 2026 04:38:02 +0000
Subject: [PATCH v5 2/4] mmc: queue: Wait for in-flight queue_rq before CQE
 recovery
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261224-cqe-recovery-fix-v5-2-ff13d46fb4b3@chromium.org>
References: <20261224-cqe-recovery-fix-v5-0-ff13d46fb4b3@chromium.org>
In-Reply-To: <20261224-cqe-recovery-fix-v5-0-ff13d46fb4b3@chromium.org>
To: Adrian Hunter <adrian.hunter@intel.com>, 
 Ritesh Harjani <ritesh.list@gmail.com>, Ulf Hansson <ulfh@kernel.org>
Cc: linux-mmc@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Athira Palliprath <palliprath@chromium.org>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798087094; l=2801;
 i=palliprath@chromium.org; h=from:subject:message-id;
 bh=/+OkIsk56CsGiFhVyBPvY3JSODXZElttIA1pPwIYq2o=;
 b=Ia8/pJBlFyWCsuQf/VdpwKTBR63bArjKJf6+c1hasw3vn/P5NZQLjImskBdh/yQl60bacFTMa
 /SKPnS8ZqlWCbouA0FE+PEfs9FzFDHnpsaXDNVwrBPzyhez8NhOANQh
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
 drivers/mmc/core/queue.c | 20 ++++++++++++++++++--
 1 file changed, 18 insertions(+), 2 deletions(-)

diff --git a/drivers/mmc/core/queue.c b/drivers/mmc/core/queue.c
index 5d187e063..6391af145 100644
--- a/drivers/mmc/core/queue.c
+++ b/drivers/mmc/core/queue.c
@@ -140,6 +140,12 @@ static void mmc_mq_recovery_handler(struct work_struct *work)
 	struct request_queue *q = mq->queue;
 	struct mmc_host *host = mq->card->host;
 
+	/* Let an in-progress mmc_mq_queue_rq() finish */
+	if (host->cqe_enabled && !host->hsq_enabled) {
+		/* Pairs with smp_store_release() in mmc_mq_queue_rq() */
+		wait_event(mq->wait, !smp_load_acquire(&mq->busy));
+	}
+
 	mmc_get_card(mq->card, &mq->ctx);
 
 	mq->in_recovery = true;
@@ -335,12 +341,22 @@ static blk_status_t mmc_mq_queue_rq(struct blk_mq_hw_ctx *hctx,
 		mq->in_flight[issue_type] -= 1;
 		if (mmc_tot_in_flight(mq) == 0)
 			put_card = true;
-		mq->busy = false;
+		/* Pairs with smp_load_acquire() in mmc_mq_recovery_handler() */
+		smp_store_release(&mq->busy, false);
 		spin_unlock_irq(&mq->lock);
 		if (put_card)
 			mmc_put_card(card, &mq->ctx);
 	} else {
-		WRITE_ONCE(mq->busy, false);
+		/* Pairs with smp_load_acquire() in mmc_mq_recovery_handler() */
+		smp_store_release(&mq->busy, false);
+	}
+
+	if (host->cqe_enabled && !host->hsq_enabled) {
+		/* Pairs with wait_event() in mmc_mq_recovery_handler() */
+		smp_mb();
+		/* Recovery may be waiting for mq->busy to clear */
+		if (unlikely(READ_ONCE(mq->recovery_needed)))
+			wake_up(&mq->wait);
 	}
 
 	return ret;

-- 
2.98.0.rc2.307.g244b56dba8-goog

