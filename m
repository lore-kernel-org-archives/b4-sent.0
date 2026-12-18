From: Gleb Pesin <dormancygrace@gmail.com>
Date: Fri, 18 Dec 2026 12:38:07 +0200
Subject: [PATCH] mmc: sdhci-cadence: leave CQE completion status to the
 controller
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261218-cdns-cqe-int-v1-1-a959649ba63b@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/x2MQQqAIBAAvxJ7TkgTkb4SHUzX2ouVRgTi31s6z
 sBMhYKZsMDUVcj4UKEjMci+A7+7tKGgwAxqUEYqaYUPqQh/sU+3cKvB0RttdVTAyZkx0vvv5qW
 1DxXVfLBeAAAA
X-Change-ID: 20261218-cdns-cqe-int-ab6e3c6484f2
To: Adrian Hunter <adrian.hunter@intel.com>, Ulf Hansson <ulfh@kernel.org>
Cc: linux-mmc@vger.kernel.org, linux-kernel@vger.kernel.org, 
 pawell@cadence.com, mparab@cadence.com, razb@mobileye.com, 
 sjakhade@cadence.com, blarson@amd.com, rohan1sj@cadence.com, 
 mpillai@cadence.com, Gleb Pesin <dormancygrace@gmail.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797590288; l=6236;
 i=dormancygrace@gmail.com; s=20261006; h=from:subject:message-id;
 bh=sZlg/+2WfsjU2OQP+voYt4CUcsYQYgUa3Am2BJ2ocG0=;
 b=piv+W8FLn8QZ5law1Gwwti4T0qTmQZzOXbwz90bMwpH4aMvQFoxTDRGRzrOOrzTh/wxVWloEP
 2V/fBaFXewSDPD22TkuW60noSK51Vh0SRQZvv8JElDgqjvv3BzFxTAI
X-Developer-Key: i=dormancygrace@gmail.com; a=ed25519;
 pk=Ha8pk6XE0bhPh/mNtu1MKWgYqiX+CxZdhLyDR1rgD/M=
X-Endpoint-Received: by B4 Relay for dormancygrace@gmail.com/20261006 with auth_id=1121
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

With the CQE running, the Cadence controller sets Command Complete and
Transfer Complete in the normal interrupt status enable register on its
own and latches them for the commands the CQE issues. sdhci_cqe_irq()
treats them as unexpected and clears them. The CQE needs them: once they
are cleared, a queued task stays pending on the device, the request times
out and the CQE fails to halt. Writing the enable register back to
host->cqe_ier stalls the queue the same way.

Leave the two bits alone while the CQE is on and clear them in the
disable path, before sdhci_cqe_disable() enables them as interrupts
again.

Assisted-by: LLM
Signed-off-by: Gleb Pesin <dormancygrace@gmail.com>
---
This applies on top of the v4 series "CQE support for cadence eMMC host
controller":
https://lore.kernel.org/linux-mmc/20260825-cdns_sdhci_cqe-support-v4-2-e9f72e338373@cadence.com/

Rohan, if the change looks right to you, please fold it into v5 of
"mmc: sdhci-cadence: Add CQE support".

I ran v4 on the Axera AX630C (Sipeed NanoKVM Pro). It has a Cadence
SD4HC with a CQE at offset 0x400 (CQHCI version 5.10) and an eMMC in
HS400 enhanced strobe at 200 MHz. The CQE enables, but the first
sustained read stalls:

  mmc0: CQE: Unexpected interrupt 0x00000001.
  mmc0: sdhci: Int enab:  0x02ff4003 | Sig enab: 0x02ff4000
  mmc0: CQE: Unexpected interrupt 0x00000002.
  mmc0: cqhci: timeout for tag 0, qcnt 8
  mmc0: cqhci: Doorbell:  0x000003f3 | TCN:      0x00000000
  mmc0: cqhci: Dev queue: 0x00000000 | Dev Pend: 0x00000001
  mmc0: running CQE recovery
  mmc0: cqhci: Failed to halt

SDHCI_INT_ENABLE reads 0x02ff4000 right after sdhci_cqe_enable(), as
written from host->cqe_ier, and 0x02ff4003 by the first error. I found
no write of bits 0 and 1 in the driver in between, so the controller
seems to set Command Complete and Transfer Complete itself and to latch them
for the commands the CQE issues. sdhci_cqe_irq() treats them as
unexpected and clears them, and from then on a task stays pending on
the device.

What I tried, each under the same load (parallel 4 KiB direct reads
plus a sequential reader):

- Acknowledging the two bits in the ->irq hook before
  sdhci_cqe_irq(): same stall.
