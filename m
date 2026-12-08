From: Long Zhao <longzhao@ambarella.com>
Date: Tue, 08 Dec 2026 17:18:26 +0800
Subject: [PATCH 2/2] spi: dw: add Ambarella CV75 quirks
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261208-cv75-spi-v1-2-f445f8090c65@ambarella.com>
References: <20261208-cv75-spi-v1-0-f445f8090c65@ambarella.com>
In-Reply-To: <20261208-cv75-spi-v1-0-f445f8090c65@ambarella.com>
To: Mark Brown <broonie@kernel.org>, linux-spi@vger.kernel.org
Cc: Serge Semin <fancer.lancer@gmail.com>, Long Zhao <zl020895@163.com>, 
 linux-kernel@vger.kernel.org, Long Zhao <longzhao@ambarella.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796721522; l=4681;
 i=longzhao@ambarella.com; s=20260730; h=from:subject:message-id;
 bh=lvV3ef7s9kY1hMRhM8381cxsV68vMg88p/oJ0D/0D5w=;
 b=eS5BzqSXN6OXim0gtab+cpGS8olEN6XHxIgQuPQwxzFyo2VzFywp0o8NGL8WK7EmkOIBqO0Nj
 biYb6rgN4KyBbbhIUJP8PRWvGG+L5GZdvX72D3V6gdr52MDa++88Qn3
X-Developer-Key: i=longzhao@ambarella.com; a=ed25519;
 pk=/xGhPTOX0/eYsyTWzyjjgAIW1Z/YD+IlnOnvcdRozow=
X-Endpoint-Received: by B4 Relay for longzhao@ambarella.com/20260730 with auth_id=903
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The Ambarella CV75 SPI controller is Ambarella IP, not a Synopsys
DesignWare licensed block. At the register level it is close enough
to DW APB SSI that a full custom SPI driver is unnecessary: reuse
spi-dw with small platform quirks.

Quirks:
- CTRLR0 bit 17 residue flush
- IMR[10:8] reset-unmasked; write IMR=0 (mask_intr(0xff) is not enough)
- TXFTLR is 7-bit while FIFO depth is 32; hard-code fifo_len

DMA support is left for a later change once an Ambarella DMA engine
is available (0x50/0x54 are not DMATDLR/DMARDLR on this IP).

Signed-off-by: Long Zhao <longzhao@ambarella.com>
---
 drivers/spi/spi-dw-core.c | 20 +++++++++++++++++++-
 drivers/spi/spi-dw-mmio.c | 16 ++++++++++++++++
 drivers/spi/spi-dw.h      |  3 +++
 3 files changed, 38 insertions(+), 1 deletion(-)

