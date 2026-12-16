From: Lorenzo Golluscio <gollusciolorenzo@gmail.com>
Date: Thu, 17 Dec 2026 00:52:48 +0100
Subject: [PATCH v3 1/2] dt-bindings: arm: qcom: Add OnePlus Pad 3
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261217-arm64-dts-sm8750-oneplus-erhai-v3-1-c98051420bc8@gmail.com>
References: <20261217-arm64-dts-sm8750-oneplus-erhai-v3-0-c98051420bc8@gmail.com>
In-Reply-To: <20261217-arm64-dts-sm8750-oneplus-erhai-v3-0-c98051420bc8@gmail.com>
To: Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: linux-arm-msm@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, 
 Lorenzo Golluscio <gollusciolorenzo@gmail.com>, 
 Krzysztof Kozlowski <krzysztof.kozlowski@oss.qualcomm.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797465167; l=876;
 i=gollusciolorenzo@gmail.com; h=from:subject:message-id;
 bh=3fVCx3t795WobxZ/vQBk6TOhwxf//D1hFfKtHJGwPq0=;
 b=WijU+VTeVgaMJtz5uFTaTEc4eUSMoe49SGD+2FTwOss7PcYbM3EnWAnhBzZh4JmZP46TVQ07k
 OeB77iUZS73C878F7DY07YseOW8Gl5y6zlIbRO2/Ngrxzt3hHfGEwdS
X-Developer-Key: i=gollusciolorenzo@gmail.com; a=ed25519;
 pk=vjvEHm9EM/iCs/65F4jmg3XrFaZZvYGvZQRkjy5izFE=
X-Endpoint-Received: by B4 Relay for gollusciolorenzo@gmail.com/default with auth_id=1767
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Document the compatible string for the OnePlus Pad 3 (codename erhai),
a tablet based on the Qualcomm Snapdragon 8 Elite (SM8750) SoC.

Acked-by: Krzysztof Kozlowski <krzysztof.kozlowski@oss.qualcomm.com>
Signed-off-by: Lorenzo Golluscio <gollusciolorenzo@gmail.com>
---
 Documentation/devicetree/bindings/arm/qcom.yaml | 1 +
 1 file changed, 1 insertion(+)

diff --git a/Documentation/devicetree/bindings/arm/qcom.yaml b/Documentation/devicetree/bindings/arm/qcom.yaml
index d659fb000..6f660a17f 100644
--- a/Documentation/devicetree/bindings/arm/qcom.yaml
+++ b/Documentation/devicetree/bindings/arm/qcom.yaml
@@ -1273,6 +1273,7 @@ properties:
       - items:
           - enum:
               - lenovo,elden
+              - oneplus,erhai
               - qcom,sm8750-mtp
               - qcom,sm8750-qrd
           - const: qcom,sm8750

-- 
2.56.1

