From: Robert Ijtsma <robertijtsma@gmail.com>
Date: Mon, 07 Dec 2026 14:18:30 +0100
Subject: [PATCH v2 1/2] dt-bindings: i2c: qcom-cci: document
 qcom,sc8180x-cci
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261207-sc8180x-cci-v2-1-8f9cb9e33cba@gmail.com>
References: <20261207-sc8180x-cci-v2-0-8f9cb9e33cba@gmail.com>
In-Reply-To: <20261207-sc8180x-cci-v2-0-8f9cb9e33cba@gmail.com>
To: Loic Poulain <loic.poulain@oss.qualcomm.com>, 
 Robert Foss <rfoss@kernel.org>, Andi Shyti <andi.shyti@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>
Cc: Abel Vesa <abelvesa@kernel.org>, 
 Wolfram Sang <wsa+renesas@sang-engineering.com>, 
 Vladimir Zapolskiy <vladimir.zapolskiy@linaro.org>, 
 linux-i2c@vger.kernel.org, linux-arm-msm@vger.kernel.org, 
 devicetree@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Robert Ijtsma <robertijtsma@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796649510; l=1386;
 i=robertijtsma@gmail.com; s=20261122; h=from:subject:message-id;
 bh=l3Hlfzzreha7d0Mcvg9ajShI4aSX6Nj80Qkq48iAAuk=;
 b=5x/utVVneuMf2s9JQqtFI+IcUNcOf7H6HlFwzwHqRNprrMB8/g6FB5p91VI3K9/pQRIP0BR+W
 qec6RA1JJyGAmSV8kJF25yj9zjHeQffptyU9lQt2MltnwcCnSQ/TqII
X-Developer-Key: i=robertijtsma@gmail.com; a=ed25519;
 pk=qiDyKVqFicxFIR5sB5m+p9SWPKL2/+mMoiQnUx0C9P0=
X-Endpoint-Received: by B4 Relay for robertijtsma@gmail.com/20261122 with auth_id=1604
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Document the Qualcomm SC8180X Camera Control Interface (CCI) v2
compatible with qcom,msm8996-cci as fallback.

Like SM6150 and SM8550, camcc-sc8180x wires the internal RCG parents of
the CPAS AHB and CCI branch clocks in the clock controller driver, so
the node consumes the three leaf clocks (camnoc_axi, cpas_ahb, and cci).

Reviewed-by: Vladimir Zapolskiy <vladimir.zapolskiy@linaro.org>
Signed-off-by: Robert Ijtsma <robertijtsma@gmail.com>
---
 Documentation/devicetree/bindings/i2c/qcom,i2c-cci.yaml | 2 ++
 1 file changed, 2 insertions(+)

diff --git a/Documentation/devicetree/bindings/i2c/qcom,i2c-cci.yaml b/Documentation/devicetree/bindings/i2c/qcom,i2c-cci.yaml
index 1e8def25ec0e..f43623895dfa 100644
--- a/Documentation/devicetree/bindings/i2c/qcom,i2c-cci.yaml
+++ b/Documentation/devicetree/bindings/i2c/qcom,i2c-cci.yaml
@@ -33,6 +33,7 @@ properties:
               - qcom,qcs8300-cci
               - qcom,sa8775p-cci
               - qcom,sc7280-cci
+              - qcom,sc8180x-cci
               - qcom,sc8280xp-cci
               - qcom,sdm670-cci
               - qcom,sdm845-cci
@@ -257,6 +258,7 @@ allOf:
           contains:
             enum:
               - qcom,sa8775p-cci
+              - qcom,sc8180x-cci
               - qcom,sm6150-cci
               - qcom,sm8550-cci
               - qcom,sm8650-cci

-- 
2.56.1

