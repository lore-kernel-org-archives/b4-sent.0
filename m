From: Bagus Hanindhito <hanindhito@bagus.my.id>
Date: Fri, 18 Dec 2026 23:41:32 +0000
Subject: [PATCH v2] drm/prime: Limit segments in drm_prime_pages_to_sg() to
 2 GiB - 4 KiB
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
Message-Id: <20261218-drm-prime-max-seg-v2-1-3d82ced087ca@bagus.my.id>
X-B4-Tracking: v=1; b=H4sIAKvEJWsC/32OQQ6DIBREr2JY9xtBirar3qNxIfJVmqCGr0Zjv
 HvB7rt8ycybORiht0jsmRzM42rJjkMAcUtY09dDh2BNYCYyobjgCox3MHnrEFy9AWEHspStNkr
 dVSZZ6E0eW7tdznf1Y1r0B5s5imKitzSPfr9GVx5z//wrBw6FESYvH7LIM/3SdbdQ6vY0fKvO8
 /wCDni8IMYAAAA=
X-Change-ID: 20261216-drm-prime-max-seg-484fbd665604
To: Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>
Cc: dri-devel@lists.freedesktop.org, linux-kernel@vger.kernel.org, 
 intel-xe@lists.freedesktop.org, Matthew Brost <matthew.brost@intel.com>, 
 =?utf-8?q?Christian_K=C3=B6nig?= <christian.koenig@amd.com>, 
 Robin Murphy <robin.murphy@arm.com>, 
 Bagus Hanindhito <hanindhito@bagus.my.id>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797637292; l=4225;
 i=hanindhito@bagus.my.id; s=20261208; h=from:subject:message-id;
 bh=6JAhLj15vCs2rqCQPwmFb/xCbn7aYxPmb5uVkRHNvbI=;
 b=HLlhJ1ZCRnUAu4XtLVVMwuEy6doCqRDu6tdgPsPJ4hDMVcoi6WYIF/fR4UNlxTjpBhe7SCJNu
 Q4ko1/tRmCmDzuyJXVsjIGWlRwOiR1vVXjLS7H26pKJoXq9vdNcE4e6
X-Developer-Key: i=hanindhito@bagus.my.id; a=ed25519;
 pk=0+Cz2ZVMrTO0M0BA4K5O3pTzRtODR/t9e15u1KX/sz4=
X-Endpoint-Received: by B4 Relay for hanindhito@bagus.my.id/20261208 with auth_id=1807
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

drm_prime_pages_to_sg() limits the segments of the sg table it builds
with dma_max_mapping_size(), which is SIZE_MAX for the direct and IOMMU
backends unless swiotlb bounce buffering is used. Because
sg_alloc_table_from_pages_segment() takes max_segment as an unsigned
int, physically contiguous pages are merged into segments of up to
4 GiB - 4 KiB.

The table is mapped with the importer's device. When that device is
behind an IOMMU, iommu_dma_map_sg() adds the padding for the segment
boundary, 4 GiB for PCI devices, to the length of the previous segment.
With segments that large the sum can overflow the 32-bit sg->length,
and the mapping fails with -EOVERFLOW. Segments longer than the
importer's max_seg_size also break the merging in __finalise_sg(),
where max_len - cur_len wraps around. With xe on both sides, a second
GPU behind an IOMMU failed to import system memory BOs larger than
4 GiB.

Limit the segments to 2 GiB - 4 KiB. A segment plus its padding then
stays below 4 GiB, and the segments are no longer than the max_seg_size
that xe sets for the same reason. The exporter's own max_seg_size is
not used, because the limits that matter are the importer's.

Suggested-by: Matthew Brost <matthew.brost@intel.com>
Suggested-by: Christian König <christian.koenig@amd.com>
Signed-off-by: Bagus Hanindhito <hanindhito@bagus.my.id>
---
Tested on two Arc Pro B70 GPUs with the Intel IOMMU in DMA translation
mode, on drm-tip with this patch but without the pending xe fix [1]:
the second GPU imports host buffers of 1 GiB, 4 GiB + 4 MiB, 8 GiB and
12 GiB, five times in a row, with correct data and no DMAR errors or
warnings. With a limit of exactly 2 GiB, the first import above 4 GiB
crashes in VM_BIND because of the __finalise_sg() wrap-around described
in the v1 thread.

For other drivers, only physically contiguous runs longer than
2 GiB - 4 KiB are split, so most tables do not change.

[1] https://lore.kernel.org/all/20261215-xe-dmabuf-segsize-v2-0-bfeb50d8494d@bagus.my.id/

Changes in v2:
- Use a fixed limit of 2 GiB - 4 KiB instead of the exporter's
  max_seg_size, because the table is mapped with the importer's device
  (Christian, Robin).
- Drop the swiotlb remark (Christian).
- Link to v1: https://lore.kernel.org/all/20261216-drm-prime-max-seg-v1-1-7d2d3894730b@bagus.my.id/
---
 drivers/gpu/drm/drm_prime.c | 17 +++++++++++++----
 1 file changed, 13 insertions(+), 4 deletions(-)

diff --git a/drivers/gpu/drm/drm_prime.c b/drivers/gpu/drm/drm_prime.c
index e27bda342..12425711f 100644
--- a/drivers/gpu/drm/drm_prime.c
+++ b/drivers/gpu/drm/drm_prime.c
@@ -30,6 +30,7 @@
 #include <linux/dma-buf.h>
 #include <linux/rbtree.h>
 #include <linux/module.h>
+#include <linux/sizes.h>
 
 #include <drm/drm.h>
 #include <drm/drm_drv.h>
@@ -851,17 +852,25 @@ struct sg_table *drm_prime_pages_to_sg(struct drm_device *dev,
 				       struct page **pages, unsigned int nr_pages)
 {
 	struct sg_table *sg;
-	size_t max_segment = 0;
+	size_t max_segment = SZ_2G - PAGE_SIZE;
 	int err;
 
 	sg = kmalloc_obj(struct sg_table);
 	if (!sg)
 		return ERR_PTR(-ENOMEM);
 
+	/*
+	 * This is just another hack for the sg_table abuse of DMA-buf: the
+	 * table is mapped with the importer's device, so the exporter can't
+	 * know its segment limits. Keep the segments below 2 GiB, because
+	 * iommu_dma_map_sg() adds the padding for the segment boundary (4 GiB
+	 * for PCI devices) to the length of the previous segment, and that
+	 * has to fit into the 32-bit sg->length. 2 GiB - PAGE_SIZE also does
+	 * not exceed the max_seg_size that drivers like xe set.
+	 */
 	if (dev)
-		max_segment = dma_max_mapping_size(drm_dev_dma_dev(dev));
-	if (max_segment == 0)
-		max_segment = UINT_MAX;
+		max_segment = min_not_zero(max_segment,
+					   dma_max_mapping_size(drm_dev_dma_dev(dev)));
 	err = sg_alloc_table_from_pages_segment(sg, pages, nr_pages, 0,
 						(unsigned long)nr_pages << PAGE_SHIFT,
 						max_segment, GFP_KERNEL);

---
base-commit: 49f94d85d71d12f81dd98decf285a86d757a41ab
change-id: 20261216-drm-prime-max-seg-484fbd665604

Best regards,
--  
Bagus Hanindhito <hanindhito@bagus.my.id>

