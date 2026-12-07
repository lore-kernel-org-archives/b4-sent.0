From: Athira Palliprath <palliprath@chromium.org>
Date: Mon, 07 Dec 2026 09:55:30 +0000
Subject: [PATCH v2 2/3] mmc: cqe: Propagate error from
 cqe_recovery_finish()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261207-cqe-recovery-fix-v2-2-e5fe843058aa@chromium.org>
References: <20261207-cqe-recovery-fix-v2-0-e5fe843058aa@chromium.org>
In-Reply-To: <20261207-cqe-recovery-fix-v2-0-e5fe843058aa@chromium.org>
To: Adrian Hunter <adrian.hunter@intel.com>, 
 Ritesh Harjani <ritesh.list@gmail.com>, Ulf Hansson <ulfh@kernel.org>
Cc: linux-mmc@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Athira Palliprath <palliprath@chromium.org>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796637331; l=4569;
 i=palliprath@chromium.org; h=from:subject:message-id;
 bh=OhlbWpOdlWZaloC+meEqQLKi1ZQWL+vegcsQj9w0Izg=;
 b=dXWEewKaaDV5nZ47movuWEgWB7CdCjfil5jb1uzgAC0aqvOxv9f89L6AidZUcaZEJaOq0kOGO
 bq4WBE0TtAeDZ5G+qodAWb7mEmYhMTZLQmTES1tOE7Crh7vA+e1QTVY
X-Developer-Key: i=palliprath@chromium.org; a=ed25519;
 pk=tumKET4w5oWCmHTf0TugEzwRThbeZ+jP/wMfBOM/w9U=
X-Endpoint-Received: by B4 Relay for palliprath@chromium.org/default with auth_id=1651
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

cqhci_recovery_finish() currently returns void and discards failures
from cqhci_halt() ("Failed to halt") and cqhci_clear_all_tasks()
("Failed to clear tasks") after CMD12/CMD48 and the CQHCI enable toggle.
If CMD48 succeeds, mmc_cqe_recovery() returns 0 and
mmc_blk_cqe_recovery() skips mmc_blk_reset(), leaving CQHCI wedged.

Change struct mmc_cqe_ops::cqe_recovery_finish() to return int so
cqhci_recovery_finish() propagates -EIO to mmc_cqe_recovery() when its
final halt or task-clear fails, triggering mmc_blk_reset() in
mmc_blk_cqe_recovery().

Signed-off-by: Athira Palliprath <palliprath@chromium.org>
---
 drivers/mmc/core/core.c       |  8 ++++----
 drivers/mmc/host/cqhci-core.c | 12 ++++++++----
 drivers/mmc/host/mmc_hsq.c    |  4 +++-
 include/linux/mmc/host.h      |  2 +-
 4 files changed, 16 insertions(+), 10 deletions(-)

diff --git a/drivers/mmc/core/core.c b/drivers/mmc/core/core.c
index 677e445dc..af7a381f5 100644
--- a/drivers/mmc/core/core.c
+++ b/drivers/mmc/core/core.c
@@ -538,12 +538,12 @@ EXPORT_SYMBOL(mmc_cqe_post_req);
  * Recovery consists of stopping CQE, stopping eMMC, discarding the queue
  * in eMMC, and discarding the queue in CQE. CQE must call
  * mmc_cqe_request_done() on all requests. An error is returned if the eMMC
- * fails to discard its queue.
+ * fails to discard its queue or CQE fails to finish recovery.
  */
 int mmc_cqe_recovery(struct mmc_host *host)
 {
 	struct mmc_command cmd;
-	int err;
+	int err, finish_err;
 
 	mmc_retune_hold_now(host);
 
@@ -570,14 +570,14 @@ int mmc_cqe_recovery(struct mmc_host *host)
 	cmd.busy_timeout = MMC_CQE_RECOVERY_TIMEOUT;
 	err = mmc_wait_for_cmd(host, &cmd, MMC_CMD_RETRIES);
 
-	host->cqe_ops->cqe_recovery_finish(host);
+	finish_err = host->cqe_ops->cqe_recovery_finish(host);
 
 	if (err)
 		err = mmc_wait_for_cmd(host, &cmd, MMC_CMD_RETRIES);
 
 	mmc_retune_release(host);
 
-	return err;
+	return err ?: finish_err;
 }
 EXPORT_SYMBOL(mmc_cqe_recovery);
 
