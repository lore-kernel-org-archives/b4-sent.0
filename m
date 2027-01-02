From: Edward Jessen <edwardjessen@gmail.com>
Date: Fri, 01 Jan 2027 21:19:55 -0600
Subject: [PATCH v2 1/3] media: venus: core: reserve full CP IOVA region
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270101-venus-hfi3xx-v2-1-1e6b1c03d339@gmail.com>
References: <20270101-venus-hfi3xx-v2-0-1e6b1c03d339@gmail.com>
In-Reply-To: <20270101-venus-hfi3xx-v2-0-1e6b1c03d339@gmail.com>
To: Vikash Garodia <vikash.garodia@oss.qualcomm.com>, 
 Dikshita Agarwal <dikshita.agarwal@oss.qualcomm.com>, 
 Bryan O'Donoghue <bod@kernel.org>, 
 Mauro Carvalho Chehab <mchehab@kernel.org>, 
 Vishnu Reddy <busanna.reddy@oss.qualcomm.com>, 
 Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>, 
 Stanimir Varbanov <stanimir.varbanov@linaro.org>, 
 Hans Verkuil <hverkuil@kernel.org>, Tomasz Figa <tfiga@chromium.org>, 
 Alexandre Courbot <acourbot@chromium.org>
Cc: linux-media@vger.kernel.org, linux-arm-msm@vger.kernel.org, 
 Mauro Carvalho Chehab <mchehab+samsung@kernel.org>, 
 Edward Jessen <edwardjessen@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798859994; l=1631;
 i=edwardjessen@gmail.com; h=from:subject:message-id;
 bh=gsmNQamSSZggi7SvxxrOTp69zgV/nfbF1xIM2+YqOHE=;
 b=/IICnvPterjX50ak5Wq//H7nfqh2dCvp6YlRwkeJEpENbHMKJwLEIaqeO2OcYamv1fjrjMCnS
 Su1lyM6pXdbCImnSxYuA4iVxBLU3b0a9McZDddy+WAVAg8upB5yGesZ
X-Developer-Key: i=edwardjessen@gmail.com; a=ed25519;
 pk=i/CaLjB/3M5LmIrYjEEcl4NadtmQXb5CS2fgn8A5PkQ=
X-Endpoint-Received: by B4 Relay for edwardjessen@gmail.com/default with auth_id=2081
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

core->res->cp_size exceeds VENUS_NP_RESERVE_IOVA_SIZE (0x25800000) on
both HFI 3xx (sdm660_res: 0x79000000) and HFI 4xx (sdm845_res_v2,
sc7180_res, and qcm2290_res: 0x70800000). Because venus_boot() protects
cp_size via qcom_scm_mem_protect_video_var() across all HFI versions
when core->use_tz and res->cp_size are set, leaving the upper part of
cp_size unreserved allows non-pixel DMA allocations to land in the
TrustZone-protected range and trigger SMMU faults.

Reserve max_t(unsigned long, core->res->cp_size,
VENUS_NP_RESERVE_IOVA_SIZE) unconditionally so all affected HFI 3xx and
HFI 4xx platforms stay protected. Resource tables with cp_size equal to
0 or VENUS_NP_RESERVE_IOVA_SIZE are unchanged.

Tested on Motorola Moto X4 (XT1900-1, SDM630 / Venus 4.4 /
VIDEO.VE.4.4-00060).

Fixes: 953439251b59 ("media: venus: Fix iova allocation from restrict region")
Signed-off-by: Edward Jessen <edwardjessen@gmail.com>
---
 drivers/media/platform/qcom/venus/core.c | 3 ++-
 1 file changed, 2 insertions(+), 1 deletion(-)

diff --git a/drivers/media/platform/qcom/venus/core.c b/drivers/media/platform/qcom/venus/core.c
index ad10d9746d1d..e398fef96ab2 100644
--- a/drivers/media/platform/qcom/venus/core.c
+++ b/drivers/media/platform/qcom/venus/core.c
@@ -473,7 +473,8 @@ static int venus_probe(struct platform_device *pdev)
 	}
 
 	ret = venus_reserve_iova_region(dev, &core->iova_state, VENUS_NP_RESERVE_IOVA_START,
-					VENUS_NP_RESERVE_IOVA_SIZE);
+					max_t(unsigned long, core->res->cp_size,
+					      VENUS_NP_RESERVE_IOVA_SIZE));
 	if (ret)
 		goto err_core_put;
 

-- 
2.53.0

