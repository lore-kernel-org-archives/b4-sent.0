From: Bin Luo <luob87709@gmail.com>
To: Gerd Hoffmann <kraxel@redhat.com>, 
 Vivek Kasireddy <vivek.kasireddy@intel.com>
Cc: Sumit Semwal <sumit.semwal@linaro.org>, 
 =?utf-8?q?Christian_K=C3=B6nig?= <christian.koenig@amd.com>, 
 Philipp Stanner <phasta@kernel.org>, dri-devel@lists.freedesktop.org, 
 linux-media@vger.kernel.org, linaro-mm-sig@lists.linaro.org, 
 linux-kernel@vger.kernel.org, stable@vger.kernel.org
Subject: [PATCH v2] dma-buf/udmabuf: serialize sg_table init and map
 bidirectionally
Date: Thu, 17 Dec 2026 11:37:51 +0800
Message-ID: <20261217033751.512-1-luob87709@gmail.com>
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
MIME-Version: 1.0
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797478671; l=5622;
 i=luob87709@gmail.com; h=from:subject:message-id;
 bh=JTPFDSCpRW1McqVUHg/I3TFGUjg4tPK58phk+BHtTmE=;
 b=zyOl/ikwxvYNSQ8elzXyJx8wRdlLNG6BeXn6ntU84P1DwpARXImNfPREjpwQc/1N8U98QJpzW
 AX4CPLlnUOgDUmfTv+0aNJ6mEw7bQ1ES1IfFFYF/64yAVOOv85n4hPX
X-Developer-Key: i=luob87709@gmail.com; a=ed25519;
 pk=qac/JyfPpjPD91IsbcZY5AvHG2LdM5meIPeVzh4kuN0=
X-Endpoint-Received: by B4 Relay for luob87709@gmail.com/default with auth_id=1739
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Bin Luo <luob87709@gmail.com>

dma_buf_begin_cpu_access() and dma_buf_end_cpu_access() invoke the
exporter's .begin_cpu_access() and .end_cpu_access() callbacks without
holding any lock.  In udmabuf, begin_cpu_udmabuf() lazily allocates and
DMA-maps ubuf->sg without synchronization, causing three issues:

1. Concurrent DMA_BUF_IOCTL_SYNC (DMA_BUF_SYNC_START) calls on a fresh
   udmabuf race on `if (!ubuf->sg)` and concurrently call get_sg_table().
   The overlapping writes to ubuf->sg leak both the displaced sg_table
   allocations and their active DMA mappings, and trigger overlapping
   cacheline warnings under CONFIG_DMA_API_DEBUG=y:

   DMA-API: exceeded 7 overlapping mappings of cacheline 0x000000000028a0c0
   WARNING: kernel/dma/debug.c:465 at add_dma_entry+0x312/0x3d0
    debug_dma_map_sg+0x51b/0xcb0
    dma_map_sgtable+0x6a/0xe0
    get_sg_table.isra.0+0xcc/0x150
    begin_cpu_udmabuf+0x161/0x230

2. Assigning `ubuf->sg = get_sg_table(...)` before checking IS_ERR()
   transiently exposes an ERR_PTR() in ubuf->sg to concurrent
   begin_cpu_udmabuf() and end_cpu_udmabuf() callers.

3. Mapping the cached buffer-wide ubuf->sg with the first caller's
   unidirectional direction (e.g., DMA_FROM_DEVICE) triggers a DMA-API
   direction-mismatch warning as soon as a subsequent sync uses a
   different direction (e.g., DMA_TO_DEVICE or DMA_BIDIRECTIONAL):

   DMA-API: misc udmabuf: device driver syncs DMA memory with different
   direction [mapped with DMA_FROM_DEVICE] [synced with DMA_BIDIRECTIONAL]
   WARNING: kernel/dma/debug.c:1183 at check_sync+0xd7b/0x1bd0
    end_cpu_udmabuf+0x13e/0x1a0

Because ubuf->sg is write-once (allocated once in begin_cpu_udmabuf() and
freed only in release_udmabuf()), use smp_load_acquire() on the fast path
in both begin_cpu_udmabuf() and end_cpu_udmabuf(), and take a per-buffer
mutex only on the one-time NULL initialization path in begin_cpu_udmabuf(),
publishing the mapped table via smp_store_release() only after
get_sg_table() succeeds.  Map and unmap the cached ubuf->sg with
DMA_BIDIRECTIONAL (keeping DMA_ATTR_SKIP_CPU_SYNC in get_sg_table() so
each sync still performs only the caller-requested direction).

