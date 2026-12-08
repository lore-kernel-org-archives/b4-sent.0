From: Long Zhao <longzhao@ambarella.com>
Subject: [PATCH 0/2] spi: dw: add Ambarella CV75 quirks
Date: Tue, 08 Dec 2026 17:18:24 +0800
Message-Id: <20261208-cv75-spi-v1-0-f445f8090c65@ambarella.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAGDLF2sC/yWNQQ5AMBBFryKz1kSrJXEVsaAGY4F0ECK9u5blS
 95//wFGR8hQJQ84PIlpXQLINAE7tcuIgvrAoDJVSKm0sGdpBG8khgJNr23eqVZC0DeHA11fqm5
 +5qOb0e5xH42JeF/dHb+89y+Dy5HCewAAAA==
X-Change-ID: 20261124-cv75-spi-f6e5d4c3b2a1
To: Mark Brown <broonie@kernel.org>, linux-spi@vger.kernel.org
Cc: Serge Semin <fancer.lancer@gmail.com>, Long Zhao <zl020895@163.com>, 
 linux-kernel@vger.kernel.org, Long Zhao <longzhao@ambarella.com>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, devicetree@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796721522; l=1805;
 i=longzhao@ambarella.com; s=20260730; h=from:subject:message-id;
 bh=eX6glKDgzH3Q5hWouwY4Tp5sv9ZQCisDTendXHft5Xo=;
 b=XuHS58Chj6HupKLBnynypQ0Ncj/5Uc8LhfQMHBoyK7WsND21NcXxg9nGjGS3L7wZbt2xSt9CY
 OoujKZfoq/0ABA3GGwZtztSAVkqYQxw/xu03+OVrzPW6enLKKtKTOBU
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

Please take this series through the SPI tree. The CV75 SoC is already
in linux-next; this series documents ambarella,cv75-spi and adds the
matching spi-dw quirks. The spi0 DT node and CV75_GCLK_SSI clock stay
out of this series.

The ambarella vendor prefix is already in linux-next.

Tested on the CV75 EVK via the local cv75-mix branch with
CONFIG_SPI_DESIGNWARE=y, CONFIG_SPI_DW_MMIO=y and spidev.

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

 .../devicetree/bindings/spi/snps,dw-apb-ssi.yaml     |  1 +
 drivers/spi/spi-dw-core.c                            | 20 +++++++++++++++++++-
 drivers/spi/spi-dw-mmio.c                            | 16 ++++++++++++++++
 drivers/spi/spi-dw.h                                 |  3 +++
 4 files changed, 39 insertions(+), 1 deletion(-)
---
base-commit: 34cf6dafc47441dfb6b356a095b89c3585a93714
change-id: 20261124-cv75-spi-f6e5d4c3b2a1

Best regards,
--  
Long Zhao <longzhao@ambarella.com>