- Writing SDHCI_INT_ENABLE back to host->cqe_ier on each interrupt:
  same stall.
- Setting CQHCI_SSC1 to its reset value 0x00011000 (it reads 0 on this
  controller): same stall.
- Leaving the two bits alone while the CQE is on and clearing them
  before sdhci_cqe_disable(): no stall.

Does the SD4HC documentation say that the CQE owns these two status
bits while it runs? As
the bits stay set while the CQE runs, sdhci_irq() re-reads the status a
few more times per interrupt (about 7 passes per interrupt here). I
could not measure a CPU cost from that: a background CPU load got the
same share with and without the CQE.

With the change, on top of v4 on v7.3.9 (plus the AX630C platform
patches and a change that keeps Elba out of the CQE path):

- 30 rounds of parallel direct and buffered reads plus ext4 writes,
  with full reads of the boot partitions in parallel, so the CQE turns
  off and on at every partition switch. The written files are read back
  after dropping the page cache: no mismatch and no MMC error.
- Data errors injected on CQE interrupts (a debug build that passes
  -EILSEQ to cqhci_irq()): the recovery runs, the data read across it
  is intact and the queue goes on.
- Parallel 4 KiB direct reads with 8 streams: 25,300/s with the CQE,
  17,200/s without it. Writes: 23,100/s and 12,700/s.

One thing I have not explained yet: a round with an injected error takes
10-24 s instead of about 3 s.
---
 drivers/mmc/host/sdhci-cadence.c | 31 ++++++++++++++++++++++++++++++-
 1 file changed, 30 insertions(+), 1 deletion(-)

diff --git a/drivers/mmc/host/sdhci-cadence.c b/drivers/mmc/host/sdhci-cadence.c
index bc1ae39f5..6cf8b33d0 100644
--- a/drivers/mmc/host/sdhci-cadence.c
+++ b/drivers/mmc/host/sdhci-cadence.c
@@ -392,11 +392,40 @@ static void sdhci_cdns_set_uhs_signaling(struct sdhci_host *host,
 		sdhci_set_uhs_signaling(host, timing);
 }
 
+/*
+ * While the CQE runs, the controller sets Command Complete and Transfer
+ * Complete in the normal interrupt status enable register on its own (it
+ * reads back with them set although only host->cqe_ier was written) and
+ * latches them for the commands the CQE issues. The CQE needs these bits:
+ * clearing them from the driver leaves a queued task pending on the device
+ * and the CQE never finishes it (the request times out and the CQE fails to
+ * halt); writing the enable register back has the same effect. Leave them
+ * to the controller while the CQE is on and clear them when it is disabled
+ * (the queue is idle or halted by then). They stay set meanwhile, so
+ * sdhci_irq() reads the status a few more times per interrupt.
+ */
+#define SDHCI_CDNS_CQE_OWNED_INT	(SDHCI_INT_RESPONSE | SDHCI_INT_DATA_END)
+
+static void sdhci_cdns_cqe_disable(struct mmc_host *mmc, bool recovery)
+{
+	struct sdhci_host *host = mmc_priv(mmc);
+
+	/* Before sdhci_cqe_disable() enables them as interrupts again */
+	sdhci_writel(host, SDHCI_CDNS_CQE_OWNED_INT, SDHCI_INT_STATUS);
+	sdhci_cqe_disable(mmc, recovery);
+}
+
 static u32 sdhci_cdns_cqhci_irq(struct sdhci_host *host, u32 intmask)
 {
 	int cmd_err = 0;
 	int data_err = 0;
 
+	if (host->cqe_on) {
+		intmask &= ~SDHCI_CDNS_CQE_OWNED_INT;
+		if (!intmask)
+			return 0;
+	}
+
 	/* return original intmask to be handled by other handlers if it's not a CQE interrupt */
 	if (!sdhci_cqe_irq(host, intmask, &cmd_err, &data_err))
 		return intmask;
@@ -408,7 +437,7 @@ static u32 sdhci_cdns_cqhci_irq(struct sdhci_host *host, u32 intmask)
 
 static const struct cqhci_host_ops sdhci_cdns_cqhci_ops = {
 	.enable		= sdhci_cqe_enable,
-	.disable	= sdhci_cqe_disable,
+	.disable	= sdhci_cdns_cqe_disable,
 };
 
 static int sdhci_cdns_cqe_add_host(struct sdhci_host *host, struct platform_device *pdev)

---
base-commit: bf4a70a5a6bc87cff3929a19c11fe30906a58039
change-id: 20261218-cdns-cqe-int-ab6e3c6484f2

Best regards,
-- 
Gleb Pesin <dormancygrace@gmail.com>

