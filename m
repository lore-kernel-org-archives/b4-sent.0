From: Athira Palliprath <palliprath@chromium.org>
Subject: [PATCH v2 0/3] mmc: cqe: Improve CQHCI error logging and recovery
 reset handling
Date: Mon, 07 Dec 2026 09:55:28 +0000
Message-Id: <20261207-cqe-recovery-fix-v2-0-e5fe843058aa@chromium.org>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAJCCFmsC/32NQQ6CMBBFr0Jm7Zi2aSpx5T0MC2kHOguoTrGRE
 O5u5QAu30v++xtkEqYM12YDocKZ01zBnBrw8TGPhBwqg1HGaaM0+hehkE+FZMWBP9j3wTpl7aV
 VGursKVT1kbx3lSPnJcl6PBT9s39iRaNCq2zfBuOG4P3NR0kTv6dzkhG6fd+/gk9aBLMAAAA=
X-Change-ID: 20261201-cqe-recovery-fix-bbd460447801
To: Adrian Hunter <adrian.hunter@intel.com>, 
 Ritesh Harjani <ritesh.list@gmail.com>, Ulf Hansson <ulfh@kernel.org>
Cc: linux-mmc@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Athira Palliprath <palliprath@chromium.org>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796637331; l=2730;
 i=palliprath@chromium.org; h=from:subject:message-id;
 bh=azdRCXKJJZjhRJtLuY3zxN0fT/oMR5xSCx1Xj0b5KG0=;
 b=cN4B8/qTNoSK+9vY7aPccUiVoPUf1KEMh0A+VqI7TXFEK4JNyklAndlh70B+ip5NlOl1kBHEu
 ctocJk4jKkXCeXDsEqjtJXccOlR4IjY6tY1nz2WYmZeHCsikJGht/Ds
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
   failing request's final retry as long as CMD48 (which ignores CRC)
   succeeds.

Patch 1 logs the error IRQ details along with CQHCI_CRI and CQHCI_CRA
via pr_err_ratelimited() once per recovery trigger.

Patch 2 changes struct mmc_cqe_ops::cqe_recovery_finish() to return int
so final halt/task-clear failures propagate -EIO to mmc_cqe_recovery().

Patch 3 triggers mmc_blk_reset() before dispatching a failing request's
final CQE retry.

Signed-off-by: Athira Palliprath <palliprath@chromium.org>
---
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

 drivers/mmc/core/block.c      |  6 +++++-
 drivers/mmc/core/core.c       |  8 ++++----
 drivers/mmc/core/queue.h      |  1 +
 drivers/mmc/host/cqhci-core.c | 20 +++++++++++++-------
 drivers/mmc/host/mmc_hsq.c    |  4 +++-
 include/linux/mmc/host.h      |  2 +-
 6 files changed, 27 insertions(+), 14 deletions(-)
---
base-commit: d2616724e01132376c78872b8324f38659af9f28
change-id: 20261201-cqe-recovery-fix-bbd460447801

Best regards,
-- 
Athira Palliprath <palliprath@chromium.org>

