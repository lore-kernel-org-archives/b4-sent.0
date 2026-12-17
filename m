From: Anh Nguyen Hoang <anhnh.4work@gmail.com>
Date: Thu, 17 Dec 2026 16:15:24 +0700
Subject: [PATCH] media: ti: vpe: Clear motion vector buffer state after
 freeing
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261217-kbug-l2859-v1-1-568b01c71f0e@gmail.com>
X-B4-Tracking: v=1; b=H4sIACuoI2sC/yXMTQ5AMBBA4avIrDXREb9XEYu2BoMgLSIRd1csv
 8V7FziyTA7K4AJLBzteZg8ZBmB6NXckuPEGjDCVKDMx6r0TE+ZJIbRJlWzjCBtN4IPVUsvnN6v
 q327XA5ntPcB9PwjeZRhuAAAA
X-Change-ID: 20261217-kbug-l2859-bc6a1f302dbe
To: Yemike Abhilash Chandra <y-abhilashchandra@ti.com>, 
 Mauro Carvalho Chehab <mchehab@kernel.org>
Cc: Hans Verkuil <hverkuil@kernel.org>, Archit Taneja <archit@ti.com>, 
 Kamil Debski <k.debski@samsung.com>, linux-media@vger.kernel.org, 
 linux-kernel@vger.kernel.org, stable@vger.kernel.org, 
 Anh Nguyen Hoang <anhnh.4work@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797498924; l=2337;
 i=anhnh.4work@gmail.com; s=20261210; h=from:subject:message-id;
 bh=SJmpLHy0iHvVvD20sEUmZVAfcThO0YwhHbC0kqM6hvU=;
 b=WVKt+LvNDANP8uqewQDGZpuIiNOCd4EZVuMN9bHa8QidOclEkqeB/DnRA/b6s2n6ROqyqteSv
 N3OtzGUHnNQABBYggLZO8UoEoV1gDhVaFVseDArwqLuqAB/C3jPk55y
X-Developer-Key: i=anhnh.4work@gmail.com; a=ed25519;
 pk=qep3A1lIz9kbrRbJzMKJBUqwrN9O7QoQUSno6aVko3g=
X-Endpoint-Received: by B4 Relay for anhnh.4work@gmail.com/20261210 with auth_id=1820
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

realloc_mv_buffers() frees the motion vector buffers but leaves
ctx->mv_buf[] and ctx->mv_buf_size set. After VIDIOC_S_FMT switches the
source from an interlaced to a progressive format, the buffers are freed
again on close(), and setting the interlaced format back keeps using the
freed buffers for DMA. The allocation failure paths leave the pointers
and the size stale in the same way.

Reset the pointers and the size once the buffers are freed.

Found by a static analysis tool.

Fixes: 585e6f010b1f ("[media] v4l: ti-vpe: Add de-interlacer support in VPE")
Cc: stable@vger.kernel.org
Signed-off-by: Anh Nguyen Hoang <anhnh.4work@gmail.com>
---
Not fixed here: when the allocation fails, set_srcdst_params() returns
with ctx->deinterlacing still set and ctx->mv_buf_dma[] still holding
the old addresses, and vpe_start_streaming() does not check for that.
Streaming after a failed VIDIOC_S_FMT can therefore still program freed
addresses into VPDMA. That was already the case before this patch and
needs a separate fix.

This patch was drafted with AI assistance (Claude, claude-fable-5-2).

Testing:
- Compile-tested on x86_64 (allmodconfig, W=1):
  drivers/media/platform/ti/vpe/vpe.o; no new warnings.
- checkpatch.pl --strict: no errors or warnings.
---
 drivers/media/platform/ti/vpe/vpe.c | 5 +++++
 1 file changed, 5 insertions(+)

diff --git a/drivers/media/platform/ti/vpe/vpe.c b/drivers/media/platform/ti/vpe/vpe.c
index 761aa40a066e..569fe4135815 100644
--- a/drivers/media/platform/ti/vpe/vpe.c
+++ b/drivers/media/platform/ti/vpe/vpe.c
@@ -563,6 +563,10 @@ static int realloc_mv_buffers(struct vpe_ctx *ctx, size_t size)
 		dma_free_coherent(dev, ctx->mv_buf_size, ctx->mv_buf[1],
 			ctx->mv_buf_dma[1]);
 
+	ctx->mv_buf[0] = NULL;
+	ctx->mv_buf[1] = NULL;
+	ctx->mv_buf_size = 0;
+
 	if (size == 0)
 		return 0;
 
@@ -579,6 +583,7 @@ static int realloc_mv_buffers(struct vpe_ctx *ctx, size_t size)
 		vpe_err(ctx->dev, "failed to allocate motion vector buffer\n");
 		dma_free_coherent(dev, size, ctx->mv_buf[0],
 			ctx->mv_buf_dma[0]);
+		ctx->mv_buf[0] = NULL;
 
 		return -ENOMEM;
 	}

---
base-commit: fe39b5f0500489dd8ee38ba4ad149ce3d081f4fa
change-id: 20261217-kbug-l2859-bc6a1f302dbe

Best regards,
--  
Anh Nguyen Hoang <anhnh.4work@gmail.com>

