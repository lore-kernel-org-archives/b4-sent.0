From: Jerome Berclaz <jerome.berclaz@proton.me>
Date: Sat, 19 Dec 2026 14:18:11 -0800
Subject: [PATCH v3 4/5] media: tegra-vde: allow cache hints on the capture
 queue
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261219-tegra-vde-fixes-v3-4-4ea951c0f2e2@proton.me>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=1823;
 i=jerome.berclaz@proton.me; s=2026-11; h=from:subject:message-id;
 bh=hGlBQed1FvCVwvopc3gdDmFZDi4WSim/be07QaGqi2o=;
 b=owGbwMvMwCVmvC9341tRgSLG02pJDNnqTMv3mjleL9tr/UKDo+m6zOPr0gtZK3f5zPN3yL6h2
 7Yne8OpjlIWBjEuBlkxRRbWBsPU+SfYAgr15x2CmcPKBDKEgYtTACaisZGRYY/UvR1yc17xR61i
 +2q7xZ2/cp1k7dSp7A6ZNawd0w4wFDAybOSSnXN/wa0/GpP2PHVOiV7qtG1VX/k558CFSgF3nO+
 68gMA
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
index 934e01a80ffc..ed785adfc62a 100644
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

