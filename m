From: Athira Palliprath <palliprath@chromium.org>
Subject: [PATCH 0/2] mmc: cqe: Improve CQHCI error logging and recovery
 reset handling
Date: Tue, 01 Dec 2026 17:20:05 +0000
Message-Id: <20261201-cqe-recovery-fix-v1-0-404b8d26fdcc@chromium.org>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAMUBD2sC/x2MQQqAIBAAvxJ7bkFFLPpKdCjdai9aK0QR/j3pO
 AMzL2QSpgxD84LQxZlTrKDbBvw+x42QQ2UwyjhtlEZ/Egr5dJE8uPKNyxKsU9Z2vdJQs0Oo6n8
 5TqV8NBDwnGIAAAA=
X-Change-ID: 20261201-cqe-recovery-fix-bbd460447801
To: Adrian Hunter <adrian.hunter@intel.com>, 
 Asutosh Das <quic_asutoshd@quicinc.com>, 
 Ritesh Harjani <ritesh.list@gmail.com>, Ulf Hansson <ulfh@kernel.org>
Cc: linux-mmc@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Athira Palliprath <palliprath@chromium.org>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796145609; l=1812;
 i=palliprath@chromium.org; h=from:subject:message-id;
 bh=R4S46pHg46OpIzf1TmN5esly7fMCwGInjCjPFeM0Wvg=;
 b=NmRbebULumfECHrh8KRX874ZD5CqDvpQO4Zg+kBzG72J9dFAUnVlFeeztpJd4C2hIjSpZFiCB
 jn71rjR/nYkBsBcl6mP6KtH2JhYnrLksS7uXW/uvP/O7QzqAsXTaHAV
X-Developer-Key: i=palliprath@chromium.org; a=ed25519;
 pk=tumKET4w5oWCmHTf0TugEzwRThbeZ+jP/wMfBOM/w9U=
X-Endpoint-Received: by B4 Relay for palliprath@chromium.org/default with auth_id=1651
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This 2-patch series addresses two diagnostics and recovery gaps in the
eMMC CQE / CQHCI error handling path observed in field crash logs:

1. cqhci_error_irq() currently logs status/cmd_error/data_error/TERRI
   only at pr_debug() level and never reads CQHCI_CRI or CQHCI_CRA on
   Response Error Detected (RED), making bus CRC errors, host timeouts,
   and card NAND ECC errors indistinguishable in production logs.
2. cqhci_recovery_finish() discards failures from its final cqhci_halt()
   and cqhci_clear_all_tasks() calls, and unlike non-CQE recovery, CQE
   never performs mmc_blk_reset() before a failing request's final
   retry as long as CMD48 (which ignores CRC) succeeds.

Patch 1 logs the error IRQ details (plus CRI/CRA when CQHCI_IS_RED is
set) via pr_err_ratelimited() once per recovery trigger.

Patch 2 changes struct mmc_cqe_ops::cqe_recovery_finish() to return int
so final halt/task-clear failures propagate -EIO to mmc_cqe_recovery(),
and triggers mmc_blk_reset() before dispatching a failing request's
final CQE retry.

Signed-off-by: Athira Palliprath <palliprath@chromium.org>
---
Athira Palliprath (2):
      mmc: cqhci: Log error IRQ details and card R1 status on recovery
      mmc: cqe: Reset card on finish halt/clear failure and before final retry

 drivers/mmc/core/block.c      |  6 +++++-
 drivers/mmc/core/core.c       |  9 ++++++---
 drivers/mmc/core/queue.h      |  1 +
 drivers/mmc/host/cqhci-core.c | 25 +++++++++++++++++++++----
 drivers/mmc/host/mmc_hsq.c    |  4 +++-
 include/linux/mmc/host.h      |  2 +-
 6 files changed, 37 insertions(+), 10 deletions(-)
---
base-commit: d2616724e01132376c78872b8324f38659af9f28
change-id: 20261201-cqe-recovery-fix-bbd460447801

Best regards,
-- 
Athira Palliprath <palliprath@chromium.org>

