From: Long Zhao <longzhao@ambarella.com>
Date: Mon, 14 Dec 2026 16:11:26 +0800
Subject: [PATCH v3 3/3] spi: dw: add Ambarella CV75 quirks
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261214-cv75-spi-v3-3-388f32ffb61e@ambarella.com>
References: <20261214-cv75-spi-v3-0-388f32ffb61e@ambarella.com>
In-Reply-To: <20261214-cv75-spi-v3-0-388f32ffb61e@ambarella.com>
To: Mark Brown <broonie@kernel.org>, linux-spi@vger.kernel.org
Cc: Serge Semin <fancer.lancer@gmail.com>, 
 Conor Dooley <conor+dt@kernel.org>, Long Zhao <zl020895@163.com>, 
 linux-kernel@vger.kernel.org, Long Zhao <longzhao@ambarella.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797235885; l=1641;
 i=longzhao@ambarella.com; s=20260730; h=from:subject:message-id;
 bh=q4sk/7cEevoi+tJycQHqJe9YjhLNlCDIwMFO5PikagQ=;
 b=PAfD145mqcVLWSrMhj1lrLvq5z56DhNz1DuRI1WaobsYntj089dylXmHr1So/8fKT+zUyXnOo
 VB6HbYrPzoQDptASFKelJHb25qtCQcAx/8pmUYeYptVedtKRcEiJT2B
X-Developer-Key: i=longzhao@ambarella.com; a=ed25519;
 pk=/xGhPTOX0/eYsyTWzyjjgAIW1Z/YD+IlnOnvcdRozow=
X-Endpoint-Received: by B4 Relay for longzhao@ambarella.com/20260730 with auth_id=903
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The Ambarella CV75 SPI controller is Ambarella IP, not a Synopsys
DesignWare licensed block, but close enough at the register level to
reuse spi-dw with a small platform hook.

TXFTLR does not support the generic FIFO-depth probe; the FIFO is
32 entries. Set fifo_len in ->init().

This patch is PIO only; DMA is left for a later change once an
Ambarella DMA engine is available.

Signed-off-by: Long Zhao <longzhao@ambarella.com>
---
 drivers/spi/spi-dw-mmio.c | 13 +++++++++++++
 1 file changed, 13 insertions(+)

diff --git a/drivers/spi/spi-dw-mmio.c b/drivers/spi/spi-dw-mmio.c
index 665805dea360..26caf0209ac8 100644
--- a/drivers/spi/spi-dw-mmio.c
+++ b/drivers/spi/spi-dw-mmio.c
@@ -368,6 +368,18 @@ static int dw_spi_jhb100_init(struct platform_device *pdev,
 	return 0;
 }
 
+static int dw_spi_cv75_init(struct platform_device *pdev,
+			    struct dw_spi_mmio *dwsmmio)
+{
+	/*
+	 * Ambarella TXFTLR does not support the generic FIFO-depth
+	 * probe. The FIFO is 32 entries.
+	 */
+	dwsmmio->dws.fifo_len = 32;
+
+	return 0;
+}
+
 static int dw_spi_mmio_probe(struct platform_device *pdev)
 {
 	int (*init_func)(struct platform_device *pdev,
@@ -534,6 +546,7 @@ static const struct of_device_id dw_spi_mmio_of_match[] = {
 	{ .compatible = "canaan,k210-spi", dw_spi_canaan_k210_init},
 	{ .compatible = "amd,pensando-elba-spi", .data = dw_spi_elba_init},
 	{ .compatible = "starfive,jhb100-sfc", .data = dw_spi_jhb100_init},
+	{ .compatible = "ambarella,cv75-spi", .data = dw_spi_cv75_init},
 	{ /* end of table */}
 };
 MODULE_DEVICE_TABLE(of, dw_spi_mmio_of_match);

-- 
2.34.1

