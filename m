From: Suyuan Wang <shyckless@gmail.com>
Date: Sun, 13 Dec 2026 11:05:49 +0000
Subject: [PATCH] drm/msm/a6xx: Disable GMU runtime PM when the bind fails
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-a6xx-gmu-rpm-v1-1-d855d445ac70@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAx8HmsC/yXMTQ5AMBBA4avIrE2iJYqriAU1GImftEiTxt0Vy
 2/xngdLhslCFXkwdLHlbQ0QcQR6ateRkPtgkInMhRQptrlzOC4nmn1B1VOZKdUVOikgJLuhgd2
 3q5vf9uxm0sf7gPt+AChgsxlwAAAA
X-Change-ID: 20261213-a6xx-gmu-rpm-7de9477b8c08
To: robin.clark@oss.qualcomm.com, lumag@kernel.org
Cc: marijn.suijten@somainline.org, linux-arm-msm@vger.kernel.org, 
 konradybcio@kernel.org, dri-devel@lists.freedesktop.org, airlied@gmail.com, 
 simona@ffwll.ch, akhilpo@oss.qualcomm.com, freedreno@lists.freedesktop.org, 
 jesszhan0024@gmail.com, elkin@google.com, abhinav.kumar@linux.dev, 
 sean@poorly.run, linux-kernel@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797159948; l=2149;
 i=shyckless@gmail.com; s=default; h=from:subject:message-id;
 bh=d92U0azmGur8nLd0P9JvOwq7UfZotelwJdtxOIgtRBY=;
 b=XN33M9FtJBsY0FJnR7P7QgcjrZPEkKIDqY/TKP23dbm0R8UkqcWN1MIT0n7nWBJw1yfynXNZZ
 KonkgRspWIUDa9SU+Tu2BUw4aYLLFwpslP+IFhstNPuDNG3CoecQUSb
X-Developer-Key: i=shyckless@gmail.com; a=ed25519;
 pk=pMtccVGiWES3bV+7YBFuBclkvq2n2HBHQ5azaBrK2lY=
X-Endpoint-Received: by B4 Relay for shyckless@gmail.com/default with auth_id=1498
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Suyuan Wang <stevewong@hust.edu.cn>

a6xx_gmu_pdev_bind() calls pm_runtime_enable() first and then does work
that can fail, but none of its error paths call pm_runtime_disable().

Some of these failures are normal. For example, qmp_get() returns
-EPROBE_DEFER when the AOSS driver has not probed yet. Runtime PM is
then still enabled when the bind is tried again, and the second
pm_runtime_enable() prints "Unbalanced pm_runtime_enable!".

The component framework does not call the unbind callback for a
component whose bind failed, so nothing else undoes the enable. Disable
runtime PM on all error paths.

Found with a static analysis tool and checked by hand.

Fixes: 4b565ca5a2cb ("drm/msm: Add A6XX device support")
Cc: stable@vger.kernel.org
Co-developed-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Suyuan Wang <stevewong@hust.edu.cn>
---
Compile tested only (arm64, W=1). I don't have the hardware.

a6xx_gmu_wrapper_pdev_bind() has the same problem. It is not changed
here because Elkin Cruz already sent a fix for it, under its old name
a6xx_gmu_wrapper_init():
https://lore.kernel.org/linux-arm-msm/20261120192446.2874087-1-elkin@google.com/
---
 drivers/gpu/drm/msm/adreno/a6xx_gmu.c | 7 +++++--
 1 file changed, 5 insertions(+), 2 deletions(-)

diff --git a/drivers/gpu/drm/msm/adreno/a6xx_gmu.c b/drivers/gpu/drm/msm/adreno/a6xx_gmu.c
index 48f61b62b58a..a846de4e61bb 100644
--- a/drivers/gpu/drm/msm/adreno/a6xx_gmu.c
+++ b/drivers/gpu/drm/msm/adreno/a6xx_gmu.c
@@ -2348,11 +2348,11 @@ static int a6xx_gmu_pdev_bind(struct a6xx_gpu *a6xx_gpu, struct device *dev)
 	/* Get the list of clocks */
 	ret = a6xx_gmu_clocks_probe(gmu);
 	if (ret)
-		return ret;
+		goto err_rpm;
 
 	ret = a6xx_gmu_memory_probe(adreno_gpu->base.dev, gmu);
 	if (ret)
-		return ret;
+		goto err_rpm;
 
 
 	/* A660 now requires handling "prealloc requests" in GMU firmware
@@ -2557,6 +2557,9 @@ static int a6xx_gmu_pdev_bind(struct a6xx_gpu *a6xx_gpu, struct device *dev)
 err_memory:
 	a6xx_gmu_memory_free(gmu);
 
+err_rpm:
+	pm_runtime_disable(gmu->dev);
+
 	return ret;
 }
 



