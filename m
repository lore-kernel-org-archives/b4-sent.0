From: Long Zhao <longzhao@ambarella.com>
Subject: [PATCH v2 0/2] spi: dw: add Ambarella CV75 quirks
Date: Thu, 10 Dec 2026 12:46:32 +0800
Message-Id: <20261210-cv75-spi-v2-0-8a2d99a83213@ambarella.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAKkuGmsC/0WNyw6CMBBFf4XM2pq2tois/A/DopSpjAFKWmw0h
 H+Xx8LlSc49d4aIgTBCmc0QMFEkP6wgTxnY1gxPZNSsDJLLXAipmE1XzeJIzOWoG2UvtTQCVn0
 M6Oizpx7VwfFdv9BO234zWoqTD9/9K4nNO7KSF/9sEowzp5R2Bb9xm+u76WsTsOvM2foeqmVZf
 jI/N6W2AAAA
X-Change-ID: 20261124-cv75-spi-f6e5d4c3b2a1
To: Mark Brown <broonie@kernel.org>, linux-spi@vger.kernel.org
Cc: Serge Semin <fancer.lancer@gmail.com>, Long Zhao <zl020895@163.com>, 
 linux-kernel@vger.kernel.org, Long Zhao <longzhao@ambarella.com>, 
 Conor Dooley <conor.dooley@microchip.com>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, devicetree@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796878006; l=2419;
 i=longzhao@ambarella.com; s=20260730; h=from:subject:message-id;
 bh=Jqg/GDFJ41gdkC2cIFdq9ogR77p789fUwCMMPVLs0k0=;
 b=lLvXBGYnGXigz9kLpXTdQPBIo47EkLRoDwuzRODI5we8NOmT4SGp/9nWavLOheOsuEUQCJ3JD
 gAEdv8WT95mCDQn0pTX0StDurxugMMXnW5c6NnXGnJuS9K5DSgeIn3B
X-Developer-Key: i=longzhao@ambarella.com; a=ed25519;
 pk=/xGhPTOX0/eYsyTWzyjjgAIW1Z/YD+IlnOnvcdRozow=
X-Endpoint-Received: by B4 Relay for longzhao@ambarella.com/20260730 with auth_id=903
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The Ambarella CV75 SPI controller is Ambarella IP, not a Synopsys
DesignWare licensed block, but close enough at the register level to
reuse spi-dw with a small platform hook in spi-dw-mmio.c.

Where it differs from DW APB SSI:

- IMR[10:8] are Ambarella-only and reset unmasked, while the generic
  mask/unmask path only covers [7:0]. Bit 9 (transfer_done) is master
  only, fires at the end of every transfer, and is never serviced by
  spi-dw, so the IRQ line stays asserted.
- TXFTLR does not support the generic FIFO-depth probe; the FIFO is
  32 entries.
- 0x50/0x54 are not DMATDLR/DMARDLR.
- CTRLR0[17] is a residue-flush bit: it asserts the RX DMA request
  when a transfer ends below the RX threshold, and is inert without
  DMA.

This series handles PIO only: clear IMR in ->init() and on resume,
and set fifo_len=32 in ->init(). DMA, and with it CTRLR0[17], is left
for a later change once an Ambarella DMA engine is available.

Please take this series through the SPI tree. The spi0 DT node and
CV75_GCLK_SSI clock stay out of this series.

Tested on the CV75 EVK via the local cv75-mix branch with
CONFIG_SPI_DESIGNWARE=y, CONFIG_SPI_DW_MMIO=y and spidev, looping
transfers with MOSI shorted to MISO (linux-next 20261204).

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
Cc: Long Zhao <zl020895@163.com>
Cc: linux-kernel@vger.kernel.org

Signed-off-by: Long Zhao <longzhao@ambarella.com>
---
Long Zhao (2):
      dt-bindings: spi: add ambarella,cv75-spi
      spi: dw: add Ambarella CV75 quirks

 .../devicetree/bindings/spi/snps,dw-apb-ssi.yaml   |  2 ++
 drivers/spi/spi-dw-mmio.c                          | 27 ++++++++++++++++++++++
 2 files changed, 29 insertions(+)
---
base-commit: 29beb21c21ada7207692b2d69fc58dcd15dab6e9
change-id: 20261124-cv75-spi-f6e5d4c3b2a1

Best regards,
--  
Long Zhao <longzhao@ambarella.com>

