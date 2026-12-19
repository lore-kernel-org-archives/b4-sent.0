From: Jerome Berclaz <jerome.berclaz@proton.me>
Date: Sat, 19 Dec 2026 14:18:09 -0800
Subject: [PATCH v3 2/5] media: videobuf2-dma-contig: do not skip the first
 sync of a new buffer
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261219-tegra-vde-fixes-v3-2-4ea951c0f2e2@proton.me>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=2518;
 i=jerome.berclaz@proton.me; s=2026-11; h=from:subject:message-id;
 bh=jj5xYDx0Nq6zImeLovOk8OuLFlMJUoM/8B9LcnOTjBM=;
 b=owGbwMvMwCVmvC9341tRgSLG02pJDNnqTMs8Waamzlvg+lekkX9yxCaeq6Jmkz9s3uysvWX2b
 mNOTbmSjlIWBjEuBlkxRRbWBsPU+SfYAgr15x2CmcPKBDKEgYtTACYyQY2RYe4vuxv/FRZHP373
 XlPdL7n4TjenEM8Wtwx20RhmqUuf9jAyXPmzLv+TVihDb6nLx8dhHReUDgYU/ivPWDlhscxtjaj
 /DAA=
X-Developer-Key: i=jerome.berclaz@proton.me; a=openpgp;
 fpr=058031659FC80650712F9EC233BE6DB1ED151072
X-Endpoint-Received: by B4 Relay for jerome.berclaz@proton.me/2026-11 with auth_id=1658
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Non-coherent MMAP buffers come from dma_alloc_noncontiguous(), whose
memory has to be synced with dma_sync_sgtable_for_device() before the
device uses it (Documentation/core-api/dma-api.rst). The direct mapping
allocator zeroes the pages through the CPU cache with memset() and does
not sync them. vb2_dc_prepare() does that sync, but skips it when
userspace queues the buffer with V4L2_BUF_FLAG_NO_CACHE_CLEAN, so on the
first QBUF the dirty lines from the zeroing can be written back over the
data the device writes.

As for videobuf2-dma-sg, ignore the hint on the first ->prepare() after
the allocation. Coherent buffers, USERPTR and DMABUF are not affected.

Fixes: de27891f675e ("media: videobuf2: handle non-contiguous DMA allocations")
Signed-off-by: Jerome Berclaz <jerome.berclaz@proton.me>
---
 drivers/media/common/videobuf2/videobuf2-dma-contig.c | 11 ++++++++++-
 1 file changed, 10 insertions(+), 1 deletion(-)

diff --git a/drivers/media/common/videobuf2/videobuf2-dma-contig.c b/drivers/media/common/videobuf2/videobuf2-dma-contig.c
index 94e00e6bc0fb..3a546be7b328 100644
--- a/drivers/media/common/videobuf2/videobuf2-dma-contig.c
+++ b/drivers/media/common/videobuf2/videobuf2-dma-contig.c
@@ -44,6 +44,13 @@ struct vb2_dc_buf {
 
 	struct vb2_buffer		*vb;
 	bool				non_coherent_mem;
+
+	/*
+	 * Set for new non-coherent MMAP buffers, which have not been synced
+	 * for the device yet: the first ->prepare() syncs them even if
+	 * userspace passed V4L2_BUF_FLAG_NO_CACHE_CLEAN.
+	 */
+	bool				needs_initial_sync;
 };
 
 /*********************************************/
@@ -126,7 +133,7 @@ static void vb2_dc_prepare(void *buf_priv)
 	struct sg_table *sgt = buf->dma_sgt;
 
 	/* This takes care of DMABUF and user-enforced cache sync hint */
-	if (buf->vb->skip_cache_sync_on_prepare)
+	if (buf->vb->skip_cache_sync_on_prepare && !buf->needs_initial_sync)
 		return;
 
 	if (!buf->non_coherent_mem)
@@ -138,6 +145,7 @@ static void vb2_dc_prepare(void *buf_priv)
 
 	/* For both USERPTR and non-coherent MMAP */
 	dma_sync_sgtable_for_device(buf->dev, sgt, buf->dma_dir);
+	buf->needs_initial_sync = false;
 }
 
 static void vb2_dc_finish(void *buf_priv)
@@ -220,6 +228,7 @@ static int vb2_dc_alloc_non_coherent(struct vb2_dc_buf *buf)
 		return -ENOMEM;
 
 	buf->dma_addr = sg_dma_address(buf->dma_sgt->sgl);
+	buf->needs_initial_sync = true;
 
 	/*
 	 * For non-coherent buffers the kernel mapping is created on demand

-- 
2.53.0

