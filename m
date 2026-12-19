From: Athira Palliprath <palliprath@chromium.org>
Subject: [PATCH v3 0/3] mmc: cqe: Improve CQHCI error logging and recovery
 reset handling
Date: Sat, 19 Dec 2026 06:33:17 +0000
Message-Id: <20261219-cqe-recovery-fix-v3-0-936ad520277c@chromium.org>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAC0lJmsC/33NQQ6CMBCF4auQWVvTlgKNK+9hXJR2gC6gOtVGQ
 ri7hZUxxuX/kvlmgYjkMcKpWIAw+ejDlKM8FGAHM/XIvMsNkstaSC6YvSMjtCEhzazzL9a2TtV
 cqUZzAfnsRpjnnbxccw8+PgLN+4cktvUPlgTjTHHVaifrzll7tgOF0T/HY6AeNi/JT6P5YchsY
 NWhViWvtDFfxrqub94qHjL3AAAA
X-Change-ID: 20261201-cqe-recovery-fix-bbd460447801
To: Adrian Hunter <adrian.hunter@intel.com>, 
 Ritesh Harjani <ritesh.list@gmail.com>, Ulf Hansson <ulfh@kernel.org>
Cc: linux-mmc@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Athira Palliprath <palliprath@chromium.org>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797662005; l=3938;
 i=palliprath@chromium.org; h=from:subject:message-id;
 bh=Q8FLmvFD5FzzxgLT37gRTMtu9Wb6fTDADv4BVxPLdp4=;
 b=DVGA3oGpYq1DeRMBx5Ate1POTPdNl2h++McsmeE3rfzm8f7SlczYq9NwFzJRm0uOpsWgUGxg3
 VWE0juMgOFGAmUWpMwc4hAyn+rX6m12/1qqyzc/R7CTt0O1w2/jzWjs
X-Developer-Key: i=palliprath@chromium.org; a=ed25519;
 pk=tumKET4w5oWCmHTf0TugEzwRThbeZ+jP/wMfBOM/w9U=
X-Endpoint-Received: by B4 Relay for palliprath@chromium.org/default with auth_id=1651
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This 3-patch series addresses diagnostics and recovery gaps in the eMMC
CQE / CQHCI error handling path observed in field crash logs:

1. cqhci_error_irq() currently logs status/cmd_error/data_error/TERRI
   only at pr_debug() level and never reads CQHCI_CRI or CQHCI_CRA,
   making bus CRC errors, host timeouts, and card NAND ECC errors
   indistinguishable in production crash logs.
2. cqhci_recovery_finish() discards failures from its final cqhci_halt()
   and cqhci_clear_all_tasks() calls, leaving CQHCI wedged when CMD48
   succeeds.
3. Unlike non-CQE recovery, CQE never performs mmc_blk_reset() before a
   failing data request's final retry as long as CMD48 (which ignores
   CRC) succeeds.

Patch 1 logs the error IRQ details along with CQHCI_CRI and CQHCI_CRA
via pr_err_ratelimited() once per recovery trigger.

Patch 2 changes struct mmc_cqe_ops::cqe_recovery_finish() to return int
so final halt/task-clear failures deactivate CQHCI cleanly and propagate
-EIO to mmc_cqe_recovery().

Patch 3 triggers mmc_blk_reset() before dispatching a failing data
request's final CQE retry while preserving reset throttling.

Signed-off-by: Athira Palliprath <palliprath@chromium.org>
---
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
Athira Palliprath (3):
      mmc: cqhci: Log error IRQ details and card R1 status on recovery
      mmc: cqe: Propagate error from cqe_recovery_finish()
      mmc: block: Reset card before final CQE recovery retry

 drivers/mmc/core/block.c      | 22 +++++++++++++++-------
 drivers/mmc/core/core.c       |  8 ++++----
 drivers/mmc/core/queue.h      |  1 +
 drivers/mmc/host/cqhci-core.c | 32 ++++++++++++++++++++++----------
 drivers/mmc/host/mmc_hsq.c    |  4 +++-
 include/linux/mmc/host.h      |  2 +-
 6 files changed, 46 insertions(+), 23 deletions(-)
---
base-commit: d2616724e01132376c78872b8324f38659af9f28
change-id: 20261201-cqe-recovery-fix-bbd460447801

Best regards,
--  
Athira Palliprath <palliprath@chromium.org>