diff --git a/drivers/spi/spi-dw-core.c b/drivers/spi/spi-dw-core.c
index ad8aad958c76..33de16e23d07 100644
--- a/drivers/spi/spi-dw-core.c
+++ b/drivers/spi/spi-dw-core.c
@@ -229,6 +229,10 @@ static irqreturn_t dw_spi_transfer_handler(struct dw_spi *dws)
 	dw_reader(dws);
 	if (!dws->rx_len) {
 		dw_spi_mask_intr(dws, 0xff);
+		if (dws->caps & DW_SPI_CAP_AMBARELLA_WIDE_IMR) {
+			dw_writel(dws, DW_SPI_IMR, 0);
+			dw_readl(dws, DW_SPI_ICR);
+		}
 		spi_finalize_current_transfer(dws->ctlr);
 	} else if (dws->rx_len <= dw_readl(dws, DW_SPI_RXFTLR)) {
 		dw_writel(dws, DW_SPI_RXFTLR, dws->rx_len - 1);
@@ -254,11 +258,21 @@ static irqreturn_t dw_spi_irq(int irq, void *dev_id)
 	struct dw_spi *dws = spi_controller_get_devdata(ctlr);
 	u16 irq_status = dw_readl(dws, DW_SPI_ISR) & DW_SPI_INT_MASK;
 
-	if (!irq_status)
+	if (!irq_status) {
+		if (dws->caps & DW_SPI_CAP_AMBARELLA_WIDE_IMR) {
+			dw_writel(dws, DW_SPI_IMR, 0);
+			dw_readl(dws, DW_SPI_ICR);
+			return IRQ_HANDLED;
+		}
 		return IRQ_NONE;
+	}
 
 	if (!ctlr->cur_msg) {
 		dw_spi_mask_intr(dws, 0xff);
+		if (dws->caps & DW_SPI_CAP_AMBARELLA_WIDE_IMR) {
+			dw_writel(dws, DW_SPI_IMR, 0);
+			dw_readl(dws, DW_SPI_ICR);
+		}
 		return IRQ_HANDLED;
 	}
 
@@ -286,6 +300,10 @@ static u32 dw_spi_prepare_cr0(struct dw_spi *dws, struct spi_device *spi)
 		/* CTRLR0[11] Shift Register Loop */
 		if (spi->mode & SPI_LOOP)
 			cr0 |= DW_PSSI_CTRLR0_SRL;
+
+		/* CTRLR0[17] Residue flush, Ambarella extension */
+		if (dws->caps & DW_SPI_CAP_AMBARELLA_RESIDUE)
+			cr0 |= DW_AMBARELLA_CTRLR0_RESIDUE;
 	} else {
 		/* CTRLR0[ 7: 6] Frame Format */
 		cr0 |= FIELD_PREP(DW_HSSI_CTRLR0_FRF_MASK, DW_SPI_CTRLR0_FRF_MOTO_SPI);
diff --git a/drivers/spi/spi-dw-mmio.c b/drivers/spi/spi-dw-mmio.c
index 603e81a92c57..c361efc5ee0d 100644
--- a/drivers/spi/spi-dw-mmio.c
+++ b/drivers/spi/spi-dw-mmio.c
@@ -216,6 +216,21 @@ static int dw_spi_pssi_init(struct platform_device *pdev,
 	return 0;
 }
 
+static int dw_spi_cv75_init(struct platform_device *pdev,
+			    struct dw_spi_mmio *dwsmmio)
+{
+	struct dw_spi *dws = &dwsmmio->dws;
+
+	dws->caps |= DW_SPI_CAP_AMBARELLA_RESIDUE |
+		     DW_SPI_CAP_AMBARELLA_WIDE_IMR;
+
+	/* TXFTLR is 7-bit; depth is 32, so the generic probe over-detects. */
+	dws->fifo_len = 32;
+	dw_writel(dws, DW_SPI_IMR, 0);
+
+	return 0;
+}
+
 static int dw_spi_hssi_init(struct platform_device *pdev,
 			    struct dw_spi_mmio *dwsmmio)
 {
@@ -436,6 +451,7 @@ static const struct of_device_id dw_spi_mmio_of_match[] = {
 	{ .compatible = "mscc,ocelot-spi", .data = dw_spi_mscc_ocelot_init},
 	{ .compatible = "mscc,jaguar2-spi", .data = dw_spi_mscc_jaguar2_init},
 	{ .compatible = "amazon,alpine-dw-apb-ssi", .data = dw_spi_alpine_init},
+	{ .compatible = "ambarella,cv75-spi", .data = dw_spi_cv75_init},
 	{ .compatible = "renesas,rzn1-spi", .data = dw_spi_pssi_init},
 	{ .compatible = "snps,dwc-ssi-1.01a", .data = dw_spi_hssi_init},
 	{ .compatible = "snps,dwc-ssi-2.00a", .data = dw_spi_hssi_init},
diff --git a/drivers/spi/spi-dw.h b/drivers/spi/spi-dw.h
index 2f2debc64e73..0b7c1698029d 100644
--- a/drivers/spi/spi-dw.h
+++ b/drivers/spi/spi-dw.h
@@ -32,6 +32,8 @@
 /* DW SPI controller capabilities */
 #define DW_SPI_CAP_CS_OVERRIDE		BIT(0)
 #define DW_SPI_CAP_DFS32		BIT(1)
+#define DW_SPI_CAP_AMBARELLA_RESIDUE	BIT(2)
+#define DW_SPI_CAP_AMBARELLA_WIDE_IMR	BIT(3)
 
 /* Register offsets (Generic for both DWC APB SSI and DWC SSI IP-cores) */
 #define DW_SPI_CTRLR0			0x00
@@ -85,6 +87,7 @@
 #define DW_PSSI_CTRLR0_SLV_OE			BIT(10)
 #define DW_PSSI_CTRLR0_SRL			BIT(11)
 #define DW_PSSI_CTRLR0_CFS			BIT(12)
+#define DW_AMBARELLA_CTRLR0_RESIDUE		BIT(17)
 
 /* Bit fields in CTRLR0 (DWC SSI with AHB interface) */
 #define DW_HSSI_CTRLR0_DFS_MASK			GENMASK(4, 0)

-- 
2.34.1

