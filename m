From: Long Zhao <longzhao@ambarella.com>
Date: Mon, 14 Dec 2026 16:11:25 +0800
Subject: [PATCH v3 2/3] spi: dw: mask the whole IMR on reset
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261214-cv75-spi-v3-2-388f32ffb61e@ambarella.com>
References: <20261214-cv75-spi-v3-0-388f32ffb61e@ambarella.com>
In-Reply-To: <20261214-cv75-spi-v3-0-388f32ffb61e@ambarella.com>
To: Mark Brown <broonie@kernel.org>, linux-spi@vger.kernel.org
Cc: Serge Semin <fancer.lancer@gmail.com>, 
 Conor Dooley <conor+dt@kernel.org>, Long Zhao <zl020895@163.com>, 
 linux-kernel@vger.kernel.org, Long Zhao <longzhao@ambarella.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797235885; l=1419;
 i=longzhao@ambarella.com; s=20260730; h=from:subject:message-id;
 bh=IIeYdCCV/YCek6vVfu3fBHGRNlCdqE6PfkYweFTey0U=;
 b=OnY0YiKrhYWmRG/3wGiYWJ5pOJ7J5RENPvfEhhr+jkaATNsyS3l+c/N+S4wZGTi4NWa41oElv
 zEh2xIJ+yPLBzQr3DMpLkAKmuPAQyERQU57v7WqmJP5L4x9oOYtm56F
X-Developer-Key: i=longzhao@ambarella.com; a=ed25519;
 pk=/xGhPTOX0/eYsyTWzyjjgAIW1Z/YD+IlnOnvcdRozow=
X-Endpoint-Received: by B4 Relay for longzhao@ambarella.com/20260730 with auth_id=903
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

dw_spi_reset_chip() disables interrupts with dw_spi_mask_intr(dws,
0xff). That helper is a read-modify-write of the low byte, so any bit
above bit 7 keeps its reset value. A controller that resets those bits
unmasked then holds the IRQ line asserted, and spi-dw never services
it.

Write IMR to 0 instead. dw_spi_hw_init() calls reset_chip() on both
probe and resume. Later mask and unmask calls are read-modify-write,
so a bit that is already zero stays zero.

Masking every bit is safe for existing users: no in-tree driver relies
on an IMR bit above bit 7 staying enabled after reset, and new
controllers are more likely to add bits with the same 1=unmask
semantics than to reuse them differently.

Suggested-by: Mark Brown <broonie@kernel.org>
Signed-off-by: Long Zhao <longzhao@ambarella.com>
---
 drivers/spi/spi-dw.h | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/drivers/spi/spi-dw.h b/drivers/spi/spi-dw.h
index 4c548fde89dd..f7a6378a6be5 100644
--- a/drivers/spi/spi-dw.h
+++ b/drivers/spi/spi-dw.h
@@ -320,7 +320,7 @@ static inline void dw_spi_jhb100_mask_intr(struct dw_spi *dws, u32 mask)
 static inline void dw_spi_reset_chip(struct dw_spi *dws)
 {
 	dw_spi_enable_chip(dws, 0);
-	dw_spi_mask_intr(dws, 0xff);
+	dw_writel(dws, DW_SPI_IMR, 0);
 	dw_readl(dws, DW_SPI_ICR);
 	dw_writel(dws, DW_SPI_SER, 0);
 	dw_spi_enable_chip(dws, 1);

-- 
2.34.1

