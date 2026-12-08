From: Bagus Hanindhito <hanindhito@bagus.my.id>
Date: Tue, 08 Dec 2026 19:55:24 +0000
Subject: [PATCH 1/2] drm/xe: Limit the sg segment size of dma-buf mappings
 of TT BOs
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261208-xe-dmabuf-segsize-v1-1-e2c3d54001b5@bagus.my.id>
References: <20261208-xe-dmabuf-segsize-v1-0-e2c3d54001b5@bagus.my.id>
In-Reply-To: <20261208-xe-dmabuf-segsize-v1-0-e2c3d54001b5@bagus.my.id>
To: Matthew Brost <matthew.brost@intel.com>, 
 =?utf-8?q?Thomas_Hellstr=C3=B6m?= <thomas.hellstrom@linux.intel.com>, 
 Rodrigo Vivi <rodrigo.vivi@intel.com>, David Airlie <airlied@gmail.com>, 
 Simona Vetter <simona@ffwll.ch>
Cc: intel-xe@lists.freedesktop.org, dri-devel@lists.freedesktop.org, 
 linux-kernel@vger.kernel.org, stable@vger.kernel.org, 
 Bagus Hanindhito <hanindhito@bagus.my.id>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796759732; l=3040;
 i=hanindhito@bagus.my.id; s=20261208; h=from:subject:message-id;
 bh=IMSVs+X3NFnwTZ33SjDZfuUknQaRqMoKv+K2LCt6h+Y=;
 b=B7NmWRFEDAS0xMYDTnqyg6KqAcXp/snPhfl8shR3KT4S9LwzLbt28nhK0WTVZ5+FhbAwM0/gX
 xnVjesBoJkkDZnPKOKc+OChaJKU+n400JSCKE4ZyNxl+KftZciXuAQs
X-Developer-Key: i=hanindhito@bagus.my.id; a=ed25519;
 pk=0+Cz2ZVMrTO0M0BA4K5O3pTzRtODR/t9e15u1KX/sz4=
X-Endpoint-Received: by B4 Relay for hanindhito@bagus.my.id/20261208 with auth_id=1807
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

xe_dma_buf_map() builds the sg table of a BO in XE_PL_TT with
drm_prime_pages_to_sg(), which merges physically contiguous pages into
segments of up to UINT_MAX & PAGE_MASK bytes. When the importer is
behind an IOMMU, iommu_dma_map_sg() pads segments so that none of them
crosses the importer's DMA segment boundary (4 GiB for PCI devices) and
adds the padding to the length of the previous segment. With segments
larger than 2 GiB this overflows the 32-bit sg->length.

Without commit 1c8f6308e557 ("iommu/dma: Catch scatterlist length
overflows") the length wraps, iommu_map_sg() maps less than the
allocated IOVA range and the error path frees the IOVA range without
unmapping it. Every retry of the mapping then logs
"DMAR: ERROR: DMA PTE for vPFN 0x... already set" once per page. With
that commit the mapping fails with -EINVAL. Either way a second GPU
cannot import the BO.

This is the overflow that xe_sg_segment_size() already avoids for the
sg tables of xe's own TT mappings. Build the dma-buf sg table with
sg_alloc_table_from_pages_segment() and the segment size limit of the
importing device.

Seen with two Arc Pro B70 GPUs and the Intel IOMMU in DMA translation
mode: an 8 GiB host USM allocation in a Level Zero context spanning both
GPUs, used from the second GPU, made VM_BIND on that GPU fail. With this
patch, host buffers of 4 GiB + 4 MiB, 8 GiB and 12 GiB copy correctly to
and from the second GPU, with no DMAR errors.

Fixes: dd08ebf6c352 ("drm/xe: Introduce a new DRM driver for Intel GPUs")
Closes: https://gitlab.freedesktop.org/drm/xe/kernel/-/issues/9944
Cc: stable@vger.kernel.org
Signed-off-by: Bagus Hanindhito <hanindhito@bagus.my.id>
---
 drivers/gpu/drm/xe/xe_dma_buf.c | 24 +++++++++++++++++++-----
 1 file changed, 19 insertions(+), 5 deletions(-)

diff --git a/drivers/gpu/drm/xe/xe_dma_buf.c b/drivers/gpu/drm/xe/xe_dma_buf.c
index 90c9b90de..1339b0b48 100644
--- a/drivers/gpu/drm/xe/xe_dma_buf.c
+++ b/drivers/gpu/drm/xe/xe_dma_buf.c
@@ -138,11 +138,25 @@ static struct sg_table *xe_dma_buf_map(struct dma_buf_attachment *attach,
 
 	switch (bo->ttm.resource->mem_type) {
 	case XE_PL_TT:
-		sgt = drm_prime_pages_to_sg(obj->dev,
-					    bo->ttm.ttm->pages,
-					    obj->size >> PAGE_SHIFT);
-		if (IS_ERR(sgt))
-			return sgt;
+		sgt = kmalloc_obj(*sgt);
+		if (!sgt)
+			return ERR_PTR(-ENOMEM);
+
+		/*
+		 * Limit the segment size for the importer: iommu_dma_map_sg()
+		 * pads segments so that none of them crosses the importer's DMA
+		 * segment boundary, and the padding of a segment close to 4 GiB
+		 * overflows sg->length. See xe_sg_segment_size().
+		 */
+		r = sg_alloc_table_from_pages_segment(sgt, bo->ttm.ttm->pages,
+						      obj->size >> PAGE_SHIFT, 0,
+						      obj->size,
+						      xe_sg_segment_size(attach->dev),
+						      GFP_KERNEL);
+		if (r) {
+			kfree(sgt);
+			return ERR_PTR(r);
+		}
 
 		if (dma_map_sgtable(attach->dev, sgt, dir,
 				    DMA_ATTR_SKIP_CPU_SYNC))

-- 
2.51.0

