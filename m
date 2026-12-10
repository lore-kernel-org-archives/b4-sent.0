From: Long Zhao <longzhao@ambarella.com>
Date: Thu, 10 Dec 2026 12:46:34 +0800
Subject: [PATCH v2 2/2] spi: dw: add Ambarella CV75 quirks
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261210-cv75-spi-v2-2-8a2d99a83213@ambarella.com>
References: <20261210-cv75-spi-v2-0-8a2d99a83213@ambarella.com>
In-Reply-To: <20261210-cv75-spi-v2-0-8a2d99a83213@ambarella.com>
To: Mark Brown <broonie@kernel.org>, linux-spi@vger.kernel.org
Cc: Serge Semin <fancer.lancer@gmail.com>, Long Zhao <zl020895@163.com>, 
 linux-kernel@vger.kernel.org, Long Zhao <longzhao@ambarella.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796878006; l=2489;
 i=longzhao@ambarella.com; s=20260730; h=from:subject:message-id;
 bh=aEgyijxN9g2mcGk9WgymZjK6MYqAWw670YfHkcAd7p0=;
 b=4bLZQuU0GA/wgONMNdAJs6NEiCkR3A6/7jfQFrZXv/bh4gY46hO5PWvuQmMx1QuqWy2r0bNB9
 IlIe7VQn7RnDeMIRygeu0wsMT7J8QwGwfYYQ6Lrq2CmsEzU2HYsZhZg
X-Developer-Key: i=longzhao@ambarella.com; a=ed25519;
 pk=/xGhPTOX0/eYsyTWzyjjgAIW1Z/YD+IlnOnvcdRozow=
X-Endpoint-Received: by B4 Relay for longzhao@ambarella.com/20260730 with auth_id=903
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The Ambarella CV75 SPI controller is Ambarella IP, not a Synopsys
DesignWare licensed block, but close enough at the register level to
reuse spi-dw with a small platform hook.

IMR[10:8] are Ambarella-only and reset unmasked, while
dw_spi_mask_intr() and dw_spi_umask_intr() are read-modify-write on
the [7:0] byte. Bit 9 (transfer_done) is master only, fires at the
end of every transfer, and is never serviced by spi-dw, so leaving it
unmasked keeps the IRQ line asserted. Clear IMR in ->init() and on
resume instead of touching the shared IRQ paths.

TXFTLR does not support the generic FIFO-depth probe; the FIFO is
32 entries. Set fifo_len in ->init().

This patch is PIO only; DMA is left for a later change once an
Ambarella DMA engine is available.

Signed-off-by: Long Zhao <longzhao@ambarella.com>
---
 drivers/spi/spi-dw-mmio.c | 27 +++++++++++++++++++++++++++
 1 file changed, 27 insertions(+)

diff --git a/drivers/spi/spi-dw-mmio.c b/drivers/spi/spi-dw-mmio.c
index 665805dea360..f4f6f8ad7d3f 100644
--- a/drivers/spi/spi-dw-mmio.c
+++ b/drivers/spi/spi-dw-mmio.c
@@ -220,6 +220,32 @@ static int dw_spi_pssi_init(struct platform_device *pdev,
 	return 0;
 }
 
+static int dw_spi_cv75_resume(struct dw_spi_mmio *dwsmmio)
+{
+	dw_writel(&dwsmmio->dws, DW_SPI_IMR, 0);
+
+	return 0;
+}
+
+static int dw_spi_cv75_init(struct platform_device *pdev,
+			    struct dw_spi_mmio *dwsmmio)
+{
+	struct dw_spi *dws = &dwsmmio->dws;
+
+	/*
+	 * Ambarella TXFTLR does not support the generic FIFO-depth
+	 * probe. The FIFO is 32 entries.
+	 */
+	dws->fifo_len = 32;
+
+	/* IMR[10:8] are reset unmasked; the generic mask covers [7:0]. */
+	dw_writel(dws, DW_SPI_IMR, 0);
+
+	dwsmmio->platform_resume = dw_spi_cv75_resume;
+
+	return 0;
+}
+
 static int dw_spi_hssi_init(struct platform_device *pdev,
 			    struct dw_spi_mmio *dwsmmio)
 {
@@ -522,6 +548,7 @@ static const struct of_device_id dw_spi_mmio_of_match[] = {
 	{ .compatible = "mscc,ocelot-spi", .data = dw_spi_mscc_ocelot_init},
 	{ .compatible = "mscc,jaguar2-spi", .data = dw_spi_mscc_jaguar2_init},
 	{ .compatible = "amazon,alpine-dw-apb-ssi", .data = dw_spi_alpine_init},
+	{ .compatible = "ambarella,cv75-spi", .data = dw_spi_cv75_init},
 	{ .compatible = "renesas,rzn1-spi", .data = dw_spi_pssi_init},
 	{ .compatible = "snps,dwc-ssi-1.01a", .data = dw_spi_hssi_init},
 	{ .compatible = "snps,dwc-ssi-2.00a", .data = dw_spi_hssi_init},

-- 
2.34.1

