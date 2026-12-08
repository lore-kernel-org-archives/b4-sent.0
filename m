From: Haipeng Lin <jimmie.lin@gmail.com>
Date: Mon, 07 Dec 2026 20:33:00 -0500
Subject: [PATCH 1/2] dt-bindings: arm: qcom: Document Surface Pro 11 5G
 variants
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261207-sp11-5g-dt-v1-1-d42a76be08b5@gmail.com>
References: <20261207-sp11-5g-dt-v1-0-d42a76be08b5@gmail.com>
In-Reply-To: <20261207-sp11-5g-dt-v1-0-d42a76be08b5@gmail.com>
To: Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: Dale Whinham <daleyo@gmail.com>, linux-arm-msm@vger.kernel.org, 
 devicetree@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Haipeng Lin <jimmie.lin@gmail.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796693601; l=1476;
 i=jimmie.lin@gmail.com; s=20261011; h=from:subject:message-id;
 bh=lE4HqOFtSyBHZYJaSEnafJlUurp3rCmMkG59J26x8NU=;
 b=XQPt/8VlvXFt7/+WLoSTtiEDFdpb79xJX9tR6b/lbJP5gqPajMj/Ya6D+GJoBEyr1Xy/NC60I
 p0VpDfMBBHEAolLYIeA4MBfC1qSLn93S3ENJp7T3kkYpU8ZfeOHh9QN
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

