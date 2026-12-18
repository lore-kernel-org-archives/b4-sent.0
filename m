From: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
Date: Sat, 19 Dec 2026 01:11:27 +0200
Subject: [PATCH v16 01/70] drm/msm/a5xx: power the GPU down again when its
 resume fails
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261219-cpr3-gfx-v16-1-34de6f321794@oss.qualcomm.com>
References: <20261219-cpr3-gfx-v16-0-34de6f321794@oss.qualcomm.com>
In-Reply-To: <20261219-cpr3-gfx-v16-0-34de6f321794@oss.qualcomm.com>
To: Rob Clark <robin.clark@oss.qualcomm.com>, Sean Paul <sean@poorly.run>, 
 Konrad Dybcio <konradybcio@kernel.org>, 
 Akhil P Oommen <akhilpo@oss.qualcomm.com>, 
 Dmitry Baryshkov <lumag@kernel.org>, 
 Abhinav Kumar <abhinav.kumar@linux.dev>, 
 Jessica Zhang <jesszhan0024@gmail.com>, 
 Marijn Suijten <marijn.suijten@somainline.org>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>, 
 Jordan Crouse <jordan@cosmicpenguin.net>, 
 Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Liam Girdwood <lgirdwood@gmail.com>, 
 Mark Brown <broonie@kernel.org>, Oleksij Rempel <o.rempel@pengutronix.de>, 
 Jon Hunter <jonathanh@nvidia.com>, 
 Romain Gantois <romain.gantois@bootlin.com>, 
 Robert Marko <robimarko@gmail.com>, Bjorn Andersson <andersson@kernel.org>, 
 Lee Jones <lee@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Stephen Boyd <sboyd@kernel.org>, Brian Masney <bmasney+clk@redhat.com>, 
 Jerome Brunet <jbrunet+clk@baylibre.com>, Ulf Hansson <ulfh@kernel.org>, 
 Viresh Kumar <viresh.kumar@linaro.org>, 
 "Rafael J. Wysocki" <rafael@kernel.org>, 
 Zhongqiu Han <zhongqiu.han@oss.qualcomm.com>, 
 Ilia Lin <ilia.lin@kernel.org>, Harry Austen <hpausten@protonmail.com>, 
 Yassine Oudjana <y.oudjana@protonmail.com>
Cc: linux-arm-msm@vger.kernel.org, dri-devel@lists.freedesktop.org, 
 freedreno@lists.freedesktop.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-pm@vger.kernel.org, mfd@lists.linux.dev, 
 linux-clk@vger.kernel.org, Krzysztof Kozlowski <krzk@kernel.org>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=1431;
 i=dmitry.baryshkov@oss.qualcomm.com; h=from:subject:message-id;
 bh=oFtuHONseb+vHmrkAFdIPbuEjp3kM+17AGiNZ4TieN8=;
 b=owEBbQGS/pANAwAKAYs8ij4CKSjVAcsmYgBrJb2kmX7FdJzBxBQv1N6lNAn2/LWASv75R3R2D
 uzV9V/uWeKJATMEAAEKAB0WIQRMcISVXLJjVvC4lX+LPIo+Aiko1QUCayW9pAAKCRCLPIo+Aiko
 1Qt5CACJdh+eF9szepobQ7DaLYz5PDgvFD6ZbdkW3Y0Ct7bnHe7fEnz0QY/1UMH/2xnJth4n5y4
 gdgHR3HcnEsuILPyTjkXqzaRh/uCF9qGw6iYLf/64uchRvDg+uAfAZHDnPAU7DzzTjavRftlM8q
 iUDhfIpqsNIuLbDkWTZCfd0NVufZXqUe2dzjMk1UyadeohSjdDhVNKYkQKsEe+c0d+8E+Pae0ca
 /K74eqjpBcEdv0eLqBl3NglgdAyNOYm9poyT6LIQeeZqsPX/HX1dz1wPS4X/sVmJs3JX3Wf/Fsh
 s6xdSdPWLPE1M5c1UG7puwK+gCS4nekZTbPieaXjm6fqwsoA
X-Developer-Key: i=dmitry.baryshkov@oss.qualcomm.com; a=openpgp;
 fpr=8F88381DD5C873E4AE487DA5199BF1243632046A
X-Endpoint-Received: by B4 Relay for dmitry.baryshkov@oss.qualcomm.com/default with auth_id=1899
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When the RBCCU or SP power domain does not come up, a5xx_pm_resume()
returns an error with the core clocks and regulators still on. The
runtime PM core then considers the GPU suspended and never calls the
suspend callback, so they stay on for good.

Undo msm_gpu_pm_resume() on these errors.

Fixes: 2401a0084614 ("drm/msm: gpu: Add support for the GPMU")
Signed-off-by: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
---
 drivers/gpu/drm/msm/adreno/a5xx_gpu.c | 11 +++++++++--
 1 file changed, 9 insertions(+), 2 deletions(-)

diff --git a/drivers/gpu/drm/msm/adreno/a5xx_gpu.c b/drivers/gpu/drm/msm/adreno/a5xx_gpu.c
index 05a5f787d2aa..647628cc772e 100644
--- a/drivers/gpu/drm/msm/adreno/a5xx_gpu.c
+++ b/drivers/gpu/drm/msm/adreno/a5xx_gpu.c
@@ -1412,16 +1412,23 @@ static int a5xx_pm_resume(struct msm_gpu *gpu)
 		DRM_ERROR("%s: timeout waiting for RBCCU GDSC enable: %X\n",
 			gpu->name,
 			gpu_read(gpu, REG_A5XX_GPMU_RBCCU_PWR_CLK_STATUS));
-		return ret;
+		goto err_suspend;
 	}
 
 	/* Turn on the SP domain */
 	gpu_write(gpu, REG_A5XX_GPMU_SP_POWER_CNTL, 0x778000);
 	ret = spin_usecs(gpu, 20, REG_A5XX_GPMU_SP_PWR_CLK_STATUS,
 		(1 << 20), (1 << 20));
-	if (ret)
+	if (ret) {
 		DRM_ERROR("%s: timeout waiting for SP GDSC enable\n",
 			gpu->name);
+		goto err_suspend;
+	}
+
+	return 0;
+
+err_suspend:
+	msm_gpu_pm_suspend(gpu);
 
 	return ret;
 }

-- 
2.47.3

