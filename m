From: Bin Luo <luob87709@gmail.com>
To: Gerd Hoffmann <kraxel@redhat.com>, 
 Vivek Kasireddy <vivek.kasireddy@intel.com>
Cc: Sumit Semwal <sumit.semwal@linaro.org>, 
 =?utf-8?q?Christian_K=C3=B6nig?= <christian.koenig@amd.com>, 
 Philipp Stanner <phasta@kernel.org>, dri-devel@lists.freedesktop.org, 
 linux-media@vger.kernel.org, linaro-mm-sig@lists.linaro.org, 
 linux-kernel@vger.kernel.org, stable@vger.kernel.org
Subject: [PATCH v3] dma-buf/udmabuf: serialize sg_table init and map
 bidirectionally
Date: Fri, 18 Dec 2026 14:25:21 +0800
Message-ID: <20261218062521.515-1-luob87709@gmail.com>
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
MIME-Version: 1.0
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797575121; l=4832;
 i=luob87709@gmail.com; h=from:subject:message-id;
 bh=iAQiSMT+C3N3VaIHP7U8vj81F8ckEt2TsfqP4e3d4Io=;
 b=tZrCLlFv1UQjcHZND0Lc/bn8eNI31eVfxKxiWxTd/sP+sB7fIcskb8+XUIvTezyecEnLbd1wq
 O9IRIqUMTULC7jaNe8R0wltM1eJTu03u7Y0Z+wLkWd425bOiAykxVmu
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

Serialize begin_cpu_udmabuf() and end_cpu_udmabuf() with the existing
dma_resv lock (buf->resv), storing ubuf->sg only after get_sg_table()
succeeds.  Map and unmap the cached ubuf->sg with DMA_BIDIRECTIONAL
(keeping DMA_ATTR_SKIP_CPU_SYNC in get_sg_table() so each sync still
performs only the caller-requested direction).

Fixes: 284562e1f348 ("udmabuf: implement begin_cpu_access/end_cpu_access hooks")
Fixes: fb7b1a0ab25a ("udmabuf: fix DMA direction mismatch in release_udmabuf()")
Cc: stable@vger.kernel.org
Signed-off-by: Bin Luo <luob87709@gmail.com>
---
Changes in v3:
- Drop the custom ubuf->lock mutex and smp_load_acquire()/smp_store_release()
  fast path; use the existing dma_resv lock (buf->resv) directly in
  begin_cpu_udmabuf() and end_cpu_udmabuf() (suggested by Christian K��nig).
- Re-tested with W=1, checkpatch --strict, and 500-iteration concurrent KVM
  regression with CONFIG_PROVE_LOCKING=y and CONFIG_DMA_API_DEBUG=y
  (delta=0, zero lockdep/KASAN/DMA-API warnings).

Changes in v2:
- Use lock-free smp_load_acquire()/smp_store_release() on the steady-state
  fast path (dropped in v3).
 drivers/dma-buf/udmabuf.c | 36 +++++++++++++++++++++---------------
 1 file changed, 21 insertions(+), 15 deletions(-)

diff --git a/drivers/dma-buf/udmabuf.c b/drivers/dma-buf/udmabuf.c
index df6dd00..71b202e 100644
--- a/drivers/dma-buf/udmabuf.c
+++ b/drivers/dma-buf/udmabuf.c
@@ -40,7 +40,6 @@ struct udmabuf {
 	struct folio **pinned_folios;
 
 	struct sg_table *sg;
-	enum dma_data_direction sg_dir;
 	struct miscdevice *device;
 };
 
@@ -213,7 +212,7 @@ static void release_udmabuf(struct dma_buf *buf)
 	struct device *dev = ubuf->device->this_device;
 
 	if (ubuf->sg)
-		put_sg_table(dev, ubuf->sg, ubuf->sg_dir);
+		put_sg_table(dev, ubuf->sg, DMA_BIDIRECTIONAL);
 
 	deinit_udmabuf(ubuf);
 	kfree(ubuf);
@@ -224,22 +223,24 @@ static int begin_cpu_udmabuf(struct dma_buf *buf,
 {
 	struct udmabuf *ubuf = buf->priv;
 	struct device *dev = ubuf->device->this_device;
+	int ret = 0;
+
+	dma_resv_lock(buf->resv, NULL);
 
 	if (!ubuf->sg) {
-		ubuf->sg = get_sg_table(dev, buf, direction);
-		if (IS_ERR(ubuf->sg)) {
-			int ret;
-
-			ret = PTR_ERR(ubuf->sg);
-			ubuf->sg = NULL;
-			return ret;
-		} else {
-			ubuf->sg_dir = direction;
+		struct sg_table *sg = get_sg_table(dev, buf, DMA_BIDIRECTIONAL);
+
+		if (IS_ERR(sg)) {
+			ret = PTR_ERR(sg);
+			goto out;
 		}
+		ubuf->sg = sg;
 	}
 
 	dma_sync_sgtable_for_cpu(dev, ubuf->sg, direction);
-	return 0;
+out:
+	dma_resv_unlock(buf->resv);
+	return ret;
 }
 
 static int end_cpu_udmabuf(struct dma_buf *buf,
@@ -247,12 +248,17 @@ static int end_cpu_udmabuf(struct dma_buf *buf,
 {
 	struct udmabuf *ubuf = buf->priv;
 	struct device *dev = ubuf->device->this_device;
+	int ret = 0;
+
+	dma_resv_lock(buf->resv, NULL);
 
 	if (!ubuf->sg)
-		return -EINVAL;
+		ret = -EINVAL;
+	else
+		dma_sync_sgtable_for_device(dev, ubuf->sg, direction);
 
-	dma_sync_sgtable_for_device(dev, ubuf->sg, direction);
-	return 0;
+	dma_resv_unlock(buf->resv);
+	return ret;
 }
 
 static const struct dma_buf_ops udmabuf_ops = {
-- 
2.43.0


