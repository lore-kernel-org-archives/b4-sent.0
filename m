From: Suyuan Wang <shyckless@gmail.com>
Date: Wed, 09 Dec 2026 12:04:19 +0000
Subject: [PATCH] drm/amdgpu: Unreserve the GART BO before freeing it on
 bind failure
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261209-amdgpu-gart-v1-1-873601df54d7@gmail.com>
X-B4-Tracking: v=1; b=H4sIAMJDGWsC/yXMQQqAIBBA0avIrBNKyrCrRAutySaoRC2C6O5ZL
 d/i/wsCesIADbvA40GBtjWhyBj0k14tchqSQeRCFiJXXC+DdTu32kdeyrrSZW2URAOpcB5HOr9
 b2/0Ou5mxj+8C7vsB3HFjU28AAAA=
X-Change-ID: 20261209-amdgpu-gart-4675a47b96eb
To: christian.koenig@amd.com, alexander.deucher@amd.com
Cc: amd-gfx@lists.freedesktop.org, airlied@gmail.com, 
 Harish.Kasiviswanathan@amd.com, dri-devel@lists.freedesktop.org, 
 linux-kernel@vger.kernel.org, simona@ffwll.ch, Felix.Kuehling@amd.com
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796817859; l=2029;
 i=shyckless@gmail.com; s=default; h=from:subject:message-id;
 bh=k1YAMmyUbZHvleF8DRj+I521mGDZw3Kn0kPqkKa+3Gk=;
 b=yAWLfRflFvDOvD7sEqxAewmaGraj1m85xh3+1GjcTSokp3iKjbrQb6ThzvqcdXtEJLAdDN2Hv
 IWrVmiLb2SZD9IbDZSgaOT3i/PzpV59yqBF4jyPTlwxbDqk9rLG15UG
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
Co-developed-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Suyuan Wang <stevewong@hust.edu.cn>
---
Compile tested on x86_64 (W=1, no new warnings). This path is only
used when gmc_v9_0 puts the GART table in system memory
(adev->gmc.real_vram_size == 0), and I don't have such a system to test
it.
---
 drivers/gpu/drm/amd/amdgpu/amdgpu_gart.c | 6 ++++--
 1 file changed, 4 insertions(+), 2 deletions(-)

diff --git a/drivers/gpu/drm/amd/amdgpu/amdgpu_gart.c b/drivers/gpu/drm/amd/amdgpu/amdgpu_gart.c
index c4c21dbbbdbf..b808e935cab3 100644
--- a/drivers/gpu/drm/amd/amdgpu/amdgpu_gart.c
+++ b/drivers/gpu/drm/amd/amdgpu/amdgpu_gart.c
@@ -200,9 +200,11 @@ int amdgpu_gart_table_ram_alloc(struct amdgpu_device *adev)
 	adev->gart.ptr = page_to_virt(p);
 	/* Make GART table accessible in VMID0 */
 	ret = amdgpu_ttm_alloc_gart(&adev->gart.bo->tbo);
-	if (ret)
-		amdgpu_gart_table_ram_free(adev);
 	amdgpu_bo_unreserve(bo);
+	if (ret) {
+		amdgpu_gart_table_ram_free(adev);
+		return ret;
+	}
 
 	return 0;
 



