From: Suyuan Wang <shyckless@gmail.com>
Date: Wed, 09 Dec 2026 15:21:02 +0000
Subject: [PATCH v2] drm/amdgpu: Unreserve the GART BO before freeing it on
 bind failure
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
Message-Id: <20261209-amdgpu-gart-v2-1-cc05c81ee75c@gmail.com>
X-B4-Tracking: v=1; b=H4sIAN5xGWsC/yXMSQqAMAxA0atI1hZscL6KuKhtrBEcaFUE8e5WX
 b7F/xd4ckwe6ugCRwd7XuYAjCPQg5otCTbBgAnmEpNKqMnYdRdWuU1II1H3ZaqKrINQrI56Pr9
 b0/72ezeS3t4F3PcDzr/+v28AAAA=
X-Change-ID: 20261209-amdgpu-gart-1d12cf84a75b
To: alexander.deucher@amd.com, christian.koenig@amd.com
Cc: simona@ffwll.ch, Felix.Kuehling@amd.com, linux-kernel@vger.kernel.org, 
 dri-devel@lists.freedesktop.org, amd-gfx@lists.freedesktop.org, 
 airlied@gmail.com
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796829662; l=2324;
 i=shyckless@gmail.com; s=default; h=from:subject:message-id;
 bh=L8kesouyyIJHWrStBGZzVZKKMuCwpDS9UlQKqiCC9Dg=;
 b=sNWnIWllLYHjGtI+24u4V15p0xWCOlmoWrNODEk4iR6B5PubX1JgiJPO795A769rcvX5c7ULa
 BB4X4wT6F4pCCJHpeHxsYV32qQFD/qGJNLa4FHcKE5BL7cmn0uhi08z
X-Developer-Key: i=shyckless@gmail.com; a=ed25519;
 pk=pMtccVGiWES3bV+7YBFuBclkvq2n2HBHQ5azaBrK2lY=
X-Endpoint-Received: by B4 Relay for shyckless@gmail.com/default with auth_id=1498
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Suyuan Wang <stevewong@hust.edu.cn>

When amdgpu_ttm_alloc_gart() fails in amdgpu_gart_table_ram_alloc(),
the code calls amdgpu_gart_table_ram_free() while the BO is still
reserved:

	ret = amdgpu_ttm_alloc_gart(&adev->gart.bo->tbo);
	if (ret)
		amdgpu_gart_table_ram_free(adev);
	amdgpu_bo_unreserve(bo);

	return 0;

amdgpu_gart_table_ram_free() reserves the same BO again, so it waits
for a reservation that the current task already holds. If the wait is
interrupted and the cleanup returns, amdgpu_gart_table_ram_alloc()
still returns success although adev->gart.bo has been cleared, and
gmc_v9_0_sw_init() goes on without the GART table.

Unreserve the BO before calling amdgpu_gart_table_ram_free(), and return
the error from amdgpu_ttm_alloc_gart() instead of reporting success.

Found with a static analysis tool and checked by hand.

Fixes: c9a502e981a9 ("drm/amdgpu: Allocate GART table in RAM for AMD APU")
Cc: stable@vger.kernel.org
Reviewed-by: Christian König <christian.koenig@amd.com>
Co-developed-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Suyuan Wang <stevewong@hust.edu.cn>
---
Changes in v2:
- Return ret at the end instead of a separate return in the error
  branch, and add Christian's Reviewed-by (Christian).

v1: https://lore.kernel.org/all/20261209-amdgpu-gart-v1-1-873601df54d7@gmail.com/

Compile tested on x86_64 (W=1, no new warnings). This path is only
used when gmc_v9_0 puts the GART table in system memory
(adev->gmc.real_vram_size == 0), and I don't have such a system to test
it.
---
 drivers/gpu/drm/amd/amdgpu/amdgpu_gart.c | 4 ++--
 1 file changed, 2 insertions(+), 2 deletions(-)

diff --git a/drivers/gpu/drm/amd/amdgpu/amdgpu_gart.c b/drivers/gpu/drm/amd/amdgpu/amdgpu_gart.c
index c4c21dbbbdbf..614c112062e8 100644
--- a/drivers/gpu/drm/amd/amdgpu/amdgpu_gart.c
+++ b/drivers/gpu/drm/amd/amdgpu/amdgpu_gart.c
@@ -200,11 +200,11 @@ int amdgpu_gart_table_ram_alloc(struct amdgpu_device *adev)
 	adev->gart.ptr = page_to_virt(p);
 	/* Make GART table accessible in VMID0 */
 	ret = amdgpu_ttm_alloc_gart(&adev->gart.bo->tbo);
+	amdgpu_bo_unreserve(bo);
 	if (ret)
 		amdgpu_gart_table_ram_free(adev);
-	amdgpu_bo_unreserve(bo);
 
-	return 0;
+	return ret;
 
 error_resv:
 	amdgpu_bo_unreserve(bo);



