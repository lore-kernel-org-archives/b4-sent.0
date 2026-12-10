From: Devon Openheim <devopenm@proton.me>
Date: Thu, 10 Dec 2026 03:53:07 +0100
Subject: [PATCH 1/2] dt-bindings: arm: qcom: Document Motorola Moto G5S
 (montana)
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261210-b4-montana-dts-v1-1-8a6069e1070b@proton.me>
References: <20261210-b4-montana-dts-v1-0-8a6069e1070b@proton.me>
In-Reply-To: <20261210-b4-montana-dts-v1-0-8a6069e1070b@proton.me>
To: Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: Abel Vesa <abelvesa@kernel.org>, linux-arm-msm@vger.kernel.org, 
 devicetree@vger.kernel.org, Devon Openheim <devopenm@proton.me>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796871186; l=688;
 i=devopenm@proton.me; s=20261208; h=from:subject:message-id;
 bh=yaYJ5OMhus9ccgUpwBlSzzDjKa445d+0XU07jogVWm8=;
 b=WvxgQqwnWqqZ4LCuG27IKuK6ClsyDtE2s6Bw3jNuGnFFdCzBr2y71hkoOq/R/AXMn/LKHoBQI
 652D02LlPelB790GPSNAhvg5ahEVLrsbO+yJ0LV7AR3ds5ueKZg3mqq
X-Developer-Key: i=devopenm@proton.me; a=ed25519;
 pk=5QN9wX/PLHcvwrRZJtOUPxIcu+sgtgwwMGDIbYnlbeM=
X-Endpoint-Received: by B4 Relay for devopenm@proton.me/20261208 with auth_id=1792
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add the motorola,montana compatible for the Motorola Moto G5S,
based on the MSM8937 SoC.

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

