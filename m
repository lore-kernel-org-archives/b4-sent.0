From: Long Zhao <longzhao@ambarella.com>
Subject: [PATCH v3 0/3] spi: dw: add Ambarella CV75 quirks
Date: Mon, 14 Dec 2026 16:11:23 +0800
Message-Id: <20261214-cv75-spi-v3-0-388f32ffb61e@ambarella.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAKukH2sC/12NTQ7CIBgFr2JYi4EPqNSV9zAuKAWL6V+gEk3Tu
 wvtwsblJG/mzSgY70xAl8OMvIkuuKFPwI4HpBvVPwx2dWIEBApKgWMdzwKH0WFbGFFzzSpQFKX
 56I117zV1u28cXtXT6Cn7edG4MA3+s35FmndbFoj8ZSPFBFvOhZWkJLoQV9VVypu2VSc9dCinI
 +xkSnYyJFkqqMtSSQaU/cvLsnwBCR7WO/MAAAA=
X-Change-ID: 20261124-cv75-spi-f6e5d4c3b2a1
To: Mark Brown <broonie@kernel.org>, linux-spi@vger.kernel.org
Cc: Serge Semin <fancer.lancer@gmail.com>, 
 Conor Dooley <conor+dt@kernel.org>, Long Zhao <zl020895@163.com>, 
 linux-kernel@vger.kernel.org, Long Zhao <longzhao@ambarella.com>, 
 Conor Dooley <conor.dooley@microchip.com>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, devicetree@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797235885; l=2851;
 i=longzhao@ambarella.com; s=20260730; h=from:subject:message-id;
 bh=gkZdUVjExzB4Q5y8jpLzD0sfry8WdLNG2TOK5xfSxEE=;
 b=hnwG0I4pqqSSA8WpjjGfWyWy3z2rnMBBq6o9ddfFhmA6XFOz4OzfCTKFxxs1Q7vYlWNV84Unb
 oHkskRt5jbsB095y/BIpBW+wQfEWtwe3bwdsLLuipPqQHiFcSV5AdDM
X-Developer-Key: i=longzhao@ambarella.com; a=ed25519;
 pk=/xGhPTOX0/eYsyTWzyjjgAIW1Z/YD+IlnOnvcdRozow=
X-Endpoint-Received: by B4 Relay for longzhao@ambarella.com/20260730 with auth_id=903
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The Ambarella CV75 SPI controller is Ambarella IP, not a Synopsys
DesignWare licensed block, but close enough at the register level to
reuse spi-dw with a small platform hook in spi-dw-mmio.c.

Where it differs from DW APB SSI:

- IMR[10:8] are Ambarella-only and reset unmasked. Bit 9
  (transfer_done) is master only and has no handler in spi-dw; if
  left at its reset value the IRQ line stays asserted.
- TXFTLR does not support the generic FIFO-depth probe; the FIFO is
  32 entries.
- 0x50/0x54 are not DMATDLR/DMARDLR.
- CTRLR0[17] is a residue-flush bit: it asserts the RX DMA request
  when a transfer ends below the RX threshold, and is inert without
  DMA.

This series handles PIO only: write IMR to 0 in dw_spi_reset_chip()
so those bits cannot assert the IRQ line, and set fifo_len=32 in
->init(). DMA, and with it CTRLR0[17], is left for a later change
once an Ambarella DMA engine is available.

The spi0 DT node and CV75_GCLK_SSI clock stay out of this series.

Tested on the CV75 EVK with CONFIG_SPI_DESIGNWARE=y,
CONFIG_SPI_DW_MMIO=y and spidev, MOSI shorted to MISO
(linux-next 20261204).

Changes in v3:
- write IMR to 0 in dw_spi_reset_chip() instead of a CV75 hook. (Mark)
- drop the Ambarella resume hook; the quirk only sets fifo_len.
- drop Conor's Acked-by: it was for the v1 fallback binding, and v2
  made the compatible standalone. Please re-ack if it looks right.
- Link to v2: https://lore.kernel.org/all/20261210-cv75-spi-v2-0-8a2d99a83213@ambarella.com/

Changes in v2:
- binding: make ambarella,cv75-spi a standalone compatible; the
  generic snps,dw-apb-ssi path cannot operate CV75. (Sashiko)
- rebase onto current linux-next (20261204); v1 did not apply. (Mark)
- mask IMR[10:8] from ->init() and on resume instead of touching
  the shared IRQ paths.
- drop the CTRLR0[17] residue-flush bit; DMA is not in this series.
- Link to v1: https://lore.kernel.org/r/20261208-cv75-spi-v1-0-f445f8090c65@ambarella.com

To: Mark Brown <broonie@kernel.org>
To: linux-spi@vger.kernel.org
Cc: Serge Semin <fancer.lancer@gmail.com>
Cc: Conor Dooley <conor+dt@kernel.org>
Cc: Long Zhao <zl020895@163.com>
Cc: linux-kernel@vger.kernel.org

Signed-off-by: Long Zhao <longzhao@ambarella.com>
---
Long Zhao (3):
      dt-bindings: spi: add ambarella,cv75-spi
      spi: dw: mask the whole IMR on reset
      spi: dw: add Ambarella CV75 quirks

 Documentation/devicetree/bindings/spi/snps,dw-apb-ssi.yaml |  2 ++
 drivers/spi/spi-dw-mmio.c                                  | 13 +++++++++++++
 drivers/spi/spi-dw.h                                       |  2 +-
 3 files changed, 16 insertions(+), 1 deletion(-)
---
base-commit: 29beb21c21ada7207692b2d69fc58dcd15dab6e9
change-id: 20261124-cv75-spi-f6e5d4c3b2a1

Best regards,
--  
Long Zhao <longzhao@ambarella.com>

