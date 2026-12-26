From: Bin Kong <0x200kb@gmail.com>
Date: Sun, 27 Dec 2026 02:21:21 +0800
Subject: [PATCH v2] drm/msm/a2xx: Guard GPUMMU invalidation with runtime PM
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261227-lumia-04-a2xx-gpummu-pm-v2-1-5f4bacd19114@gmail.com>
X-B4-Tracking: v=1; b=H4sIAKAFMGsC/3WNQQ6CMBBFr0K6dgwzgBBX3sOwKKXAGApNSwmGc
 HcB3bp8yf/vrcJrx9qLe7QKp2f2PA470CUSqpNDq4HrnQXFdEOKc+iDYQlxCpKWBVobjAlgDaB
 EJJXUMpGV2N/W6YaX0/wsv+xD9dJqOnTHomM/je59pmc8dr8K/a/MCAiFpqZOM8yLJnu0RnJ/V
 aMR5bZtH/fuLMTQAAAA
X-Change-ID: 20261207-lumia-04-a2xx-gpummu-pm-1a112c3da3ab
To: David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>, 
 Rob Clark <robin.clark@oss.qualcomm.com>, 
 Dmitry Baryshkov <lumag@kernel.org>
Cc: Sean Paul <sean@poorly.run>, linux-kernel@vger.kernel.org, 
 Konrad Dybcio <konradybcio@kernel.org>, 
 Akhil P Oommen <akhilpo@oss.qualcomm.com>, linux-arm-msm@vger.kernel.org, 
 dri-devel@lists.freedesktop.org, 
 Marijn Suijten <marijn.suijten@somainline.org>, 
 freedreno@lists.freedesktop.org, Jessica Zhang <jesszhan0024@gmail.com>, 
 Abhinav Kumar <abhinav.kumar@linux.dev>, stable@vger.kernel.org, 
 Bin Kong <0x200kb@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798309282; l=3878;
 i=0x200kb@gmail.com; s=lumia-b4; h=from:subject:message-id;
 bh=RmDnyBgKJoVswq4omV6dfgD7oId6f7FQidoWcXrVwno=;
 b=NjCGsewR27TI4wkmQwEvIFymYHYl7ys3spJjq8EhHhoVPnKo4PAgCG97EOagLwfd14GhIAd90
 KnYthxXnFTRDdR95qBCCeLn0iAp4CCoaW8EL2TZFj1TjFA9PQGqjFYR
X-Developer-Key: i=0x200kb@gmail.com; a=ed25519;
 pk=JxrXstI7t0Ch0PtgQy9T7B6frkqCxfLPD8H4RK9kxxU=
X-Endpoint-Received: by B4 Relay for 0x200kb@gmail.com/lumia-b4 with auth_id=1779
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

a2xx_gpummu_map() and a2xx_gpummu_unmap() write REG_A2XX_MH_MMU_INVALIDATE
unconditionally. When GEM buffers are mapped or unmapped before
a2xx_hw_init() runs or while the GPU is runtime suspended, the GPU clocks
are off and the unclocked AHB register write triggers a bus abort.

Guard the TLB invalidation with pm_runtime_get_if_active() and
pm_runtime_put(). Using pm_runtime_get_if_active() ensures TLB flushes
still execute while the GPU remains RPM_ACTIVE during its autosuspend
delay window, while safely skipping the register write when runtime
suspended (since a2xx_hw_init() unconditionally invalidates the entire
MMU on resume).

Tested on Nokia Lumia 1020 (MSM8960v3 / Adreno 225, chip_id 0x02020506)
running Sway (WLR_RENDERER=gles2), es2gears_wayland, and mpv --vo=gpu.

Fixes: c2052a4e5c99 ("drm/msm: implement a2xx mmu")
Cc: stable@vger.kernel.org
Signed-off-by: Bin Kong <0x200kb@gmail.com>
---
Base: linux-next (next-20261221)

