From: Muzaffer Kadir <muzafferkadir@mainlining.org>
Date: Tue, 22 Dec 2026 11:16:17 +0300
Subject: [PATCH 4/9] media: qcom: camss: Fix data-lane check
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261222-msm8952-camss-support-v1-4-a709c141d393@mainlining.org>
References: <20261222-msm8952-camss-support-v1-0-a709c141d393@mainlining.org>
In-Reply-To: <20261222-msm8952-camss-support-v1-0-a709c141d393@mainlining.org>
To: Loic Poulain <loic.poulain@oss.qualcomm.com>, 
 Robert Foss <rfoss@kernel.org>, Andi Shyti <andi.shyti@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Bryan O'Donoghue <bryan.odonoghue@linaro.org>, 
 Vladimir Zapolskiy <vladimir.zapolskiy@linaro.org>, 
 Mauro Carvalho Chehab <mchehab@kernel.org>, 
 Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Bryan O'Donoghue <bod@kernel.org>
Cc: linux-arm-msm@vger.kernel.org, linux-i2c@vger.kernel.org, 
 phone-devel@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-media@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Muzaffer Kadir <muzafferkadir@mainlining.org>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797927403; l=985;
 i=muzafferkadir@mainlining.org; s=20260816; h=from:subject:message-id;
 bh=/+yPV7JZ04pG3l/MmQQzSt+RendELEkFu7hJ+1MXwdM=;
 b=zAlb96pm6zYBKV8yEZbPjDaOmwtYcEcHd0/n8ArAmxdOOb2R7QAj4jqOlq6N3NsoLYU8rhKEJ
 RG7Z1hWrnKJCaEyp3gBsEt/3jFCDss/Y3PXSU/CjvSzb20P7Ll+nO4X
X-Developer-Key: i=muzafferkadir@mainlining.org; a=ed25519;
 pk=4zkv4suQ3cYcO4Z7CrV8JSSjEGLBGepUtvQCFjgnYIU=
X-Endpoint-Received: by B4 Relay for muzafferkadir@mainlining.org/20260816 with auth_id=954
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Some devices can use lane 4 in data-lanes.

Fixes: ba5752445d3dd69c772560330c812ccb99ad6e18 ("media: qcom: camss: Use data-lanes starting at 1 for new CSIPHY mode")
Signed-off-by: Muzaffer Kadir <muzafferkadir@mainlining.org>
---
 drivers/media/platform/qcom/camss/camss.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/drivers/media/platform/qcom/camss/camss.c b/drivers/media/platform/qcom/camss/camss.c
index 189f4bada15a..17185a0e8467 100644
--- a/drivers/media/platform/qcom/camss/camss.c
+++ b/drivers/media/platform/qcom/camss/camss.c
@@ -5290,7 +5290,7 @@ static int camss_parse_endpoint_node(struct device *dev,
 	for (i = 0; i < lncfg->num_data; i++) {
 		u8 lane = mipi_csi2->data_lanes[i];
 
-		if (lane < lane_base || lane - lane_base >= MSM_CSIPHY_MAX_DATA_LANE) {
+		if (lane < lane_base || lane - lane_base > MSM_CSIPHY_MAX_DATA_LANE) {
 			dev_err(dev, "invalid data-lane %u\n", lane);
 			return -EINVAL;
 		}

-- 
2.56.1

