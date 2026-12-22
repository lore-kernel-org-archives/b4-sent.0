From: Haipeng Lin <jimmie.lin@gmail.com>
Date: Mon, 21 Dec 2026 21:54:44 -0500
Subject: [PATCH v2 1/2] dt-bindings: arm: qcom: Document Surface Pro 11 5G
 variants
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261221-sp11-5g-dt-v2-1-88a5dc3ecf74@gmail.com>
References: <20261221-sp11-5g-dt-v2-0-88a5dc3ecf74@gmail.com>
In-Reply-To: <20261221-sp11-5g-dt-v2-0-88a5dc3ecf74@gmail.com>
To: Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: Dale Whinham <daleyo@gmail.com>, linux-arm-msm@vger.kernel.org, 
 devicetree@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Haipeng Lin <jimmie.lin@gmail.com>, 
 Krzysztof Kozlowski <krzysztof.kozlowski@oss.qualcomm.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797908129; l=1549;
 i=jimmie.lin@gmail.com; s=20261011; h=from:subject:message-id;
 bh=khABAwWLQ3xPGIUT23Sa/d/X8IKuhs3e/JOa4upgKtI=;
 b=zA5XvqATsZFI+NUAz4OWN3jGnsDK840UjabHzQB1/wIQYCu+IlStQLwzK4pXRQCfN60S+R58R
 R4Qesjw9027Di2tNMeoCRXWbPWIwF9BUx5I+6zhAuPCpRbHKbUslLJd
X-Developer-Key: i=jimmie.lin@gmail.com; a=ed25519;
 pk=3KDRF1RQ/9A7ZUVTdRVEZnVrGltdmq1bRocsOYeXezI=
X-Endpoint-Received: by B4 Relay for jimmie.lin@gmail.com/20261011 with auth_id=1164
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Document compatibles for the 5G variants of the Microsoft Surface Pro
11 (LCD X1P-64-100 and OLED X1E-80-100) with a Snapdragon X65 modem on
pcie5.

Use separate compatibles so only the 5G variants enable pcie5 and the
modem power rail.

Signed-off-by: Haipeng Lin <jimmie.lin@gmail.com>
Reviewed-by: Krzysztof Kozlowski <krzysztof.kozlowski@oss.qualcomm.com>
---
 Documentation/devicetree/bindings/arm/qcom.yaml | 13 +++++++++++++
 1 file changed, 13 insertions(+)

diff --git a/Documentation/devicetree/bindings/arm/qcom.yaml b/Documentation/devicetree/bindings/arm/qcom.yaml
index 23d12e07e20f..ed33560a3b0b 100644
--- a/Documentation/devicetree/bindings/arm/qcom.yaml
+++ b/Documentation/devicetree/bindings/arm/qcom.yaml
@@ -1304,6 +1304,13 @@ properties:
           - const: qcom,x1p64100
           - const: qcom,x1e80100
 
+      - items:
+          - const: microsoft,denali-lcd-5g
+          - const: microsoft,denali-lcd
+          - const: microsoft,denali
+          - const: qcom,x1p64100
+          - const: qcom,x1e80100
+
       - items:
           - enum:
               - asus,vivobook-s15
@@ -1347,6 +1354,12 @@ properties:
           - const: microsoft,denali
           - const: qcom,x1e80100
 
+      - items:
+          - const: microsoft,denali-oled-5g
+          - const: microsoft,denali-oled
+          - const: microsoft,denali
+          - const: qcom,x1e80100
+
       - items:
           - const: microsoft,surface-pro-12in
           - const: qcom,x1p42100

-- 
2.56.1