Tool disclosure: an AI coding assistant assisted with investigating the
Adreno 225 bring-up and drafting this patch; the fix was verified on real
MSM8960v3 / Adreno 225 hardware (Nokia Lumia 1020 RM-875) running Linux
6.12 and rebased onto linux-next (next-20261221).
---
Changes in v2:
- Use pm_runtime_get_if_active() instead of pm_runtime_get_if_in_use() so
  TLB invalidations are not skipped during the autosuspend delay window
  while the GPU is still RPM_ACTIVE with usage_count == 0.
- Replace pm_runtime_mark_last_busy() + deprecated
  pm_runtime_put_autosuspend() with pm_runtime_put().
- Link to v1: https://patch.msgid.link/20261227-lumia-04-a2xx-gpummu-pm-v1-1-8e2fd45178f5@gmail.com
---
 drivers/gpu/drm/msm/adreno/a2xx_gpummu.c | 25 +++++++++++++++++++------
 1 file changed, 19 insertions(+), 6 deletions(-)

diff --git a/drivers/gpu/drm/msm/adreno/a2xx_gpummu.c b/drivers/gpu/drm/msm/adreno/a2xx_gpummu.c
index e2225c5ba..508adea89 100644
--- a/drivers/gpu/drm/msm/adreno/a2xx_gpummu.c
+++ b/drivers/gpu/drm/msm/adreno/a2xx_gpummu.c
@@ -2,6 +2,7 @@
 /* Copyright (c) 2018 The Linux Foundation. All rights reserved. */
 
 #include <linux/dma-mapping.h>
+#include <linux/pm_runtime.h>
 
 #include "msm_drv.h"
 #include "msm_mmu.h"
@@ -28,6 +29,22 @@ static void a2xx_gpummu_detach(struct msm_mmu *mmu)
 {
 }
 
+static void a2xx_gpummu_invalidate(struct a2xx_gpummu *gpummu)
+{
+	struct device *dev = &gpummu->gpu->pdev->dev;
+
+	/*
+	 * Avoid touching GPU AHB registers before hw_init or while runtime
+	 * suspended; a2xx_hw_init() invalidates the entire MMU on resume.
+	 */
+	if (pm_runtime_get_if_active(dev) > 0) {
+		gpu_write(gpummu->gpu, REG_A2XX_MH_MMU_INVALIDATE,
+			  A2XX_MH_MMU_INVALIDATE_INVALIDATE_ALL |
+			  A2XX_MH_MMU_INVALIDATE_INVALIDATE_TC);
+		pm_runtime_put(dev);
+	}
+}
+
 static int a2xx_gpummu_map(struct msm_mmu *mmu, uint64_t iova,
 			   struct sg_table *sgt, size_t off, size_t len,
 			   int prot)
@@ -53,9 +70,7 @@ static int a2xx_gpummu_map(struct msm_mmu *mmu, uint64_t iova,
 	}
 
 	/* we can improve by deferring flush for multiple map() */
-	gpu_write(gpummu->gpu, REG_A2XX_MH_MMU_INVALIDATE,
-		A2XX_MH_MMU_INVALIDATE_INVALIDATE_ALL |
-		A2XX_MH_MMU_INVALIDATE_INVALIDATE_TC);
+	a2xx_gpummu_invalidate(gpummu);
 	return 0;
 }
 
@@ -68,9 +83,7 @@ static int a2xx_gpummu_unmap(struct msm_mmu *mmu, uint64_t iova, size_t len)
 	for (i = 0; i < len / GPUMMU_PAGE_SIZE; i++, idx++)
                 gpummu->table[idx] = 0;
 
-	gpu_write(gpummu->gpu, REG_A2XX_MH_MMU_INVALIDATE,
-		A2XX_MH_MMU_INVALIDATE_INVALIDATE_ALL |
-		A2XX_MH_MMU_INVALIDATE_INVALIDATE_TC);
+	a2xx_gpummu_invalidate(gpummu);
 	return 0;
 }
 

---
base-commit: 742bc5bf1c12d4ca86de3d45fc3347781332dd54
change-id: 20261207-lumia-04-a2xx-gpummu-pm-1a112c3da3ab

Best regards,
--  
Bin Kong <0x200kb@gmail.com>

