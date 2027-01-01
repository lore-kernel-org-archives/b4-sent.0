From: Edward Jessen <edwardjessen@gmail.com>
Date: Fri, 01 Jan 2027 13:25:48 -0600
Subject: [PATCH 1/3] media: venus: core: reserve full CP IOVA region on HFI
 3xx
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270101-venus-hfi3xx-v1-1-9d1590128219@gmail.com>
References: <20270101-venus-hfi3xx-v1-0-9d1590128219@gmail.com>
In-Reply-To: <20270101-venus-hfi3xx-v1-0-9d1590128219@gmail.com>
To: Vikash Garodia <vikash.garodia@oss.qualcomm.com>, 
 Dikshita Agarwal <dikshita.agarwal@oss.qualcomm.com>, 
 Bryan O'Donoghue <bod@kernel.org>, 
 Mauro Carvalho Chehab <mchehab@kernel.org>
Cc: linux-media@vger.kernel.org, linux-arm-msm@vger.kernel.org, 
 Edward Jessen <edwardjessen@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798831547; l=1158;
 i=edwardjessen@gmail.com; h=from:subject:message-id;
 bh=x4X1rsESAyBRWoTzQD3bQfbj8bRhRuAZcGgXLcEhgN4=;
 b=3UXLjhxxRJVKS+RogPaxUrCAP9qCZ/coZr5hDlrYsMN7/WgMVqufaJHCdIQYxT/uflsNIg3aM
 If7MMSSDDTOAy23Q7h6UinVDGP+u9wL+8CF9ZHLJzda3UaCBTyi1vhN
X-Developer-Key: i=edwardjessen@gmail.com; a=ed25519;
 pk=i/CaLjB/3M5LmIrYjEEcl4NadtmQXb5CS2fgn8A5PkQ=
X-Endpoint-Received: by B4 Relay for edwardjessen@gmail.com/default with auth_id=2081
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

On HFI 3xx platforms (e.g. SDM630/SDM660), core->res->cp_size can exceed
VENUS_NP_RESERVE_IOVA_SIZE, leaving part of the protected region eligible
for non-pixel IOVA allocations.

Reserve max(core->res->cp_size, VENUS_NP_RESERVE_IOVA_SIZE) on IS_V3()
so non-pixel buffers stay outside the protected IOVA range.

Tested on Motorola Moto X4 (sdm630-motorola-payton, Venus 4.4 /
VIDEO.VE.4.4-00060).

Signed-off-by: Edward Jessen <edwardjessen@gmail.com>
---
 drivers/media/platform/qcom/venus/core.c | 3 +++
 1 file changed, 3 insertions(+)

diff --git a/drivers/media/platform/qcom/venus/core.c b/drivers/media/platform/qcom/venus/core.c
index ad10d9746d1d..f7716ad6eac1 100644
--- a/drivers/media/platform/qcom/venus/core.c
+++ b/drivers/media/platform/qcom/venus/core.c
@@ -473,6 +473,9 @@ static int venus_probe(struct platform_device *pdev)
 	}
 
 	ret = venus_reserve_iova_region(dev, &core->iova_state, VENUS_NP_RESERVE_IOVA_START,
+					IS_V3(core) ?
+					max_t(unsigned long, core->res->cp_size,
+					      VENUS_NP_RESERVE_IOVA_SIZE) :
 					VENUS_NP_RESERVE_IOVA_SIZE);
 	if (ret)
 		goto err_core_put;

-- 
2.53.0

