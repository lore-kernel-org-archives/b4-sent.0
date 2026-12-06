From: Arun Iyengar <aiyengar1990@gmail.com>
Date: Sun, 06 Dec 2026 07:00:19 +0000
Subject: [PATCH v7 2/2] media: verisilicon: Reset the VDPU2 decoder after
 an error
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261206-vdpu2-errreset-v7-2-7229b820ade3@gmail.com>
References: <20261206-vdpu2-errreset-v7-0-7229b820ade3@gmail.com>
In-Reply-To: <20261206-vdpu2-errreset-v7-0-7229b820ade3@gmail.com>
To: Nicolas Dufresne <nicolas.dufresne@collabora.com>, 
 Benjamin Gaignard <benjamin.gaignard@collabora.com>, 
 Philipp Zabel <p.zabel@pengutronix.de>, 
 Mauro Carvalho Chehab <mchehab@kernel.org>, 
 Heiko Stuebner <heiko@sntech.de>, Jonas Karlman <jonas@kwiboo.se>, 
 Boris Brezillon <boris.brezillon@collabora.com>, 
 Hans Verkuil <hverkuil@kernel.org>
Cc: linux-media@vger.kernel.org, linux-rockchip@lists.infradead.org, 
 linux-arm-kernel@lists.infradead.org, linux-kernel@vger.kernel.org, 
 Arun Iyengar <aiyengar1990@gmail.com>, stable@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796540418; l=3791;
 i=aiyengar1990@gmail.com; s=20261110; h=from:subject:message-id;
 bh=SIxz14HQTNL80C8FTlcf422vb2xQ6y1gjCFf6DwnB5E=;
 b=Ku5X6MJtXNejzt95TFZH7EUDIp1X4eqneiSYKO9YO/hPQGo7X24KAjLDF0vPrFNc6BBHOee2g
 dohBd6GQcd5Bw3x57wqprNvO68f7Rf3NE56mrJ+NGsitZ0qjI5RPGT0
X-Developer-Key: i=aiyengar1990@gmail.com; a=ed25519;
 pk=zXpRgUTrhaFe6jLyPqbBy3ccfkj04w0g2690Wv3mg+0=
X-Endpoint-Received: by B4 Relay for aiyengar1990@gmail.com/20261110 with auth_id=1480
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

After a buffer empty interrupt the VDPU2 core stays enabled, waiting for
more stream, but the handler finishes the job. On the RK3588 VPU121 the
core then read IOVA 0 until the hardware timeout and left the IOMMU in
page fault.

Lay the handler out like hantro_g2_irq() after Nicolas Dufresne's commit
19c286b75507 ("media: verisilicon: Fix CPU stalls on G2 bus error"):
ignore interrupts the decoder did not raise and report the error type.
Where G2 lets a still enabled core run into its timeout, soft-reset it,
then fail the job. rockchip_vpu2_dec_reset() now waits for the reset too.

Fixes: 879dee56a40c ("media: rockchip/vpu: Add MPEG2 decoding support to RK3399")
Cc: stable@vger.kernel.org
Signed-off-by: Arun Iyengar <aiyengar1990@gmail.com>
---
 .../media/platform/verisilicon/rockchip_vpu_hw.c   | 50 +++++++++++++++++++---
 1 file changed, 44 insertions(+), 6 deletions(-)

diff --git a/drivers/media/platform/verisilicon/rockchip_vpu_hw.c b/drivers/media/platform/verisilicon/rockchip_vpu_hw.c
index 5784140f729f..c9e553fd2e79 100644
--- a/drivers/media/platform/verisilicon/rockchip_vpu_hw.c
+++ b/drivers/media/platform/verisilicon/rockchip_vpu_hw.c
@@ -7,6 +7,7 @@
  */
 
 #include <linux/clk.h>
+#include <linux/iopoll.h>
 
 #include "hantro.h"
 #include "hantro_av1.h"
