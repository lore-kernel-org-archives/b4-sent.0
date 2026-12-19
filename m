From: Jerome Berclaz <jerome.berclaz@proton.me>
Date: Sat, 19 Dec 2026 12:08:00 -0800
Subject: [PATCH v2 3/5] media: tegra-vde: allow cache hints on the capture
 queue
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261219-tegra-vde-fixes-v2-3-e76a84b80847@proton.me>
References: <20261219-tegra-vde-fixes-v2-0-e76a84b80847@proton.me>
In-Reply-To: <20261219-tegra-vde-fixes-v2-0-e76a84b80847@proton.me>
To: Dmitry Osipenko <digetx@gmail.com>, 
 Marek Szyprowski <m.szyprowski@samsung.com>, 
 Mauro Carvalho Chehab <mchehab@kernel.org>, 
 Thierry Reding <thierry.reding@kernel.org>, 
 Jonathan Hunter <jonathanh@nvidia.com>
Cc: Hans Verkuil <hverkuil@kernel.org>, 
 Sergey Senozhatsky <senozhatsky@chromium.org>, 
 Nicolas Dufresne <nicolas.dufresne@collabora.com>, 
 linux-media@vger.kernel.org, linux-tegra@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Jerome Berclaz <jerome.berclaz@proton.me>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=1823;
 i=jerome.berclaz@proton.me; s=2026-11; h=from:subject:message-id;
 bh=PmB9G2PqCGDv9W42Gy0fViw3zA7/YsDS+lcBrVvIjWU=;
 b=owGbwMvMwCVmvC9341tRgSLG02pJDNlqT9TytfJMZpgo9Vr+t05n5DZ1fvTpsE/bZ5c51t3G1
 0VULTk7SlkYxLgYZMUUWVgbDFPnn2ALKNSfdwhmDisTyBAGLk4BmMhXaYb/ft9vzTb6WyZb8vcR
 w7c7Vpln8/meKztKFlxcnyzx/fgWX0aGzf1KXP5FNk8YxQ027t7lq/rR4364zRX1uFsWz+wyVM7
 yAQA=
X-Developer-Key: i=jerome.berclaz@proton.me; a=openpgp;
 fpr=058031659FC80650712F9EC233BE6DB1ED151072
X-Endpoint-Received: by B4 Relay for jerome.berclaz@proton.me/2026-11 with auth_id=1658
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When the decoder sits behind the SMMU, buffers use vb2_dma_sg_memops,
i.e. cached pages, and vb2 cleans and invalidates every decoded frame
(1.4 MB at 720p) on each QBUF and DQBUF. A client that hands the frames
to the display or GPU as dma-bufs never reads them through the CPU, and
when it does, the dma-buf begin/end_cpu_access ops do the sync.

Set allow_cache_hints on the capture queue in that case, so that such
clients can pass V4L2_BUF_FLAG_NO_CACHE_CLEAN /
V4L2_BUF_FLAG_NO_CACHE_INVALIDATE, as the MediaTek decoder already
allows. Without the SMMU, the buffers come from vb2_dma_contig_memops
with DMA_ATTR_WRITE_COMBINE: they have nothing to sync, and allowing the
hints would let V4L2_MEMORY_FLAG_NON_COHERENT requests reach
dma_alloc_noncontiguous(), which warns about those attributes and fails.

Signed-off-by: Jerome Berclaz <jerome.berclaz@proton.me>
---
 drivers/media/platform/nvidia/tegra-vde/v4l2.c | 6 ++++++
 1 file changed, 6 insertions(+)

diff --git a/drivers/media/platform/nvidia/tegra-vde/v4l2.c b/drivers/media/platform/nvidia/tegra-vde/v4l2.c
index 9fe31b5c0275..32c3863cf847 100644
--- a/drivers/media/platform/nvidia/tegra-vde/v4l2.c
+++ b/drivers/media/platform/nvidia/tegra-vde/v4l2.c
@@ -385,6 +385,12 @@ static int tegra_queue_init(void *priv,
 	dst_vq->timestamp_flags = V4L2_BUF_FLAG_TIMESTAMP_COPY;
 	dst_vq->type = V4L2_BUF_TYPE_VIDEO_CAPTURE_MPLANE;
 	dst_vq->io_modes = VB2_DMABUF | VB2_MMAP;
+	/*
+	 * Without the SMMU, buffers are write-combined and need no cache
+	 * sync, and dma_alloc_noncontiguous() would reject their DMA
+	 * attributes for V4L2_MEMORY_FLAG_NON_COHERENT.
+	 */
+	dst_vq->allow_cache_hints = !!vde->domain;
 	dst_vq->lock = &vde->v4l2_lock;
 	dst_vq->dma_attrs = dma_attrs;
 	dst_vq->mem_ops = mem_ops;

-- 
2.53.0

