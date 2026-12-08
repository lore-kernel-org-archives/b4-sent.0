From: Devon Openheim <devopenm@proton.me>
Date: Tue, 08 Dec 2026 19:43:33 +0100
Subject: [PATCH v2] drm/msm: drop unused GPU vdd/vddcx regulator lookups
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261208-msm-gpu-defer-v2-1-1795f788ff68@proton.me>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/3WNyw6CMBBFf4XM2jF0VCys/A/DgscANSlt2kI0p
 P9uwbXLk5x77gaenWIPVbaB41V5ZeYEdMqgm5p5ZFR9YqCcCkG5RO01jnbBngd2WFIh5W3oL9f
 8DmljHQ/qffSe9Y/90r64C3tkNyblg3Gf43AVu/evvQoUWEhqJZdErWge1plg5rNmqGOMXzqpf
 O+8AAAA
X-Change-ID: 20261208-msm-gpu-defer-926885fd3407
To: Rob Clark <robin.clark@oss.qualcomm.com>, Sean Paul <sean@poorly.run>, 
 Konrad Dybcio <konradybcio@kernel.org>, 
 Akhil P Oommen <akhilpo@oss.qualcomm.com>, 
 Dmitry Baryshkov <lumag@kernel.org>, 
 Abhinav Kumar <abhinav.kumar@linux.dev>, 
 Jessica Zhang <jesszhan0024@gmail.com>, 
 Marijn Suijten <marijn.suijten@somainline.org>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>
Cc: linux-arm-msm@vger.kernel.org, dri-devel@lists.freedesktop.org, 
 freedreno@lists.freedesktop.org, linux-kernel@vger.kernel.org, 
 Devon Openheim <devopenm@proton.me>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796755413; l=5046;
 i=devopenm@proton.me; s=20261208; h=from:subject:message-id;
 bh=fl3oDEGFr55xlNbchK3V2qxhP5BorlbZdblJ9b6i7Y0=;
 b=Ra2BtKKuJpcoqd1Pk2TCp7UPqReo3O5ZJtjl5qFhRbUnD9gcjt/UnFJL1IDa+HDfZq6Kklgil
 IdwUhXvhns2AzJSHo9Nx8ZqHXvF/VNTGPVcVxbyhZDpsfTWbFrDbOwx
X-Developer-Key: i=devopenm@proton.me; a=ed25519;
 pk=5QN9wX/PLHcvwrRZJtOUPxIcu+sgtgwwMGDIbYnlbeM=
X-Endpoint-Received: by B4 Relay for devopenm@proton.me/20261208 with auth_id=1792
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

gpu_reg ("vdd") and gpu_cx ("vddcx") are legacy regulator lookups from
before power supplies were modelled with genpd. Neither supply is
described by the GPU binding, and no qcom,adreno node under arch/arm/ or
arch/arm64/ declares them.

On genpd-based platforms such as MSM8937 the lookups only produce
"supply vdd not found, using dummy regulator" messages (and the same for
vddcx) during probe. Drop the lookups along with the enable/disable
helpers that were their only users, and the now unused regulator include.

Removing that include leaves msm_gem_shrinker.c without the <linux/swap.h>
declarations it relied on indirectly, so include the header there
directly.

Suggested-by: Rob Clark <robin.clark@oss.qualcomm.com>
Signed-off-by: Devon Openheim <devopenm@proton.me>
---
The MSM GPU driver still looks up "vdd" and "vddcx" regulators for the GPU
device. These predate genpd, when power supplies were modelled as
regulators, and neither supply is described by the GPU binding. No
qcom,adreno node under arch/arm/ or arch/arm64/ declares them either, so
the lookups only trigger dummy-regulator probe warnings on genpd-based
platforms such as MSM8937.

v1 converted the lookups to devm_regulator_get_optional(). Following Rob's
review, drop the regulator handling entirely instead.
---
Changes in v2:
- Drop the unused vdd/vddcx regulator lookups and their enable/disable
  helpers instead of converting them to devm_regulator_get_optional(),
  after verifying that no upstream qcom,adreno node uses either supply.
- Link to v1: https://patch.msgid.link/20261208-msm-gpu-defer-v1-1-682b8e922b1a@proton.me
---
 drivers/gpu/drm/msm/msm_gem_shrinker.c |  1 +
 drivers/gpu/drm/msm/msm_gpu.c          | 52 ----------------------------------
 drivers/gpu/drm/msm/msm_gpu.h          |  2 --
 3 files changed, 1 insertion(+), 54 deletions(-)

