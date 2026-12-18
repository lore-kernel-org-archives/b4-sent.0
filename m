From: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
Date: Sat, 19 Dec 2026 01:11:30 +0200
Subject: [PATCH v16 04/70] drm/msm/a5xx: map the A508, A509 and A512 speed
 bin fuses
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261219-cpr3-gfx-v16-4-34de6f321794@oss.qualcomm.com>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=4950;
 i=dmitry.baryshkov@oss.qualcomm.com; h=from:subject:message-id;
 bh=bC/qaTtzzQqDGN5kgv7v3k9FThyzt6SRc/gUoqhgVjc=;
 b=owEBbQGS/pANAwAKAYs8ij4CKSjVAcsmYgBrJb2lAENfXmOFgA47Co/KAJ083Px6r2Xci9WjC
 l+RnEfzGbyJATMEAAEKAB0WIQRMcISVXLJjVvC4lX+LPIo+Aiko1QUCayW9pQAKCRCLPIo+Aiko
 1RqSB/0bwz5ESOr209Ypc7xDnVqnBMdlv3RQ3sagarR02O9ZEMaKRq+mDqLLL4I2K+VmI7P0whr
 xuwm809dhLlyaFIJxOj6mo7aNaQtS+AOzxYOyImmx2TNAc4WU7HxZZEp7C16XZYTprHz/DC0Lny
 Pm21jHsSSM+Kmr1LqGcQufpYoMQmLy7BLnII4ShklNLKIyhjCAh21iYRofpb8awzzkBwrcTLfPK
 n8Y7R2M780tyEqzWMjbqnryYZ1cb036ggvu0/GeOsw0NiKc0WoIAEIDMAqwGNR7LjQlCdXsDlCg
 D+S4vwoGrhJLrKeSHK6Z7t+pJ0OT9t4lCjKwfacNJChmtpqR
X-Developer-Key: i=dmitry.baryshkov@oss.qualcomm.com; a=openpgp;
 fpr=8F88381DD5C873E4AE487DA5199BF1243632046A
X-Endpoint-Received: by B4 Relay for dmitry.baryshkov@oss.qualcomm.com/default with auth_id=1899
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The A508, A509 and A512 GPU OPP tables are filtered by speed bin, but
there is no mapping from the fuse value to the bin: check_speed_bin()
uses the raw fuse value as a bit index. Most fuse values are well beyond
31; on arm64 the shift wraps and picks an unrelated bit. SDM660 fuse
135 lands on bit 7, which the SDM630-derived table enables for 775 MHz,
above the 647 MHz that bin runs, while fuses 157, 146, 122, 90 and 78
select no OPP and the GPU fails to probe.

Add the fuse to bin tables of the vendor kernel to the catalog and use
them when present, and defer the probe while the fuse cannot be read
yet. Leave bin 0 for an unknown fuse, so that such a part only gets the
OPPs every bin runs, and put fuse 0, the vendor default, in the top bin.

Pick the bin numbers so that the existing device trees stay safe. The
SDM630 775 MHz OPP is masked with 0xa2, so the A508 bins are numbered
from 1: the top bin gets it, bins 2 and 3 do not. The SDM660 and SDM636
device trees merge the same table into theirs, with the other OPPs
masked 0xff. The A509 and A512 bins running 647 MHz or faster use bits
2 to 4, outside 0xa2, and get at most 647 MHz from such a table. The
bins topping out at 585, 430 and 370 MHz use bits 8 to 10 and still get
no OPP from it, rather than frequencies they cannot run.

Signed-off-by: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
---
 drivers/gpu/drm/msm/adreno/a5xx_catalog.c | 24 +++++++++++++++++++++
 drivers/gpu/drm/msm/adreno/a5xx_gpu.c     | 36 ++++++++++++++++++++++++++++---
 2 files changed, 57 insertions(+), 3 deletions(-)

