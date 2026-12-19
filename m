From: Jerome Berclaz <jerome.berclaz@proton.me>
Date: Sat, 19 Dec 2026 12:07:58 -0800
Subject: [PATCH v2 1/5] media: videobuf2-dma-sg: sync new buffers to the
 device when mapping them
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261219-tegra-vde-fixes-v2-1-e76a84b80847@proton.me>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=2014;
 i=jerome.berclaz@proton.me; s=2026-11; h=from:subject:message-id;
 bh=WI9ThAe2J1K/yRPA79nc1lOrlo4NJ1MQ3dgsnF1rU8E=;
 b=owGbwMvMwCVmvC9341tRgSLG02pJDNlqT1RfxSz7y6cXHPJ0NqMof8z2mhKOe1kFFhY2tf7Nt
 oaT+j51lLIwiHExyIopsrA2GKbOP8EWUKg/7xDMHFYmkCEMXJwCMBEnJkaGu4EBW744/DVxVdBm
 FOfvtT3e9epm5jeDiIq2xNjG1UfFGBmaixe6Bi7usD7JeOixqc+ba/+VOFoEagJe/19suiSj/gM
 rAA==
X-Developer-Key: i=jerome.berclaz@proton.me; a=openpgp;
 fpr=058031659FC80650712F9EC233BE6DB1ED151072
X-Endpoint-Received: by B4 Relay for jerome.berclaz@proton.me/2026-11 with auth_id=1658
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

vb2_dma_sg_alloc() allocates the pages with __GFP_ZERO, which zeroes them
through the CPU cache, and maps them with DMA_ATTR_SKIP_CPU_SYNC, leaving
the sync to the first ->prepare(). Since commit cde513fd9b35 ("media:
videobuf2: move cache_hints handling to allocators"), ->prepare() skips
that sync when userspace queues the buffer with
V4L2_BUF_FLAG_NO_CACHE_CLEAN on a queue that allows cache hints. On a
non-coherent system the dirty lines from the zeroing can then be written
back over the data the device has written to the buffer.

The flag tells vb2 that userspace has not written the buffer through the
CPU since the last sync; it cannot know about writes made by the kernel
at allocation time. Map the buffer without DMA_ATTR_SKIP_CPU_SYNC, so
that it is synced once when it is allocated, whatever userspace passes
later.

Fixes: cde513fd9b35 ("media: videobuf2: move cache_hints handling to allocators")
Signed-off-by: Jerome Berclaz <jerome.berclaz@proton.me>
---
 drivers/media/common/videobuf2/videobuf2-dma-sg.c | 8 ++++----
 1 file changed, 4 insertions(+), 4 deletions(-)

diff --git a/drivers/media/common/videobuf2/videobuf2-dma-sg.c b/drivers/media/common/videobuf2/videobuf2-dma-sg.c
index c80d3232436d..61e539987e6a 100644
--- a/drivers/media/common/videobuf2/videobuf2-dma-sg.c
+++ b/drivers/media/common/videobuf2/videobuf2-dma-sg.c
@@ -144,11 +144,11 @@ static void *vb2_dma_sg_alloc(struct vb2_buffer *vb, struct device *dev,
 
 	sgt = &buf->sg_table;
 	/*
-	 * No need to sync to the device, this will happen later when the
-	 * prepare() memop is called.
+	 * Sync to the device here: the pages were zeroed through the CPU
+	 * cache, and ->prepare() skips the sync when userspace passes
+	 * V4L2_BUF_FLAG_NO_CACHE_CLEAN.
 	 */
-	if (dma_map_sgtable(buf->dev, sgt, buf->dma_dir,
-			    DMA_ATTR_SKIP_CPU_SYNC))
+	if (dma_map_sgtable(buf->dev, sgt, buf->dma_dir, 0))
 		goto fail_map;
 
 	buf->handler.refcount = &buf->refcount;

-- 
2.53.0

