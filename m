From: Athira Palliprath <palliprath@chromium.org>
Subject: [PATCH v5 0/4] mmc: cqe: Improve CQHCI error logging and recovery
 reset handling
Date: Thu, 24 Dec 2026 04:38:00 +0000
Message-Id: <20261224-cqe-recovery-fix-v5-0-ff13d46fb4b3@chromium.org>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAKihLGsC/33OwW7DIAwG4FeJOI8KiE2SnfYe1Q4EnIRDy0Za1
 KrKu8/tKarQjv8v+7MfYqUcaRWfzUNkKnGN6cwBPxrhF3eeScbAWRhlrDZKS/9LMpNPhfJdTvE
 mxzGAVQBdr7TgtZ9MXL/I4zfnJa6XlO+vC0U/23+woqWSoGDsg7FT8P7LLzmd4vV0SHkWT6+Yv
 dFVDMMG4UQ9tAp75ypGuzP0UDFaNobWuoA81HW1P2BnGFUxgA2DGnFAi4ODN2Pbtj8HixRwfwE
 AAA==
X-Change-ID: 20261201-cqe-recovery-fix-bbd460447801
To: Adrian Hunter <adrian.hunter@intel.com>, 
 Ritesh Harjani <ritesh.list@gmail.com>, Ulf Hansson <ulfh@kernel.org>
Cc: linux-mmc@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Athira Palliprath <palliprath@chromium.org>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798087094; l=6983;
 i=palliprath@chromium.org; h=from:subject:message-id;
 bh=TB8GHGXYp2BWKE2LzwJx9gou6T84QCtvNH3WJ3EMvBQ=;
 b=hftJy8cgtwPu9Yd+9u9gPniKLZtD1THki5OTG2l5aRcV/XTh0MMeut5W0wgJRiRx9uMb6yS6T
 jZInuH205fGB5DFCkckGnc4OUwlmgndpIvKjlcJdlfMmjrWKzfCg9vG
X-Developer-Key: i=palliprath@chromium.org; a=ed25519;
 pk=tumKET4w5oWCmHTf0TugEzwRThbeZ+jP/wMfBOM/w9U=
X-Endpoint-Received: by B4 Relay for palliprath@chromium.org/default with auth_id=1651
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This 4-patch series addresses diagnostics and recovery gaps in the eMMC
CQE / CQHCI error handling path observed in field crash logs:

1. cqhci_error_irq() currently logs status/cmd_error/data_error/TERRI
   only at pr_debug() level and never reads CQHCI_CRI or CQHCI_CRA,
   making bus CRC errors, host timeouts, and card NAND ECC errors
   indistinguishable in production crash logs.
2. mmc_mq_recovery_handler() claims the card with &mq->ctx without
   waiting for an already-in-progress mmc_mq_queue_rq() to finish,
   allowing cqe_request() to race with CQE recovery and card reset.
3. cqhci_recovery_finish() discards failures from its final cqhci_halt()
   and cqhci_clear_all_tasks() calls, leaving CQHCI wedged when CMD48
   succeeds.
4. Unlike non-CQE recovery, CQE never performs mmc_blk_reset() before a
   failing data request's final retry as long as CMD48 (which ignores
   CRC) succeeds.

Patch 1 logs the error IRQ details along with CQHCI_CRI and CQHCI_CRA
via pr_err_ratelimited() once per recovery trigger.

Patch 2 waits for any in-progress mmc_mq_queue_rq() (mq->busy) to finish
before starting CQE recovery.

Patch 3 changes struct mmc_cqe_ops::cqe_recovery_finish() to return int
so final halt/task-clear failures deactivate CQHCI cleanly and propagate
-EIO to mmc_cqe_recovery().

Patch 4 triggers mmc_blk_reset() before dispatching a failing data
request's final CQE retry while preserving mandatory err != 0 resets,
flush durability, and reset throttling.

Signed-off-by: Athira Palliprath <palliprath@chromium.org>
---
Changes in v5:
- Patch 1: Unchanged; retains Acked-by from Adrian Hunter.
- Patch 2: Simplify per Adrian Hunter's feedback: drop unnecessary
  READ_ONCE/WRITE_ONCE annotations, shorten the wait_event comment, and
  share a single smp_mb() + wake_up(&mq->wait) after the if/else in
  mmc_mq_queue_rq().
- Patch 3: Add mb() after the relaxed cqhci_readl(cq_host, CQHCI_CFG)
  readback so MMIO completion is ordered before cqhci_recover_mrqs()
  unmaps DMA buffers on weakly ordered architectures.
- Patch 4:
  - Copy mqrq->cqe_reset_gen into a local variable before ending or
    requeuing req in mmc_blk_cqe_complete_rq() to avoid use-after-free
    and tag-recycling races.
  - Replace the mq->in_flight[MMC_ISSUE_DCMD] check with
    mmc_flush_cache(host) before a speculative retry reset (skipping the
    reset if cache flush fails) to preserve flush durability across all
    CQE hosts, including non-DCMD hosts and bounced flushes.
- Link to v4: https://lore.kernel.org/r/20261220-cqe-recovery-fix-v4-0-2515595659a4@chromium.org

