From: Jerome Berclaz <jerome.berclaz@proton.me>
Date: Sat, 19 Dec 2026 14:18:08 -0800
Subject: [PATCH v3 1/5] media: videobuf2-dma-sg: do not skip the first sync
 of a new buffer
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261219-tegra-vde-fixes-v3-1-4ea951c0f2e2@proton.me>
References: <20261219-tegra-vde-fixes-v3-0-4ea951c0f2e2@proton.me>
In-Reply-To: <20261219-tegra-vde-fixes-v3-0-4ea951c0f2e2@proton.me>
To: Dmitry Osipenko <digetx@gmail.com>, 
 Marek Szyprowski <m.szyprowski@samsung.com>, 
 Mauro Carvalho Chehab <mchehab@kernel.org>, 
 Thierry Reding <thierry.reding@kernel.org>, 
 Jonathan Hunter <jonathanh@nvidia.com>
Cc: Hans Verkuil <hverkuil@kernel.org>, 
 Sergey Senozhatsky <senozhatsky@chromium.org>, 
 Nicolas Dufresne <nicolas.dufresne@collabora.com>, 
 linux-media@vger.kernel.org, linux-tegra@vger.kernel.org, 
 linux-kernel@vger.kernel.org, 
 Mauro Carvalho Chehab <mchehab+huawei@kernel.org>, 
 Jerome Berclaz <jerome.berclaz@proton.me>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=2591;
 i=jerome.berclaz@proton.me; s=2026-11; h=from:subject:message-id;
 bh=RCDYtjTkmFuGapIJOeDPlL7tczB7g8q0Ne8mvBdzH3A=;
 b=owGbwMvMwCVmvC9341tRgSLG02pJDNnqTMvypXJXHsqJflSeLZDfmzZVOvWD+Hn1O0pXFPfde
 qYTGFPaUcrCIMbFICumyMLaYJg6/wRbQKH+vEMwc1iZQIYwcHEKwESYnRn+yr2KC29adqqD+bXC
 dL3T0cevO8n5HJ4Uk/azlf/zxg8V4gx/JbO1FXL1sm9lb5ggFL31RgZvWLnBz20NwoHNWwtsww3
 ZAQ==
X-Developer-Key: i=jerome.berclaz@proton.me; a=openpgp;
 fpr=058031659FC80650712F9EC233BE6DB1ED151072
X-Endpoint-Received: by B4 Relay for jerome.berclaz@proton.me/2026-11 with auth_id=1658
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

vb2_dma_sg_alloc() allocates the pages with __GFP_ZERO, which zeroes them
through the CPU cache, and maps them with DMA_ATTR_SKIP_CPU_SYNC, leaving
the sync to the first ->prepare(). Since commit dcf3bfe7c71d ("media:
videobuf2: do not sync caches when we are allowed not to"), that sync is
skipped when userspace queues the buffer with
V4L2_BUF_FLAG_NO_CACHE_CLEAN on a queue that allows cache hints. On a
non-coherent system the dirty lines from the zeroing can then be written
back over the data the device has written to the buffer.

The flag tells vb2 that userspace has not written the buffer through the
CPU since the last sync; it cannot know about writes made by the kernel
at allocation time. Ignore the hint on the first ->prepare() after the
allocation, so that a new buffer gets the same sync as without the hint.
Later ->prepare() calls follow the hint as before, and queues without
cache hints are not affected.

Fixes: dcf3bfe7c71d ("media: videobuf2: do not sync caches when we are allowed not to")
Signed-off-by: Jerome Berclaz <jerome.berclaz@proton.me>
---
 drivers/media/common/videobuf2/videobuf2-dma-sg.c | 11 ++++++++++-
 1 file changed, 10 insertions(+), 1 deletion(-)

diff --git a/drivers/media/common/videobuf2/videobuf2-dma-sg.c b/drivers/media/common/videobuf2/videobuf2-dma-sg.c
index c80d3232436d..5fac1cd4f5b7 100644
--- a/drivers/media/common/videobuf2/videobuf2-dma-sg.c
+++ b/drivers/media/common/videobuf2/videobuf2-dma-sg.c
@@ -53,6 +53,13 @@ struct vb2_dma_sg_buf {
 	struct dma_buf_attachment	*db_attach;
 
 	struct vb2_buffer		*vb;
+
+	/*
+	 * Set by vb2_dma_sg_alloc(): the pages were zeroed through the CPU
+	 * cache, so the first ->prepare() syncs them even if userspace
+	 * passed V4L2_BUF_FLAG_NO_CACHE_CLEAN.
+	 */
+	bool				needs_initial_sync;
 };
 
 static void vb2_dma_sg_put(void *buf_priv);
@@ -155,6 +162,7 @@ static void *vb2_dma_sg_alloc(struct vb2_buffer *vb, struct device *dev,
 	buf->handler.put = vb2_dma_sg_put;
 	buf->handler.arg = buf;
 	buf->vb = vb;
+	buf->needs_initial_sync = true;
 
 	refcount_set(&buf->refcount, 1);
 
@@ -203,10 +211,11 @@ static void vb2_dma_sg_prepare(void *buf_priv)
 	struct vb2_dma_sg_buf *buf = buf_priv;
 	struct sg_table *sgt = buf->dma_sgt;
 
-	if (buf->vb->skip_cache_sync_on_prepare)
+	if (buf->vb->skip_cache_sync_on_prepare && !buf->needs_initial_sync)
 		return;
 
 	dma_sync_sgtable_for_device(buf->dev, sgt, buf->dma_dir);
+	buf->needs_initial_sync = false;
 }
 
 static void vb2_dma_sg_finish(void *buf_priv)

-- 
2.53.0