diff --git a/drivers/gpu/drm/msm/msm_gem_shrinker.c b/drivers/gpu/drm/msm/msm_gem_shrinker.c
index 52a8f5fae..e4a91fb68 100644
--- a/drivers/gpu/drm/msm/msm_gem_shrinker.c
+++ b/drivers/gpu/drm/msm/msm_gem_shrinker.c
@@ -6,6 +6,7 @@
 
 #include <linux/vmalloc.h>
 #include <linux/sched/mm.h>
+#include <linux/swap.h>
 
 #include "msm_drv.h"
 #include "msm_gem.h"
diff --git a/drivers/gpu/drm/msm/msm_gpu.c b/drivers/gpu/drm/msm/msm_gpu.c
index 831911904..b1ed71662 100644
--- a/drivers/gpu/drm/msm/msm_gpu.c
+++ b/drivers/gpu/drm/msm/msm_gpu.c
@@ -23,39 +23,6 @@
  * Power Management:
  */
 
-static int enable_pwrrail(struct msm_gpu *gpu)
-{
-	struct drm_device *dev = gpu->dev;
-	int ret = 0;
-
-	if (gpu->gpu_reg) {
-		ret = regulator_enable(gpu->gpu_reg);
-		if (ret) {
-			DRM_DEV_ERROR(dev->dev, "failed to enable 'gpu_reg': %d\n", ret);
-			return ret;
-		}
-	}
-
-	if (gpu->gpu_cx) {
-		ret = regulator_enable(gpu->gpu_cx);
-		if (ret) {
-			DRM_DEV_ERROR(dev->dev, "failed to enable 'gpu_cx': %d\n", ret);
-			return ret;
-		}
-	}
-
-	return 0;
-}
-
-static int disable_pwrrail(struct msm_gpu *gpu)
-{
-	if (gpu->gpu_cx)
-		regulator_disable(gpu->gpu_cx);
-	if (gpu->gpu_reg)
-		regulator_disable(gpu->gpu_reg);
-	return 0;
-}
-
 static int enable_clk(struct msm_gpu *gpu)
 {
 	if (gpu->core_clk && gpu->fast_rate)
@@ -104,10 +71,6 @@ int msm_gpu_pm_resume(struct msm_gpu *gpu)
 	DBG("%s", gpu->name);
 	trace_msm_gpu_resume(0);
 
-	ret = enable_pwrrail(gpu);
-	if (ret)
-		return ret;
-
 	ret = enable_clk(gpu);
 	if (ret)
 		return ret;
@@ -140,10 +103,6 @@ int msm_gpu_pm_suspend(struct msm_gpu *gpu)
 	if (ret)
 		return ret;
 
-	ret = disable_pwrrail(gpu);
-	if (ret)
-		return ret;
-
 	gpu->suspend_count++;
 
 	return 0;
@@ -955,17 +914,6 @@ int msm_gpu_init(struct drm_device *drm, struct platform_device *pdev,
 	if (IS_ERR(gpu->ebi1_clk))
 		gpu->ebi1_clk = NULL;
 
-	/* Acquire regulators: */
-	gpu->gpu_reg = devm_regulator_get(&pdev->dev, "vdd");
-	DBG("gpu_reg: %p", gpu->gpu_reg);
-	if (IS_ERR(gpu->gpu_reg))
-		gpu->gpu_reg = NULL;
-
-	gpu->gpu_cx = devm_regulator_get(&pdev->dev, "vddcx");
-	DBG("gpu_cx: %p", gpu->gpu_cx);
-	if (IS_ERR(gpu->gpu_cx))
-		gpu->gpu_cx = NULL;
-
 	platform_set_drvdata(pdev, &gpu->adreno_smmu);
 
 	msm_devfreq_init(gpu);
diff --git a/drivers/gpu/drm/msm/msm_gpu.h b/drivers/gpu/drm/msm/msm_gpu.h
index bc5b31eb1..eef122d3b 100644
--- a/drivers/gpu/drm/msm/msm_gpu.h
+++ b/drivers/gpu/drm/msm/msm_gpu.h
@@ -12,7 +12,6 @@
 #include <linux/devfreq.h>
 #include <linux/interconnect.h>
 #include <linux/pm_opp.h>
-#include <linux/regulator/consumer.h>
 
 #include "msm_drv.h"
 #include "msm_fence.h"
@@ -224,7 +223,6 @@ struct msm_gpu {
 	struct drm_gpuvm *vm;
 
 	/* Power Control: */
-	struct regulator *gpu_reg, *gpu_cx;
 	struct clk_bulk_data *grp_clks;
 	int nr_clocks;
 	struct clk *ebi1_clk, *core_clk, *rbbmtimer_clk;

---
base-commit: 36727e33dc6a7655d52370afb22696a0b418d70c
change-id: 20261208-msm-gpu-defer-926885fd3407

Best regards,
--  
Devon Openheim <devopenm@proton.me>