diff --git a/drivers/gpu/drm/msm/adreno/a5xx_catalog.c b/drivers/gpu/drm/msm/adreno/a5xx_catalog.c
index babd320f3b73..92c284317164 100644
--- a/drivers/gpu/drm/msm/adreno/a5xx_catalog.c
+++ b/drivers/gpu/drm/msm/adreno/a5xx_catalog.c
@@ -58,6 +58,12 @@ static const struct adreno_info a5xx_gpus[] = {
 		.quirks = ADRENO_QUIRK_LMLOADKILL_DISABLE,
 		.funcs = &a5xx_gpu_funcs,
 		.zapfw = "a508_zap.mdt",
+		.speedbins = ADRENO_SPEEDBINS(
+			{ 0,   1 },
+			{ 162, 1 },
+			{ 146, 2 },
+			{ 135, 3 },
+		),
 	}, {
 		.chip_ids = ADRENO_CHIP_IDS(0x05000900),
 		.family = ADRENO_5XX,
@@ -76,6 +82,15 @@ static const struct adreno_info a5xx_gpus[] = {
 		.funcs = &a5xx_gpu_funcs,
 		/* Adreno 509 uses the same ZAP as 512 */
 		.zapfw = "a512_zap.mdt",
+		.speedbins = ADRENO_SPEEDBINS(
+			{ 0,   2 },
+			{ 157, 2 },
+			{ 146, 3 },
+			{ 135, 4 },
+			{ 122, 8 },
+			{ 90,  9 },
+			{ 78,  10 },
+		),
 	}, {
 		.chip_ids = ADRENO_CHIP_IDS(0x05010000),
 		.family = ADRENO_5XX,
@@ -108,6 +123,15 @@ static const struct adreno_info a5xx_gpus[] = {
 		.quirks = ADRENO_QUIRK_LMLOADKILL_DISABLE,
 		.funcs = &a5xx_gpu_funcs,
 		.zapfw = "a512_zap.mdt",
+		.speedbins = ADRENO_SPEEDBINS(
+			{ 0,   2 },
+			{ 157, 2 },
+			{ 146, 3 },
+			{ 135, 4 },
+			{ 122, 8 },
+			{ 90,  9 },
+			{ 78,  10 },
+		),
 	}, {
 		.chip_ids = ADRENO_CHIP_IDS(
 			0x05030002,
diff --git a/drivers/gpu/drm/msm/adreno/a5xx_gpu.c b/drivers/gpu/drm/msm/adreno/a5xx_gpu.c
index d31d11ddd34a..db6d5a7e522b 100644
--- a/drivers/gpu/drm/msm/adreno/a5xx_gpu.c
+++ b/drivers/gpu/drm/msm/adreno/a5xx_gpu.c
@@ -1806,10 +1806,11 @@ static bool a5xx_progress(struct msm_gpu *gpu, struct msm_ringbuffer *ring)
 	return progress;
 }
 
-static void check_speed_bin(struct device *dev)
+static int check_speed_bin(struct device *dev, const struct adreno_info *info)
 {
 	struct nvmem_cell *cell;
-	u32 val;
+	u32 val, fuse;
+	int i, ret;
 
 	/*
 	 * If the OPP table specifies a opp-supported-hw property then we have
@@ -1820,6 +1821,29 @@ static void check_speed_bin(struct device *dev)
 	 */
 	val = 0x80;
 
+	if (info->speedbins) {
+		ret = adreno_read_speedbin(dev, &fuse);
+		if (ret == -ENOENT)
+			fuse = 0;
+		else if (ret)
+			return dev_err_probe(dev, ret, "failed to read the speed bin\n");
+
+		val = BIT(0);
+		for (i = 0; info->speedbins[i].fuse != SHRT_MAX; i++) {
+			if (info->speedbins[i].fuse == fuse) {
+				val = BIT(info->speedbins[i].speedbin);
+				break;
+			}
+		}
+
+		if (info->speedbins[i].fuse == SHRT_MAX)
+			DRM_DEV_ERROR(dev, "missing support for speed-bin: %u\n",
+				      fuse);
+
+		devm_pm_opp_set_supported_hw(dev, &val, 1);
+		return 0;
+	}
+
 	cell = nvmem_cell_get(dev, "speed_bin");
 
 	if (!IS_ERR(cell)) {
@@ -1836,6 +1860,8 @@ static void check_speed_bin(struct device *dev)
 	}
 
 	devm_pm_opp_set_supported_hw(dev, &val, 1);
+
+	return 0;
 }
 
 static struct msm_gpu *a5xx_gpu_init(struct drm_device *dev)
@@ -1861,7 +1887,11 @@ static struct msm_gpu *a5xx_gpu_init(struct drm_device *dev)
 
 	a5xx_gpu->lm_leakage = 0x4E001A;
 
-	check_speed_bin(&pdev->dev);
+	ret = check_speed_bin(&pdev->dev, config->info);
+	if (ret) {
+		kfree(a5xx_gpu);
+		return ERR_PTR(ret);
+	}
 
 	nr_rings = 4;
 

-- 
2.47.3

