From: Devon Openheim <devopenm@proton.me>
Date: Wed, 16 Dec 2026 14:31:26 +0100
Subject: [PATCH v4 1/3] dt-bindings: arm: qcom: Document Motorola Moto G5S
 (montana)
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261216-b4-montana-dts-v4-1-b2dfef9bcbf0@proton.me>
References: <20261216-b4-montana-dts-v4-0-b2dfef9bcbf0@proton.me>
In-Reply-To: <20261216-b4-montana-dts-v4-0-b2dfef9bcbf0@proton.me>
To: Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: Abel Vesa <abelvesa@kernel.org>, linux-arm-msm@vger.kernel.org, 
 devicetree@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Devon Openheim <devopenm@proton.me>, 
 Krzysztof Kozlowski <krzysztof.kozlowski@oss.qualcomm.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797427894; l=758;
 i=devopenm@proton.me; s=20261208; h=from:subject:message-id;
 bh=wCq240mwQwkAwXwfZIz6h5sEGgCnsexTCldr1p2FWCk=;
 b=18w39ihttJM+EMJplHsTDQxvJMGW30AqzIZaSuYPFDW461Gw4b2taTFYr921Sx5rBaC7a2piU
 iorbOMzTxTyDI6S/y6t38mm2za1eR7Hd4zgN7UpIMXk3SC4PaAKoi+V
X-Developer-Key: i=devopenm@proton.me; a=ed25519;
 pk=5QN9wX/PLHcvwrRZJtOUPxIcu+sgtgwwMGDIbYnlbeM=
X-Endpoint-Received: by B4 Relay for devopenm@proton.me/20261208 with auth_id=1792
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add the motorola,montana compatible for the Motorola Moto G5S,
based on the MSM8937 SoC.

Acked-by: Krzysztof Kozlowski <krzysztof.kozlowski@oss.qualcomm.com>
Signed-off-by: Devon Openheim <devopenm@proton.me>
---
 Documentation/devicetree/bindings/arm/qcom.yaml | 1 +
 1 file changed, 1 insertion(+)

diff --git a/Documentation/devicetree/bindings/arm/qcom.yaml b/Documentation/devicetree/bindings/arm/qcom.yaml
index 121ca557c..d4d56e5a3 100644
--- a/Documentation/devicetree/bindings/arm/qcom.yaml
+++ b/Documentation/devicetree/bindings/arm/qcom.yaml
@@ -295,6 +295,7 @@ properties:
 
       - items:
           - enum:
+              - motorola,montana
               - xiaomi,land
           - const: qcom,msm8937
 

-- 
2.56.1