Changes in v4:
- Sending v4 early to address edge cases found after posting v3:
- Patch 1: Unchanged; retains Acked-by from Adrian Hunter.
- Patch 2 (new): Wait for any in-progress mmc_mq_queue_rq() (mq->busy)
  before entering mmc_blk_cqe_recovery() so a preempted cqhci_request()
  cannot race with cqhci_recovery_finish() or mmc_blk_reset().
- Patch 3 (was Patch 2):
  - Clear CQHCI_IS_HAC | CQHCI_IS_TCL along with CQHCI_IS_MASK on error
    so stale HAC/TCL bits do not survive CQHCI re-enable.
  - Read back CQHCI_CFG after __cqhci_disable() and CQHCI_IS clear to
    flush posted MMIO writes before cqhci_recover_mrqs() unmaps DMA.
  - Add Fixes tags.
- Patch 4 (was Patch 3):
  - Keep mmc_blk_reset_success(MMC_BLK_CQE_RECOVERY) after
    mmc_blk_reset() in mmc_blk_cqe_recovery() so mandatory err != 0
    resets are never blocked by -EEXIST and softirq completions never
    race with synchronous erase paths on md->reset_done or dirty md's
    read-mostly cacheline.
  - Track speculative retry-reset throttling under mq->lock using
    mq->cqe_reset_done and a generation counter (cqe_reset_gen) stamped
    at dispatch so stale pre-recovery softirq completions cannot clear
    the throttle prematurely.
  - Snapshot mq->in_flight[MMC_ISSUE_DCMD] before recovery and skip
    speculative retry reset when a REQ_OP_FLUSH DCMD is in flight.
- Link to v3: https://lore.kernel.org/r/20261219-cqe-recovery-fix-v3-0-936ad520277c@chromium.org

Changes in v3:
- Patch 1: Unchanged; picked up Acked-by from Adrian Hunter.
- Patch 2: On -EIO in cqhci_recovery_finish(), call __cqhci_disable()
  and clear/keep CQHCI interrupts masked so legacy commands during
  _mmc_hw_reset()/mmc_init_card() do not run against an enabled,
  unhalted CQHCI, and cqhci_request() cleanly re-enables CQHCI even on
  MMC_CAP_HW_RESET hosts that do not power-cycle.
- Patch 3:
  - Only set mq->cqe_reset_needed for data requests (mrq->data != NULL)
    so a failing REQ_OP_FLUSH DCMD never triggers a reset that could
    drop volatile write cache and complete with BLK_STS_OK.
  - Move mmc_blk_reset_success(MMC_BLK_CQE_RECOVERY) out of
    mmc_blk_cqe_recovery() to successful non-recovery CQE completions
    (under mq->lock) so reset throttling is preserved.
  - Pass an explicit `bool in_recovery` parameter to
    mmc_blk_cqe_complete_rq() to eliminate the race between softirq
    completions and recovery work on mq->in_recovery/cqe_reset_needed.
- Link to v2: https://lore.kernel.org/r/20261207-cqe-recovery-fix-v2-0-e5fe843058aa@chromium.org

Changes in v2:
- Patch 1: Document why debugfs err_stats is not sufficient for panic /
  pstore crash logs, drop the redundant pr_debug() and CQHCI_IS_RED
  branch, and inline cqhci_readl() for CQHCI_CRI/CQHCI_CRA into a single
  pr_err_ratelimited() call (Adrian Hunter).
- Split v1 patch 2 into separate patches 2 and 3 (Adrian Hunter).
- Patch 2: Rename local `ret` to `finish_err` and use
  `return err ?: finish_err;` in mmc_cqe_recovery(); order local
  declarations by descending line length in cqhci_recovery_finish()
  (Adrian Hunter).
- Patch 3: Rename `cqe_recovery_reset` to `cqe_reset_needed` and remove
  the unnecessary pre-clear before mmc_cqe_recovery() (Adrian Hunter).
- Drop bouncing address quic_asutoshd@quicinc.com from To:.
- Link to v1: https://lore.kernel.org/r/20261201-cqe-recovery-fix-v1-0-404b8d26fdcc@chromium.org

---
Athira Palliprath (4):
      mmc: cqhci: Log error IRQ details and card R1 status on recovery
      mmc: queue: Wait for in-flight queue_rq before CQE recovery
      mmc: cqe: Propagate error from cqe_recovery_finish()
      mmc: block: Reset card before final CQE recovery retry

 drivers/mmc/core/block.c      | 40 +++++++++++++++++++++++++++++++++-------
 drivers/mmc/core/core.c       |  8 ++++----
 drivers/mmc/core/queue.c      | 21 +++++++++++++++++++--
 drivers/mmc/core/queue.h      |  4 ++++
 drivers/mmc/host/cqhci-core.c | 38 ++++++++++++++++++++++++++++----------
 drivers/mmc/host/mmc_hsq.c    |  4 +++-
 include/linux/mmc/host.h      |  2 +-
 7 files changed, 92 insertions(+), 25 deletions(-)
---
base-commit: d2616724e01132376c78872b8324f38659af9f28
change-id: 20261201-cqe-recovery-fix-bbd460447801

Best regards,
--  
Athira Palliprath <palliprath@chromium.org>

