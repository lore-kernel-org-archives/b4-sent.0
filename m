From: Devon Openheim <devopenm@proton.me>
Date: Sat, 12 Dec 2026 08:06:00 +0100
Subject: [PATCH v2 2/3] remoteproc: qcom_q6v5_pas: Add MSM8937 ADSP
 compatible
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261212-msm8937-adsp-v2-2-ea68e838b441@proton.me>
References: <20261212-msm8937-adsp-v2-0-ea68e838b441@proton.me>
In-Reply-To: <20261212-msm8937-adsp-v2-0-ea68e838b441@proton.me>
To: Bjorn Andersson <andersson@kernel.org>, 
 Mathieu Poirier <mathieu.poirier@linaro.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Konrad Dybcio <konradybcio@kernel.org>, 
 Abel Vesa <abelvesa@kernel.org>, Manivannan Sadhasivam <mani@kernel.org>
Cc: linux-arm-msm@vger.kernel.org, linux-remoteproc@vger.kernel.org, 
 devicetree@vger.kernel.org, Devon Openheim <devopenm@proton.me>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797059158; l=1038;
 i=devopenm@proton.me; s=20261208; h=from:subject:message-id;
 bh=DOUSZ6s3R02WW553YAcOQRcqMLakydtWe2BFQWd1qX8=;
 b=8tNdswB61tKNfPownCtB5M/vWySCOlRC/uLBXYKIHGgBdWvSLqCiw9ZRNaxNb3WWmbTQIweWV
 dKc5mgcs+YFAvTtH6YpiMsv5d2fngOMKisXFzDmiPsVBdOLEIqsL2kL
X-Developer-Key: i=devopenm@proton.me; a=ed25519;
 pk=5QN9wX/PLHcvwrRZJtOUPxIcu+sgtgwwMGDIbYnlbeM=
X-Endpoint-Received: by B4 Relay for devopenm@proton.me/20261208 with auth_id=1792
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add qcom,msm8937-adsp-pil mapping to msm8996_adsp_resource.

Signed-off-by: Devon Openheim <devopenm@proton.me>
---
 drivers/remoteproc/qcom_q6v5_pas.c | 1 +
 1 file changed, 1 insertion(+)

diff --git a/drivers/remoteproc/qcom_q6v5_pas.c b/drivers/remoteproc/qcom_q6v5_pas.c
index e7dfad27e..afd8126f8 100644
--- a/drivers/remoteproc/qcom_q6v5_pas.c
+++ b/drivers/remoteproc/qcom_q6v5_pas.c
@@ -2000,6 +2000,7 @@ static const struct of_device_id qcom_pas_of_match[] = {
 	{ .compatible = "qcom,milos-mpss-pas", .data = &sm8450_mpss_resource },
 	{ .compatible = "qcom,milos-wpss-pas", .data = &sc7280_wpss_resource },
 	{ .compatible = "qcom,msm8226-adsp-pil", .data = &msm8996_adsp_resource },
+	{ .compatible = "qcom,msm8937-adsp-pil", .data = &msm8996_adsp_resource },
 	{ .compatible = "qcom,msm8953-adsp-pil", .data = &msm8996_adsp_resource },
 	{ .compatible = "qcom,msm8974-adsp-pil", .data = &msm8996_adsp_resource },
 	{ .compatible = "qcom,msm8996-adsp-pil", .data = &msm8996_adsp_resource },

-- 
2.56.1

