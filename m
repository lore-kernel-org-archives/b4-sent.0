From: Athira Palliprath <palliprath@chromium.org>
Date: Tue, 01 Dec 2026 17:20:06 +0000
Subject: [PATCH 1/2] mmc: cqhci: Log error IRQ details and card R1 status
 on recovery
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261201-cqe-recovery-fix-v1-1-404b8d26fdcc@chromium.org>
References: <20261201-cqe-recovery-fix-v1-0-404b8d26fdcc@chromium.org>
In-Reply-To: <20261201-cqe-recovery-fix-v1-0-404b8d26fdcc@chromium.org>
To: Adrian Hunter <adrian.hunter@intel.com>, 
 Asutosh Das <quic_asutoshd@quicinc.com>, 
 Ritesh Harjani <ritesh.list@gmail.com>, Ulf Hansson <ulfh@kernel.org>
Cc: linux-mmc@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Athira Palliprath <palliprath@chromium.org>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796145609; l=1880;
 i=palliprath@chromium.org; h=from:subject:message-id;
 bh=H7bFFGU5y6x9qR6w6sd1hfPvvldMaD6U+hh2YCxrBxM=;
 b=NGyMFnkd2vhOaSJpEdCp2bylj5Zbjk4G20Z7s7w0GTcyalXyKT3zHkf6qum06ssVuBxy1VQi5
 Ivtzu1v0NUYD52H/P0A3vCCoNOpb81jpknAW8l3nSyrep5idM0sL11E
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

Log these error details via pr_err_ratelimited() once per recovery
trigger (after the recovery_halt guard and idle check so normal I/O and
in-progress recoveries emit zero extra messages), including CRI and CRA
when CQHCI_IS_RED is set.

Signed-off-by: Athira Palliprath <palliprath@chromium.org>
---
 drivers/mmc/host/cqhci-core.c | 13 +++++++++++++
 1 file changed, 13 insertions(+)

diff --git a/drivers/mmc/host/cqhci-core.c b/drivers/mmc/host/cqhci-core.c
index a466cd88b..69b125c1e 100644
--- a/drivers/mmc/host/cqhci-core.c
+++ b/drivers/mmc/host/cqhci-core.c
@@ -724,6 +724,19 @@ static void cqhci_error_irq(struct mmc_host *mmc, u32 status, int cmd_error,
 		goto out_unlock;
 	}
 
+	if (status & CQHCI_IS_RED) {
+		u32 cri = cqhci_readl(cq_host, CQHCI_CRI);
+		u32 cra = cqhci_readl(cq_host, CQHCI_CRA);
+
+		pr_err_ratelimited("%s: cqhci: error IRQ status: 0x%08x cmd error %d data error %d TERRI: 0x%08x CRI: 0x%08x CRA: 0x%08x\n",
+				   mmc_hostname(mmc), status, cmd_error,
+				   data_error, terri, cri, cra);
+	} else {
+		pr_err_ratelimited("%s: cqhci: error IRQ status: 0x%08x cmd error %d data error %d TERRI: 0x%08x\n",
+				   mmc_hostname(mmc), status, cmd_error,
+				   data_error, terri);
+	}
+
 	if (CQHCI_TERRI_C_VALID(terri)) {
 		tag = CQHCI_TERRI_C_TASK(terri);
 		slot = &cq_host->slot[tag];

-- 
2.56.1.839.g22a8290db9-goog

