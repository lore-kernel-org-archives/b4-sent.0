From: Bagus Hanindhito <hanindhito@bagus.my.id>
Date: Wed, 16 Dec 2026 03:49:12 +0000
Subject: [PATCH] drm/prime: Respect the max segment size in
 drm_prime_pages_to_sg()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261216-drm-prime-max-seg-v1-1-7d2d3894730b@bagus.my.id>
X-B4-Tracking: v=1; b=H4sIADcKImsC/yXMQQqDQAxA0atI1g04wxjEq4gLdaKNMCpJWwTx7
 p3a5Vv8f4KxChs0xQnKHzHZ1gz3KGB89uvMKDEbfOnJeUcYNeGukhhTf6DxjKEO0xCJKioD5G5
 XnuS4n233t72HhcfXbwTX9QWzF1FBdQAAAA==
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797392951; l=3438;
 i=hanindhito@bagus.my.id; s=20261208; h=from:subject:message-id;
 bh=Qb4b0MTdoqja1HaJ6Zp9UQh0CAyrPuN44LcM3BdhhNg=;
 b=kE9v7BPZWtAeHSkPqLdBT3IRLNCWhfOn9Ek60QzbZC2K9KxSde0m21zTUXu8mhPOi9EZAISqv
 VeWFnrF/TgUDDxgl07qE64ggxzbow3POA4hCIUL9cTjQJP9m7a2luQ0
X-Developer-Key: i=hanindhito@bagus.my.id; a=ed25519;
 pk=0+Cz2ZVMrTO0M0BA4K5O3pTzRtODR/t9e15u1KX/sz4=
X-Endpoint-Received: by B4 Relay for hanindhito@bagus.my.id/20261208 with auth_id=1807
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

drm_prime_pages_to_sg() limits the segments of the sg table it builds
with dma_max_mapping_size(). That is the largest mapping the DMA backend
can handle, and the direct and IOMMU backends return SIZE_MAX for it
unless swiotlb bounce buffering is used. The segment size limit that
drivers set with dma_set_max_seg_size() is not used, so physically
contiguous pages are merged into segments of up to 4 GiB - 4 KiB.

xe sets that limit to 2 GiB - 4 KiB, because with larger segments the
padding that iommu_dma_map_sg() adds for the segment boundary can
overflow the 32-bit sg->length. Its dma-buf exports of system memory
BOs did not get the limit, and a second GPU behind an IOMMU failed to
import BOs larger than 4 GiB. A pending xe fix builds that sg table
itself [1].

Use the smaller of the two limits, min_not_zero() of
dma_max_mapping_size() and dma_get_max_seg_size(), as suggested for
the same code in videobuf2 [2].

Drivers that do not call dma_set_max_seg_size() get the default limit
of 64 KiB, which is also the PCI default, so their exported sg tables
can have more and smaller segments than before.

[1] https://lore.kernel.org/all/20261215-xe-dmabuf-segsize-v2-1-bfeb50d8494d@bagus.my.id/
[2] https://lore.kernel.org/all/deb735ce-7de1-e59a-9de4-1365b374b417@arm.com/

Suggested-by: Matthew Brost <matthew.brost@intel.com>
Signed-off-by: Bagus Hanindhito <hanindhito@bagus.my.id>
---
Matt suggested this as a follow-up to the xe dma-buf fix [1], which
works around the same problem inside xe.

Tested on two Arc Pro B70 GPUs with the Intel IOMMU in DMA translation
mode: a drm-tip kernel with this patch, but without the xe fix, imports
host buffers of 1 GiB, 4 GiB + 4 MiB, 8 GiB and 12 GiB on the second
GPU, and the copies to and from them are correct, with no DMAR errors.
Without either patch, the 8 GiB import hangs in VM_BIND.

Two notes on the effect on other drivers:

- amdgpu, i915, msm, panthor and vmwgfx set the limit to UINT_MAX, so
  their segments do not change.

- Drivers that use this helper without calling dma_set_max_seg_size(),
  for example radeon and nouveau, now get 64 KiB segments.

[1] https://lore.kernel.org/all/20261215-xe-dmabuf-segsize-v2-0-bfeb50d8494d@bagus.my.id/
---
 drivers/gpu/drm/drm_prime.c | 13 +++++++++++--
 1 file changed, 11 insertions(+), 2 deletions(-)

diff --git a/drivers/gpu/drm/drm_prime.c b/drivers/gpu/drm/drm_prime.c
index e27bda342..e35274db7 100644
--- a/drivers/gpu/drm/drm_prime.c
+++ b/drivers/gpu/drm/drm_prime.c
@@ -858,8 +858,17 @@ struct sg_table *drm_prime_pages_to_sg(struct drm_device *dev,
 	if (!sg)
 		return ERR_PTR(-ENOMEM);
 
-	if (dev)
-		max_segment = dma_max_mapping_size(drm_dev_dma_dev(dev));
+	if (dev) {
+		struct device *dma_dev = drm_dev_dma_dev(dev);
+
+		/*
+		 * Respect both the largest mapping the DMA backend can handle
+		 * (limited when swiotlb bounces) and the segment size limit
+		 * that the driver sets with dma_set_max_seg_size().
+		 */
+		max_segment = min_not_zero(dma_max_mapping_size(dma_dev),
+					   (size_t)dma_get_max_seg_size(dma_dev));
+	}
 	if (max_segment == 0)
 		max_segment = UINT_MAX;
 	err = sg_alloc_table_from_pages_segment(sg, pages, nr_pages, 0,

---
base-commit: 49f94d85d71d12f81dd98decf285a86d757a41ab
change-id: 20261216-drm-prime-max-seg-484fbd665604

Best regards,
--  
Bagus Hanindhito <hanindhito@bagus.my.id>

