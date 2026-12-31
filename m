From: Daroc Alden <setupminimal@gmail.com>
Date: Thu, 31 Dec 2026 10:38:16 -0500
Subject: [PATCH] drm/amdgpu: fix incomplete access issue in
 amdgpu_ttm_access_memory_sdma()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261231-b4-amdgpu-vram-v1-1-6b8c3acebd0d@gmail.com>
X-B4-Tracking: v=1; b=H4sIAOd2NmsC/yWM2w7CIBBEf6XZZzcK1gv+ivFhgZViAjZAmyZN/
 12wT5MzmTkrZE6eMzy6FRLPPvtvrCAOHZiBomP0tjLIk7wKeRaoe6Rg3TjhnCjgXRGZm5IX2Su
 opzHx2y9/4fO1c570h01plrbQlBl1omiGVu2yYw3MhZyPDm0KGHkpsG0/TaN4AaAAAAA=
X-Change-ID: 20261231-b4-amdgpu-vram-89aac7925249
To: Alex Deucher <alexander.deucher@amd.com>, 
 =?utf-8?q?Christian_K=C3=B6nig?= <christian.koenig@amd.com>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>, 
 Jonathan Kim <jonathan.kim@amd.com>
Cc: amd-gfx@lists.freedesktop.org, dri-devel@lists.freedesktop.org, 
 linux-kernel@vger.kernel.org, Felix.Kuehling@amd.com, 
 Samuel Zhang <guoqing.zhang@amd.com>, stable@vger.kernel.org, 
 Daroc Alden <setupminimal@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=3917;
 i=setupminimal@gmail.com; h=from:subject:message-id;
 bh=bm6mQykCzowtzxYwsT0to+vA9IjpQ6V1TJ/iEHeMEXs=;
 b=owGbwMvMwCF4WebXKytRpjuMp9WSGLLNyn5emrJ84ot5s13LHppWv1Sa7h8sdjPNQZ2BY8Pxn
 lmHQlNudExkYRDkYLAUU2Th+bBIwneHyH+57lYTmDmsTCBDpEUaGICAhYEvNzGv1EjHSM9U21DP
 EMjQMWLg4hSAqV65ipGh58zuLt/l6yNDeXxLbufW3w7w0s/RmvXROaKu//SrzvajjAytv/Nq7ed
 uTHu/Zl6CvI7v90sP9d4lL163YrL7mQgLVeE5AA==
X-Developer-Key: i=setupminimal@gmail.com; a=openpgp;
 fpr=0CF0A2184DB814FF1E8B8534D31CFAEA3A1502DC
X-Endpoint-Received: by B4 Relay for setupminimal@gmail.com/default with auth_id=2065
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Samuel Zhang <guoqing.zhang@amd.com>

A non-page-aligned, page-length access to video memory can return (or
overwrite) unrelated pages. The existing code ignores the remaining size
of the contiguous memory block on the VRAM side, and copies a whole page
unconditionally.

The fix is to copy in a loop, copying only up to the end of the current
block on each pass. Samuel Zhang noticed this problem in 2024, and sent a
patch [1], but it was never applied. This commit is almost the same,
except that the addresses are separated out into their own variables and
the non-VRAM address is advanced inside the loop, as reviewers at the
time asked.

[1]: https://lore.kernel.org/all/20240812065929.1842802-2-guoqing.zhang@amd.com/

While working on an unrelated kernel project with me, Claude noticed
that Zhang's patch had never been applied, and the bug was still
reachable. On my Navi 14 card, with a 7.3.10-based kernel, 524 of 2,048
unaligned reads triggered the bug. I didn't test the write path, but by
inspection I would expect a similar rate. With this patch applied, the
bug could not be reproduced on either path.

