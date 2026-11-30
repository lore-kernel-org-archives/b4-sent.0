From: Anh Nguyen Hoang <anhnh.4work@gmail.com>
Date: Sun, 29 Nov 2026 22:04:59 -0600
Subject: [PATCH] spi: spi-pci1xxxx: Fix out-of-bounds spi_int[] access in
 PIO ISR
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261129-kbug-l032-v1-1-1d8c3bde584e@gmail.com>
X-B4-Tracking: v=1; b=H4sIAOr1DGsC/yXM0QpAMBSA4VfRubZyJlu8ilxsHByENqTk3Q2XX
 /39F3hyTB6K6AJHB3te5gCMI6h7M3ckuAkGmUiFKHMx2r0TU5JKYXWKGpXJFGkI/eqo5fN7ldV
 vv9uB6u0dwH0/OMlK2W0AAAA=
X-Change-ID: 20261129-kbug-l032-b731716a56e7
To: Mark Brown <broonie@kernel.org>
Cc: Thangaraj Samynathan <thangaraj.s@microchip.com>, 
 linux-spi@vger.kernel.org, stable@vger.kernel.org, 
 Anh Nguyen Hoang <anhnh.4work@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796011498; l=2574;
 i=anhnh.4work@gmail.com; s=20261127; h=from:subject:message-id;
 bh=QJn4He4aR8JBMfYzm+B8xD+m+lr1eMkR8PGie8MwWBE=;
 b=oH0FJKZLWtmoBrDEzs1+zwjbPz3rs8JX3OXJGsiMRDXPri+sTr8MBDdvcO5R16nQypXP8Now/
 LMT7XeW4dX5DxpCCq/5uCYPhNMmjuLRu+3h+teI5nw5deMvYTa8i7Xm
X-Developer-Key: i=anhnh.4work@gmail.com; a=ed25519;
 pk=9NJ/0SKqaFZmt1/I5XY11TZSNY2ys6RWB3gvqzrLHmI=
X-Endpoint-Received: by B4 Relay for anhnh.4work@gmail.com/20261127 with auth_id=1662
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

pci1xxxx_spi_isr_io() completes a PIO transfer through
p->parent->spi_int[p->hw_inst]. spi_int[] is filled in probe order
starting at 0, but hw_inst is the hardware instance number. The two
differ on devices with subsystem ID 0x0003 (driver_data 0x11), where
only the second SPI instance is used: probe allocates a single entry,
spi_int[0], and sets its hw_inst to 1.

On those devices the handler reads spi_int[1], past the end of the
array, and passes that pointer to complete() in interrupt context. Even
if this does not crash, the transfer waiting on spi_int[0] is never
woken up and fails with -ETIMEDOUT.

The handler is already passed the right instance, so complete its
spi_xfer_done directly, as the code did before DMA support was added.

Found by an automated code-checking tool.

Fixes: 9538edeb72c9 ("spi: mchp-pci1xxxx: DMA support for copying data to and from SPI Buf")
Cc: stable@vger.kernel.org
Signed-off-by: Anh Nguyen Hoang <anhnh.4work@gmail.com>
---
Not tested on hardware; this needs a PCI1xxxx with subsystem ID 0x0003.

One thing that could not be checked without the device: probe unmasks
SPI_INTR before hw_inst is assigned, so on these devices it touches
instance 0's mask register instead of instance 1's. If that interrupt
is masked after reset, PIO transfers time out with or without this
patch, and probe needs a fix of its own.

v6.9 to v6.16 also have a spi_int[SPI1] lookup in the old DMA interrupt
handler, which this patch does not cover.

Testing:
- Compile-tested on x86_64 (allmodconfig, W=1):
  drivers/spi/spi-pci1xxxx.o; no new warnings.
- checkpatch.pl --strict: no errors or warnings.

This patch was drafted with AI assistance (Claude, claude-fable-5-2).
---
 drivers/spi/spi-pci1xxxx.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/drivers/spi/spi-pci1xxxx.c b/drivers/spi/spi-pci1xxxx.c
index e00b59ed823a..5d3bfa1815e0 100644
--- a/drivers/spi/spi-pci1xxxx.c
+++ b/drivers/spi/spi-pci1xxxx.c
@@ -713,7 +713,7 @@ static irqreturn_t pci1xxxx_spi_isr_io(int irq, void *dev)
 			writel(p->hw_inst, p->parent->dma_offset_bar +
 			       SPI_DMA_WR_DOORBELL_REG);
 		else
-			complete(&p->parent->spi_int[p->hw_inst]->spi_xfer_done);
+			complete(&p->spi_xfer_done);
 		spi_int_fired = IRQ_HANDLED;
 	}
 	writel(regval, p->parent->reg_base + SPI_MST_EVENT_REG_OFFSET(p->hw_inst));

---
base-commit: a8e3a6453f2a83790fa29b462cd8079667912a18
change-id: 20261129-kbug-l032-b731716a56e7

Best regards,
--  
Anh Nguyen Hoang <anhnh.4work@gmail.com>