diff --git a/drivers/mmc/host/cqhci-core.c b/drivers/mmc/host/cqhci-core.c
index a5baee900..8c8512b18 100644
--- a/drivers/mmc/host/cqhci-core.c
+++ b/drivers/mmc/host/cqhci-core.c
@@ -1068,10 +1068,11 @@ static void cqhci_recover_mrqs(struct cqhci_host *cq_host)
 /* CQHCI could be expected to clear it's internal state pretty quickly */
 #define CQHCI_CLEAR_TIMEOUT		20
 
-static void cqhci_recovery_finish(struct mmc_host *mmc)
+static int cqhci_recovery_finish(struct mmc_host *mmc)
 {
 	struct cqhci_host *cq_host = mmc->cqe_private;
 	unsigned long flags;
+	int ret = 0;
 	u32 cqcfg;
 	bool ok;
 
@@ -1099,10 +1100,11 @@ static void cqhci_recovery_finish(struct mmc_host *mmc)
 	cqcfg |= CQHCI_ENABLE;
 	cqhci_writel(cq_host, cqcfg, CQHCI_CFG);
 
-	cqhci_halt(mmc, CQHCI_FINISH_HALT_TIMEOUT);
+	if (!cqhci_halt(mmc, CQHCI_FINISH_HALT_TIMEOUT))
+		ret = -EIO;
 
-	if (!ok)
-		cqhci_clear_all_tasks(mmc, CQHCI_CLEAR_TIMEOUT);
+	if (!ok && !cqhci_clear_all_tasks(mmc, CQHCI_CLEAR_TIMEOUT))
+		ret = -EIO;
 
 	cqhci_recover_mrqs(cq_host);
 
@@ -1122,6 +1124,8 @@ static void cqhci_recovery_finish(struct mmc_host *mmc)
 	cqhci_set_irqs(cq_host, CQHCI_IS_MASK);
 
 	pr_debug("%s: cqhci: recovery done\n", mmc_hostname(mmc));
+
+	return ret;
 }
 
 static const struct mmc_cqe_ops cqhci_cqe_ops = {
diff --git a/drivers/mmc/host/mmc_hsq.c b/drivers/mmc/host/mmc_hsq.c
index 57e172bd3..3e99317f7 100644
--- a/drivers/mmc/host/mmc_hsq.c
+++ b/drivers/mmc/host/mmc_hsq.c
@@ -190,7 +190,7 @@ static void mmc_hsq_recovery_start(struct mmc_host *mmc)
 	spin_unlock_irqrestore(&hsq->lock, flags);
 }
 
-static void mmc_hsq_recovery_finish(struct mmc_host *mmc)
+static int mmc_hsq_recovery_finish(struct mmc_host *mmc)
 {
 	struct mmc_hsq *hsq = mmc->cqe_private;
 	int remains;
@@ -208,6 +208,8 @@ static void mmc_hsq_recovery_finish(struct mmc_host *mmc)
 	 */
 	if (remains > 0)
 		mmc_hsq_pump_requests(hsq);
+
+	return 0;
 }
 
 static int mmc_hsq_request(struct mmc_host *mmc, struct mmc_request *mrq)
diff --git a/include/linux/mmc/host.h b/include/linux/mmc/host.h
index 032c01865..a744aa237 100644
--- a/include/linux/mmc/host.h
+++ b/include/linux/mmc/host.h
@@ -316,7 +316,7 @@ struct mmc_cqe_ops {
 	 * (data->error or cmd->error for DCMD).  Requests that did not error
 	 * will have zero data bytes transferred.
 	 */
-	void	(*cqe_recovery_finish)(struct mmc_host *host);
+	int	(*cqe_recovery_finish)(struct mmc_host *host);
 };
 
 /**

-- 
2.56.1.915.g69d5ec7298-goog