@@ -385,21 +386,59 @@ static irqreturn_t rockchip_vpu1_vepu_irq(int irq, void *dev_id)
 	return IRQ_HANDLED;
 }
 
+static void rockchip_vpu2_dec_soft_reset(struct hantro_dev *vpu)
+{
+	u32 val;
+
+	vdpu_write(vpu, 0, VDPU_REG_EN_FLAGS);
+	vdpu_write(vpu, 1, VDPU_REG_SOFT_RESET);
+	if (read_poll_timeout_atomic(vdpu_read, val, !val, 1, 5, false, vpu,
+				     VDPU_REG_SOFT_RESET))
+		dev_warn_ratelimited(vpu->dev, "decoder soft reset timed out\n");
+}
+
 static irqreturn_t rockchip_vpu2_vdpu_irq(int irq, void *dev_id)
 {
 	struct hantro_dev *vpu = dev_id;
-	enum vb2_buffer_state state;
 	u32 status;
 
 	status = vdpu_read(vpu, VDPU_REG_INTERRUPT);
-	state = (status & VDPU_REG_INTERRUPT_DEC_RDY_INT) ?
-		VB2_BUF_STATE_DONE : VB2_BUF_STATE_ERROR;
+
+	if (!(status & VDPU_REG_INTERRUPT_DEC_IRQ))
+		return IRQ_NONE;
+
+	/*
+	 * Unlike G2, DEC_E is not in the status register and the decoder
+	 * stays enabled after a buffer empty. Stop it before the status clear.
+	 */
+	if (!(status & VDPU_REG_INTERRUPT_DEC_RDY_INT) &&
+	    (vdpu_read(vpu, VDPU_REG_EN_FLAGS) & VDPU_REG_INTERRUPT_DEC_E))
+		rockchip_vpu2_dec_soft_reset(vpu);
 
 	vdpu_write(vpu, 0, VDPU_REG_INTERRUPT);
 	vdpu_write(vpu, 0, VDPU_REG_AXI_CTRL);
 
-	hantro_irq_done(vpu, state);
+	if (status & VDPU_REG_INTERRUPT_DEC_RDY_INT) {
+		hantro_irq_done(vpu, VB2_BUF_STATE_DONE);
+		return IRQ_HANDLED;
+	}
+
+	if (status & VDPU_REG_INTERRUPT_DEC_BUS_INT)
+		dev_warn_ratelimited(vpu->dev, "bus error detected.\n");
+
+	if (status & VDPU_REG_INTERRUPT_DEC_ERROR_INT)
+		dev_warn_ratelimited(vpu->dev, "decode error detected.\n");
+
+	if (status & VDPU_REG_INTERRUPT_DEC_TIMEOUT)
+		dev_warn_ratelimited(vpu->dev, "frame decode timed out.\n");
 
+	if (status & VDPU_REG_INTERRUPT_DEC_BUFFER_INT)
+		dev_warn_ratelimited(vpu->dev, "stream buffer empty.\n");
+
+	if (status & VDPU_REG_INTERRUPT_DEC_ASO_INT)
+		dev_warn_ratelimited(vpu->dev, "ASO error detected.\n");
+
+	hantro_irq_done(vpu, VB2_BUF_STATE_ERROR);
 	return IRQ_HANDLED;
 }
 
@@ -483,8 +522,7 @@ static void rockchip_vpu2_dec_reset(struct hantro_ctx *ctx)
 	struct hantro_dev *vpu = ctx->dev;
 
 	vdpu_write(vpu, VDPU_REG_INTERRUPT_DEC_IRQ_DIS, VDPU_REG_INTERRUPT);
-	vdpu_write(vpu, 0, VDPU_REG_EN_FLAGS);
-	vdpu_write(vpu, 1, VDPU_REG_SOFT_RESET);
+	rockchip_vpu2_dec_soft_reset(vpu);
 }
 
 static void rockchip_vpu2_enc_reset(struct hantro_ctx *ctx)

-- 
2.55.0

