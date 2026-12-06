From: Lorenzo Golluscio <gollusciolorenzo@gmail.com>
Date: Sun, 06 Dec 2026 20:34:18 +0100
Subject: [PATCH 1/2] dt-bindings: arm: qcom: Add OnePlus Pad 3
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261206-arm64-dts-sm8750-oneplus-erhai-v1-1-52f223793285@gmail.com>
References: <20261206-arm64-dts-sm8750-oneplus-erhai-v1-0-52f223793285@gmail.com>
In-Reply-To: <20261206-arm64-dts-sm8750-oneplus-erhai-v1-0-52f223793285@gmail.com>
To: Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: linux-arm-msm@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, 
 Lorenzo Golluscio <gollusciolorenzo@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796585663; l=778;
 i=gollusciolorenzo@gmail.com; s=default; h=from:subject:message-id;
 bh=jDw2NlIiSaPmulgRjW+FQtaCLuxlKuHhv22iMapbKl8=;
 b=v/nud/0iw3qbHUTCMJuFBC4zt/J8QYceO3PTBNcKGhprBaLdt7Ll4z5rvcn+mRwSPndKO/2rl
 wbihzTJIjBYBJtIY71O4Qb1RykKFpawnQbPCRx6aN3Yi1KOdlROLhrd
X-Developer-Key: i=gollusciolorenzo@gmail.com; a=ed25519;
 pk=vjvEHm9EM/iCs/65F4jmg3XrFaZZvYGvZQRkjy5izFE=
X-Endpoint-Received: by B4 Relay for gollusciolorenzo@gmail.com/default with auth_id=1767
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Document the compatible string for the OnePlus Pad 3 (codename erhai),
a tablet based on the Qualcomm Snapdragon 8 Elite (SM8750) SoC.

Signed-off-by: Lorenzo Golluscio <gollusciolorenzo@gmail.com>
---
 Documentation/devicetree/bindings/arm/qcom.yaml | 1 +
 1 file changed, 1 insertion(+)

diff --git a/Documentation/devicetree/bindings/arm/qcom.yaml b/Documentation/devicetree/bindings/arm/qcom.yaml
index badf99e92..4aaffa765 100644
--- a/Documentation/devicetree/bindings/arm/qcom.yaml
+++ b/Documentation/devicetree/bindings/arm/qcom.yaml
@@ -1270,6 +1270,7 @@ properties:
 
       - items:
           - enum:
+              - oneplus,erhai
               - qcom,sm8750-mtp
               - qcom,sm8750-qrd
           - const: qcom,sm8750

-- 
2.56.1

