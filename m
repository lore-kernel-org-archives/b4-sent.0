From: Devon Openheim <devopenm@proton.me>
Date: Tue, 08 Dec 2026 16:31:50 +0100
Subject: [PATCH] drm/msm: propagate deferred probe from GPU regulator
 lookups
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261208-msm-gpu-defer-v1-1-682b8e922b1a@proton.me>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/6tWKk4tykwtVrJSqFYqSi3LLM7MzwNyDHUUlJIzE
 vPSU3UzU4B8JSMDIzNDIwML3dziXN30glLdlNS01CJdSyMzCwvTtBRjEwNzJaCegqLUtMwKsHn
 RsRB+cWlSVmpyCcgQpdpaACnEun9xAAAA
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796743909; l=2147;
 i=devopenm@proton.me; s=20261208; h=from:subject:message-id;
 bh=7jdX34RCb6r+V1dyjN+1NmQa0UmrG0XNL/mmCvyknac=;
 b=oNWnaEqs6Ek2ODN4Nycu+bASR0bVj/2N5aet3rieR8gBmNEiGqS46tlM9VR3gkzhp19g7IDuj
 k8K9Y2WCRi2CmeKxXLaYW73pcLUeTThSsIJzKsYCV8tQrnfjvN6XdBQ
X-Developer-Key: i=devopenm@proton.me; a=ed25519;
 pk=5QN9wX/PLHcvwrRZJtOUPxIcu+sgtgwwMGDIbYnlbeM=
X-Endpoint-Received: by B4 Relay for devopenm@proton.me/20261208 with auth_id=1792
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

msm_gpu_init() treats every regulator lookup failure as "supply not
described" and clears the pointer. This also hides -EPROBE_DEFER, so a
GPU whose regulator provider has not probed yet never retries and runs
without its supplies.

Look the regulators up with devm_regulator_get_optional(), which returns
-ENODEV when the supply is genuinely absent, and only clear the pointer
for that case; propagate any other error. Both supplies are optional in
the binding. This also avoids the dummy regulator that
devm_regulator_get() installs for a missing supply.

On motorola-montana (MSM8937, Adreno 505) neither vdd nor vddcx is
described in the GPU node: the GPU now probes without dummy regulator
warnings, and devfreq still scales between 192 MHz and 450 MHz.

Signed-off-by: Devon Openheim <devopenm@proton.me>
---
 drivers/gpu/drm/msm/msm_gpu.c | 16 ++++++++++++----
 1 file changed, 12 insertions(+), 4 deletions(-)

diff --git a/drivers/gpu/drm/msm/msm_gpu.c b/drivers/gpu/drm/msm/msm_gpu.c
index 831911904..a8b80c6e7 100644
--- a/drivers/gpu/drm/msm/msm_gpu.c
+++ b/drivers/gpu/drm/msm/msm_gpu.c
@@ -956,15 +956,23 @@ int msm_gpu_init(struct drm_device *drm, struct platform_device *pdev,
 		gpu->ebi1_clk = NULL;
 
 	/* Acquire regulators: */
-	gpu->gpu_reg = devm_regulator_get(&pdev->dev, "vdd");
+	gpu->gpu_reg = devm_regulator_get_optional(&pdev->dev, "vdd");
 	DBG("gpu_reg: %p", gpu->gpu_reg);
-	if (IS_ERR(gpu->gpu_reg))
+	if (IS_ERR(gpu->gpu_reg)) {
+		ret = PTR_ERR(gpu->gpu_reg);
 		gpu->gpu_reg = NULL;
+		if (ret != -ENODEV)
+			goto fail;
+	}
 
-	gpu->gpu_cx = devm_regulator_get(&pdev->dev, "vddcx");
+	gpu->gpu_cx = devm_regulator_get_optional(&pdev->dev, "vddcx");
 	DBG("gpu_cx: %p", gpu->gpu_cx);
-	if (IS_ERR(gpu->gpu_cx))
+	if (IS_ERR(gpu->gpu_cx)) {
+		ret = PTR_ERR(gpu->gpu_cx);
 		gpu->gpu_cx = NULL;
+		if (ret != -ENODEV)
+			goto fail;
+	}
 
 	platform_set_drvdata(pdev, &gpu->adreno_smmu);
 

---
base-commit: 36727e33dc6a7655d52370afb22696a0b418d70c
change-id: 20261208-msm-gpu-defer-926885fd3407

Best regards,
--  
Devon Openheim <devopenm@proton.me>