Fixes: 284562e1f348 ("udmabuf: implement begin_cpu_access/end_cpu_access hooks")
Fixes: fb7b1a0ab25a ("udmabuf: fix DMA direction mismatch in release_udmabuf()")
Cc: stable@vger.kernel.org
Signed-off-by: Bin Luo <luob87709@gmail.com>
---
Changes in v2:
- Use lock-free smp_load_acquire()/smp_store_release() on the steady-state
  fast path of begin_cpu_udmabuf() and end_cpu_udmabuf() so ubuf->lock is
  only acquired during one-time ubuf->sg initialization (suggested by Sashiko).
- Re-tested with W=1, checkpatch --strict, and 500-iteration concurrent KVM
  regression with CONFIG_DMA_API_DEBUG=y (delta=0, BAD_COUNT=0).

 drivers/dma-buf/udmabuf.c | 41 +++++++++++++++++++++++++--------------
 1 file changed, 26 insertions(+), 15 deletions(-)

diff --git a/drivers/dma-buf/udmabuf.c b/drivers/dma-buf/udmabuf.c
index df6dd00..544a7f9 100644
--- a/drivers/dma-buf/udmabuf.c
+++ b/drivers/dma-buf/udmabuf.c
@@ -9,6 +9,7 @@
 #include <linux/memfd.h>
 #include <linux/miscdevice.h>
 #include <linux/module.h>
+#include <linux/mutex.h>
 #include <linux/shmem_fs.h>
 #include <linux/hugetlb.h>
 #include <linux/slab.h>
@@ -39,8 +40,8 @@ struct udmabuf {
 	pgoff_t nr_pinned;
 	struct folio **pinned_folios;
 
+	struct mutex lock; /* protects one-time sg initialization */
 	struct sg_table *sg;
-	enum dma_data_direction sg_dir;
 	struct miscdevice *device;
 };
 
@@ -213,7 +214,7 @@ static void release_udmabuf(struct dma_buf *buf)
 	struct device *dev = ubuf->device->this_device;
 
 	if (ubuf->sg)
-		put_sg_table(dev, ubuf->sg, ubuf->sg_dir);
+		put_sg_table(dev, ubuf->sg, DMA_BIDIRECTIONAL);
 
 	deinit_udmabuf(ubuf);
 	kfree(ubuf);
@@ -224,21 +225,26 @@ static int begin_cpu_udmabuf(struct dma_buf *buf,
 {
 	struct udmabuf *ubuf = buf->priv;
 	struct device *dev = ubuf->device->this_device;
+	struct sg_table *sg;
 
-	if (!ubuf->sg) {
-		ubuf->sg = get_sg_table(dev, buf, direction);
-		if (IS_ERR(ubuf->sg)) {
-			int ret;
-
-			ret = PTR_ERR(ubuf->sg);
-			ubuf->sg = NULL;
-			return ret;
-		} else {
-			ubuf->sg_dir = direction;
+	/* Pairs with smp_store_release() below */
+	sg = smp_load_acquire(&ubuf->sg);
+	if (!sg) {
+		mutex_lock(&ubuf->lock);
+		sg = ubuf->sg;
+		if (!sg) {
+			sg = get_sg_table(dev, buf, DMA_BIDIRECTIONAL);
+			if (IS_ERR(sg)) {
+				mutex_unlock(&ubuf->lock);
+				return PTR_ERR(sg);
+			}
+			/* Publish mapped sg_table before lockless readers see it */
+			smp_store_release(&ubuf->sg, sg);
 		}
+		mutex_unlock(&ubuf->lock);
 	}
 
-	dma_sync_sgtable_for_cpu(dev, ubuf->sg, direction);
+	dma_sync_sgtable_for_cpu(dev, sg, direction);
 	return 0;
 }
 
@@ -247,11 +253,14 @@ static int end_cpu_udmabuf(struct dma_buf *buf,
 {
 	struct udmabuf *ubuf = buf->priv;
 	struct device *dev = ubuf->device->this_device;
+	struct sg_table *sg;
 
-	if (!ubuf->sg)
+	/* Pairs with smp_store_release() in begin_cpu_udmabuf() */
+	sg = smp_load_acquire(&ubuf->sg);
+	if (!sg)
 		return -EINVAL;
 
-	dma_sync_sgtable_for_device(dev, ubuf->sg, direction);
+	dma_sync_sgtable_for_device(dev, sg, direction);
 	return 0;
 }
 
@@ -363,6 +372,8 @@ static long udmabuf_create(struct miscdevice *device,
 	if (!ubuf)
 		return -ENOMEM;
 
+	mutex_init(&ubuf->lock);
+
 	pglimit = ((u64)size_limit_mb * 1024 * 1024) >> PAGE_SHIFT;
 	for (i = 0; i < head->count; i++) {
 		pgoff_t subpgcnt;
-- 
2.43.0


