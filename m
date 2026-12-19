From: Athira Palliprath <palliprath@chromium.org>
Date: Sat, 19 Dec 2026 06:33:18 +0000
Subject: [PATCH v3 1/3] mmc: cqhci: Log error IRQ details and card R1
 status on recovery
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261219-cqe-recovery-fix-v3-1-936ad520277c@chromium.org>
References: <20261219-cqe-recovery-fix-v3-0-936ad520277c@chromium.org>
In-Reply-To: <20261219-cqe-recovery-fix-v3-0-936ad520277c@chromium.org>
To: Adrian Hunter <adrian.hunter@intel.com>, 
 Ritesh Harjani <ritesh.list@gmail.com>, Ulf Hansson <ulfh@kernel.org>
Cc: linux-mmc@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Athira Palliprath <palliprath@chromium.org>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797662005; l=2405;
 i=palliprath@chromium.org; h=from:subject:message-id;
 bh=cguF4IvRyP1rD+JFlakFJg4dH/THAVBJKTTdoJD/enI=;
 b=Pp9PL6xD5qxN9YPgIU4FEtLPdy1CSb0CiAo+0sUd2S97yYmPShRyR1YvR5+cQZiV/fgC6jRW+
 ReUb+3l+GXQBGHdS9QVWj3ecUI6sgY0SMeaeyz9DdK1QQti43enYo1r
X-Developer-Key: i=palliprath@chromium.org; a=ed25519;
 pk=tumKET4w5oWCmHTf0TugEzwRThbeZ+jP/wMfBOM/w9U=
X-Endpoint-Received: by B4 Relay for palliprath@chromium.org/default with auth_id=1651
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Currently cqhci_error_irq() only logs the error IRQ status, cmd_error,
data_error, and TERRI at pr_debug() level and never reads CQHCI_CRI or
CQHCI_CRA (the eMMC R1 card response status on Response Error Detected).
As a result, production kernel logs on CQE-enabled devices only record
"running CQE recovery" without indicating whether recovery was triggered
by an uncorrectable NAND ECC error (R1_CARD_ECC_FAILED), a bus CRC error
(-EILSEQ), or a host timeout (-ETIMEDOUT).

While cqhci_irq() already increments debugfs err_stats counters,
in-memory debugfs counters do not survive a rootfs panic/reboot (such as
a dm-verity panic where only pstore/console-ramoops kernel logs are
preserved), and debugfs is typically not enabled or collected on
production systems.

Replace the pr_debug() with a pr_err_ratelimited() emitted once per
recovery trigger (after the recovery_halt guard and idle check so normal
I/O and in-progress recoveries emit zero extra messages), including
CQHCI_CRI and CQHCI_CRA.

Acked-by: Adrian Hunter <adrian.hunter@intel.com>
Signed-off-by: Athira Palliprath <palliprath@chromium.org>
---
 drivers/mmc/host/cqhci-core.c | 8 +++++---
 1 file changed, 5 insertions(+), 3 deletions(-)

diff --git a/drivers/mmc/host/cqhci-core.c b/drivers/mmc/host/cqhci-core.c
index a466cd88b..a5baee900 100644
--- a/drivers/mmc/host/cqhci-core.c
+++ b/drivers/mmc/host/cqhci-core.c
@@ -710,9 +710,6 @@ static void cqhci_error_irq(struct mmc_host *mmc, u32 status, int cmd_error,
 
 	terri = cqhci_readl(cq_host, CQHCI_TERRI);
 
-	pr_debug("%s: cqhci: error IRQ status: 0x%08x cmd error %d data error %d TERRI: 0x%08x\n",
-		 mmc_hostname(mmc), status, cmd_error, data_error, terri);
-
 	/* Forget about errors when recovery has already been triggered */
 	if (cq_host->recovery_halt)
 		goto out_unlock;
@@ -724,6 +721,11 @@ static void cqhci_error_irq(struct mmc_host *mmc, u32 status, int cmd_error,
 		goto out_unlock;
 	}
 
+	pr_err_ratelimited("%s: cqhci: error IRQ status: 0x%08x cmd error %d data error %d TERRI: 0x%08x CRI: 0x%08x CRA: 0x%08x\n",
+			   mmc_hostname(mmc), status, cmd_error, data_error,
+			   terri, cqhci_readl(cq_host, CQHCI_CRI),
+			   cqhci_readl(cq_host, CQHCI_CRA));
+
 	if (CQHCI_TERRI_C_VALID(terri)) {
 		tag = CQHCI_TERRI_C_TASK(terri);
 		slot = &cq_host->slot[tag];

-- 
2.98.0.rc2.307.g244b56dba8-goog

