From: Suyuan Wang <shyckless@gmail.com>
Date: Tue, 15 Dec 2026 15:23:09 +0000
Subject: [PATCH v3] drm/amdgpu: unmap GART dma pages before free
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261215-amdgpu-gart-unmap-v3-1-91da7fd2c7a0@gmail.com>
X-B4-Tracking: v=1; b=H4sIAFxbIWsC/yXMQQ6DIBBA0auYWTsJYLXRqxgXKCMdE5GANE2Id
 5e2y7f4P0OkwBRhqDIEenPkwxU0dQXLSztLyKYYlFCdVLJFvRvrE1odTkxu1x5X0XQ9PYV5tBJ
 K5wOt/Pk9x+nvmOaNlvM7guu6AQDmwwR1AAAA
X-Change-ID: 20261215-amdgpu-gart-unmap-f0369e70d451
To: alexander.deucher@amd.com, christian.koenig@amd.com
Cc: airlied@gmail.com, dri-devel@lists.freedesktop.org, 
 linux-kernel@vger.kernel.org, michail.tatas@gmail.com, simona@ffwll.ch, 
 amd-gfx@lists.freedesktop.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797348189; l=2294;
 i=shyckless@gmail.com; s=default; h=from:subject:message-id;
 bh=0jln8F+jG3dOKkn2PvpC1x4As6vwZrm5zyM3QydEA30=;
 b=fiS8jgPulQmwch6FQ4AJWksE/q0GuohJh63VnCWXx9xJfJKYV9/QVL4x4h9jasLoBRNFH28sU
 KRDK/k0Eyr1DgXql1nzhd5xDTgy9ejsyiRLYICDgbgwj0mkpBNj3tN8
X-Developer-Key: i=shyckless@gmail.com; a=ed25519;
 pk=pMtccVGiWES3bV+7YBFuBclkvq2n2HBHQ5azaBrK2lY=
X-Endpoint-Received: by B4 Relay for shyckless@gmail.com/default with auth_id=1498
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Michail Tatas <michail.tatas@gmail.com>

amdgpu_gart_table_ram_alloc() maps the GART dma pages
and neither the error path nor amdgpu_gart_table_ram_free()
unmaps those pages before freeing them, which could leave
the device writing to freed memory.

Fix by unmapping the GART dma pages before freeing them.

Fixes: c9a502e981a9 ("drm/amdgpu: Allocate GART table in RAM for AMD APU")
Signed-off-by: Michail Tatas <michail.tatas@gmail.com>
[Suyuan Wang: rebased, added the Fixes tag]
Signed-off-by: Suyuan Wang <stevewong@hust.edu.cn>
---
v2 was sent on 24 September and has had no reply. I am resending it
rebased on the GART fix below, with a Fixes tag. Michail is still the
author.

This applies on top of "drm/amdgpu: Unreserve the GART BO before
freeing it on bind failure", which Alex has applied. That patch changes
the code just before the error labels here.

Changes in v3:
- Rebase on next-20261211 plus the patch above.
- Add a Fixes tag.

Changes in v2:
- Fixed a null dereference possibility based on review
  from sashiko

v2: https://lore.kernel.org/all/arVDZbkfZbzfvKO4@michalis-linux/
v1: https://lore.kernel.org/all/arKhDFCSoPDNYaxX@michalis-linux/

Compile tested on x86_64 (W=1). This code is only used when the GART
table is in system memory (gmc_v9_0 with real_vram_size == 0), and I
don't have such a system.
---
 drivers/gpu/drm/amd/amdgpu/amdgpu_gart.c | 4 ++++
 1 file changed, 4 insertions(+)

diff --git a/drivers/gpu/drm/amd/amdgpu/amdgpu_gart.c b/drivers/gpu/drm/amd/amdgpu/amdgpu_gart.c
index c4c21dbbbdbf..116c646b86a8 100644
--- a/drivers/gpu/drm/amd/amdgpu/amdgpu_gart.c
+++ b/drivers/gpu/drm/amd/amdgpu/amdgpu_gart.c
@@ -209,6 +209,8 @@ int amdgpu_gart_table_ram_alloc(struct amdgpu_device *adev)
 error_resv:
 	amdgpu_bo_unreserve(bo);
 error:
+	dma_unmap_page(&adev->pdev->dev, dma_addr, adev->gart.table_size,
+		       DMA_BIDIRECTIONAL);
 	amdgpu_bo_unref(&bo);
 	if (sg) {
 		sg_free_table(sg);
@@ -240,6 +242,8 @@ void amdgpu_gart_table_ram_free(struct amdgpu_device *adev)
 		amdgpu_bo_unreserve(adev->gart.bo);
 	}
 	amdgpu_bo_unref(&adev->gart.bo);
+	dma_unmap_page(&adev->pdev->dev, sg_dma_address(sg->sgl), adev->gart.table_size,
+		       DMA_BIDIRECTIONAL);
 	sg_free_table(sg);
 	kfree(sg);
 	p = virt_to_page(adev->gart.ptr);



