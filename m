From: Lorenzo Golluscio <gollusciolorenzo@gmail.com>
Date: Sun, 13 Dec 2026 23:59:29 +0100
Subject: [PATCH 4/4] media: qcom: iris: Fix DCI-P3 color primaries mapping
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-iris-pm-irq-fixes-v1-4-f056af12509f@gmail.com>
References: <20261213-iris-pm-irq-fixes-v1-0-f056af12509f@gmail.com>
In-Reply-To: <20261213-iris-pm-irq-fixes-v1-0-f056af12509f@gmail.com>
To: Vikash Garodia <vikash.garodia@oss.qualcomm.com>, 
 Dikshita Agarwal <dikshita.agarwal@oss.qualcomm.com>, 
 Abhinav Kumar <abhinav.kumar@linux.dev>, Bryan O'Donoghue <bod@kernel.org>, 
 Mauro Carvalho Chehab <mchehab@kernel.org>
Cc: Konrad Dybcio <konradybcio@kernel.org>, 
 Dmitry Baryshkov <lumag@kernel.org>, Hungyu Lin <dennylin0707@gmail.com>, 
 linux-media@vger.kernel.org, linux-arm-msm@vger.kernel.org, 
 linux-kernel@vger.kernel.org, 
 Lorenzo Golluscio <gollusciolorenzo@gmail.com>, stable@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797202765; l=1251;
 i=gollusciolorenzo@gmail.com; s=default; h=from:subject:message-id;
 bh=wIFVn1jJaUBcCoynLaLBJdRKxnwQu6/bKd9HgzprTrM=;
 b=oKQp4j+d0jt27i4m6/jHbeDh+JY14ZFu7jM7ewB6SZlMJn2Spwq7/JRiTCrUv8n9tJlg9zK9i
 nCtlJR/Q5AxAT35RWPH8bClg15+lWXJrvp/M5ukTYJDxQ4UKXg+smTh
X-Developer-Key: i=gollusciolorenzo@gmail.com; a=ed25519;
 pk=vjvEHm9EM/iCs/65F4jmg3XrFaZZvYGvZQRkjy5izFE=
X-Endpoint-Received: by B4 Relay for gollusciolorenzo@gmail.com/default with auth_id=1767
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

iris_hfi_get_v4l2_color_primaries() maps HFI primary values to V4L2
colorspace constants, but the DCI-P3 branch swapped the case and return
values, matching V4L2_COLORSPACE_DCI_P3 and returning
HFI_PRIMARIES_SMPTE_RP431_2.

Match HFI_PRIMARIES_SMPTE_RP431_2 and return V4L2_COLORSPACE_DCI_P3.

Fixes: 84e17adae3e3 ("media: iris: add support for dynamic resolution change")
Cc: stable@vger.kernel.org
Signed-off-by: Lorenzo Golluscio <gollusciolorenzo@gmail.com>
---
 drivers/media/platform/qcom/iris/iris_hfi_common.c | 4 ++--
 1 file changed, 2 insertions(+), 2 deletions(-)

diff --git a/drivers/media/platform/qcom/iris/iris_hfi_common.c b/drivers/media/platform/qcom/iris/iris_hfi_common.c
index 8c8f5c34a..36a66335c 100644
--- a/drivers/media/platform/qcom/iris/iris_hfi_common.c
+++ b/drivers/media/platform/qcom/iris/iris_hfi_common.c
@@ -27,8 +27,8 @@ u32 iris_hfi_get_v4l2_color_primaries(u32 hfi_primaries)
 		return V4L2_COLORSPACE_SMPTE240M;
 	case HFI_PRIMARIES_BT2020:
 		return V4L2_COLORSPACE_BT2020;
-	case V4L2_COLORSPACE_DCI_P3:
-		return HFI_PRIMARIES_SMPTE_RP431_2;
+	case HFI_PRIMARIES_SMPTE_RP431_2:
+		return V4L2_COLORSPACE_DCI_P3;
 	default:
 		return V4L2_COLORSPACE_DEFAULT;
 	}

-- 
2.56.1