Fixes: 590e86fe3462 ("drm/amdgpu: fix broken debug sdma vram access function")
Cc: stable@vger.kernel.org
Signed-off-by: Samuel Zhang <guoqing.zhang@amd.com>
[setupminimal@gmail.com: had Claude split variables and advance pointer]
Assisted-by: Claude:claude-opus-5-6 sparse
Signed-off-by: Daroc Alden <setupminimal@gmail.com>
---
 drivers/gpu/drm/amd/amdgpu/amdgpu_ttm.c | 26 ++++++++++++++++----------
 1 file changed, 16 insertions(+), 10 deletions(-)

diff --git a/drivers/gpu/drm/amd/amdgpu/amdgpu_ttm.c b/drivers/gpu/drm/amd/amdgpu/amdgpu_ttm.c
index 642150d60c4b..b6c6c929ecb4 100644
--- a/drivers/gpu/drm/amd/amdgpu/amdgpu_ttm.c
+++ b/drivers/gpu/drm/amd/amdgpu/amdgpu_ttm.c
@@ -1609,7 +1609,7 @@ static int amdgpu_ttm_access_memory_sdma(struct ttm_buffer_object *bo,
 	struct amdgpu_res_cursor src_mm;
 	struct amdgpu_job *job;
 	struct dma_fence *fence;
-	uint64_t src_addr, dst_addr;
+	uint64_t vram_addr, gart_addr;
 	unsigned int num_dw;
 	int r, idx;
 
@@ -1625,7 +1625,8 @@ static int amdgpu_ttm_access_memory_sdma(struct ttm_buffer_object *bo,
 	if (write)
 		memcpy(adev->mman.sdma_access_ptr, buf, len);
 
-	num_dw = ALIGN(adev->mman.buffer_funcs->copy_num_dw, 8);
+	/* A page can be in two blocks of VRAM, if offset is unaligned. */
+	num_dw = ALIGN(adev->mman.buffer_funcs->copy_num_dw * 2, 8);
 	r = amdgpu_job_alloc_with_ib(adev, &adev->mman.default_entity.base,
 				     AMDGPU_FENCE_OWNER_UNDEFINED,
 				     num_dw * 4, AMDGPU_IB_POOL_DELAYED,
@@ -1635,15 +1636,20 @@ static int amdgpu_ttm_access_memory_sdma(struct ttm_buffer_object *bo,
 		goto out;
 
 	mutex_lock(&adev->mman.default_entity.lock);
+	gart_addr = amdgpu_bo_gpu_offset(adev->mman.sdma_access_bo);
 	amdgpu_res_first(abo->tbo.resource, offset, len, &src_mm);
-	src_addr = amdgpu_ttm_domain_start(adev, bo->resource->mem_type) +
-		src_mm.start;
-	dst_addr = amdgpu_bo_gpu_offset(adev->mman.sdma_access_bo);
-	if (write)
-		swap(src_addr, dst_addr);
-
-	amdgpu_emit_copy_buffer(adev, &job->ibs[0], src_addr, dst_addr,
-				PAGE_SIZE, 0);
+	while (src_mm.remaining) {
+		vram_addr = amdgpu_ttm_domain_start(adev, bo->resource->mem_type) +
+			src_mm.start;
+		if (write)
+			amdgpu_emit_copy_buffer(adev, &job->ibs[0], gart_addr,
+						vram_addr, src_mm.size, 0);
+		else
+			amdgpu_emit_copy_buffer(adev, &job->ibs[0], vram_addr,
+						gart_addr, src_mm.size, 0);
+		gart_addr += src_mm.size;
+		amdgpu_res_next(&src_mm, src_mm.size);
+	}
 
 	fence = amdgpu_ttm_job_submit(adev, &adev->mman.default_entity, job, num_dw);
 	mutex_unlock(&adev->mman.default_entity.lock);

---
base-commit: e7b61e848adbfe70a19a9505852d853cd9c8ffde
change-id: 20261231-b4-amdgpu-vram-89aac7925249

Best regards,
--  
Daroc Alden (they/them)
Editor, LWN | https://lwn.net

