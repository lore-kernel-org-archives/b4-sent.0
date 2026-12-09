From: David Heidelberg <david@ixit.cz>
Date: Wed, 09 Dec 2026 02:15:51 +0100
Subject: [PATCH 02/10] dt-bindings: mfd: qcom,spmi-pmic: Add fuel-gauge
 child node
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261209-qcom-ported-fuel-gauge-v1-2-44e9c345ec53@ixit.cz>
References: <20261209-qcom-ported-fuel-gauge-v1-0-44e9c345ec53@ixit.cz>
In-Reply-To: <20261209-qcom-ported-fuel-gauge-v1-0-44e9c345ec53@ixit.cz>
To: Sebastian Reichel <sre@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Lee Jones <lee@kernel.org>, 
 Stephen Boyd <sboyd@kernel.org>, Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>
Cc: Richard Acayan <mailingradian@gmail.com>, 
 Alexey Minnekhanov <alexeymin@minlexx.ru>, linux-arm-msm@vger.kernel.org, 
 linux-pm@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, mfd@lists.linux.dev, 
 phone-devel@vger.kernel.org, David Heidelberg <david@ixit.cz>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=1273; i=david@ixit.cz;
 h=from:subject:message-id; bh=INVJZ9DUlFiRndW6opRRTiAWvKth9AtsjNGH8YxRiSg=;
 b=owEBbQKS/ZANAwAIAWACP8TTSSByAcsmYgBrGKvRhzxuu6AQquwYmIL8tDWJQqEg3P4h+AP1E
 TfFt1BCvD6JAjMEAAEIAB0WIQTXegnP7twrvVOnBHRgAj/E00kgcgUCaxir0QAKCRBgAj/E00kg
 ciqzEADAf0QLDXJiz8HytJIdYw5FKcGF/L77q7Z2QIjxuptoyG3YYoUIxVY1L3lL0sYHeIbZntU
 oAASNO2QkFDhU/BjH+XvY3+/kr4fNrlsrp5E7g2hNkQnO7mUIfff7FdpL6e6g3UqYxp3lZcwjDD
 5iR05JoUjiGY/0tDVc73VhZRRbr59meyk4Zoh6ZCibI/Q1viD01+7LzDNfSChMP+i63b3u4BcI6
 m+TLpfYSeToJ2ok4vZ6jHxv7iEpG1MJUPEMRxzXj5ZeoGlOuqQx1fVZGTG+Ye2inxqRU2N78ik9
 ZEZTVg0Wb+dN1C025vNQU0uGmvu0rQ31FX31Y7fuk+RmzYboNZFzR6eCfnz82h1goT91hIZeeYm
 JdQg1AswTvVro1Dee/bWT3PXOV+Wf0wqBjg5+r75a0yqYtDOFT1hN+9tJElwgOooUKIWtjuCzme
 YD7DJvL+H0erv//DNJk5G1TZmjPs1tqV6hVv7mlYvCMLflV36l1ZlYio54rLpsg2hekTrq3TaFw
 Gp+G5eco4Sr2rcfFmRY8d+hF6BJiGpSUbFBqY06iqaJmKrSinbvW79zaD5dEsyrWJkJMoMwASiS
 Kj0F4umEwAxghBRJ3v6m32yJnJveFJ2nFQDA4ZtOOzf0r+LNpO/ckKZTErPzE0k8tCzMFKMLKAJ
 C+mQi59e4ClugUQ==
X-Developer-Key: i=david@ixit.cz; a=openpgp;
 fpr=D77A09CFEEDC2BBD53A7047460023FC4D3492072
X-Endpoint-Received: by B4 Relay for david@ixit.cz/default with auth_id=355
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Allow fuel-gauge@<addr> child nodes under Qualcomm SPMI PMICs referencing
the Qualcomm Gen3 fuel gauge schema.

Signed-off-by: David Heidelberg <david@ixit.cz>
---
 Documentation/devicetree/bindings/mfd/qcom,spmi-pmic.yaml | 5 +++++
 1 file changed, 5 insertions(+)

diff --git a/Documentation/devicetree/bindings/mfd/qcom,spmi-pmic.yaml b/Documentation/devicetree/bindings/mfd/qcom,spmi-pmic.yaml
index 7a889d8883835..0b0f19efbedae 100644
--- a/Documentation/devicetree/bindings/mfd/qcom,spmi-pmic.yaml
+++ b/Documentation/devicetree/bindings/mfd/qcom,spmi-pmic.yaml
@@ -160,16 +160,21 @@ patternProperties:
   "^charger@[0-9a-f]+$":
     type: object
     oneOf:
       - $ref: /schemas/power/supply/qcom,pm8916-lbc.yaml#
       - $ref: /schemas/power/supply/qcom,pm8941-charger.yaml#
       - $ref: /schemas/power/supply/qcom,pm8941-coincell.yaml#
       - $ref: /schemas/power/supply/qcom,pmi8998-charger.yaml#
 
+  "^fuel-gauge@[0-9a-f]+$":
+    type: object
+    oneOf:
+      - $ref: /schemas/power/supply/qcom,pmi8998-fg.yaml#
+
   "gpio@[0-9a-f]+$":
     type: object
     $ref: /schemas/pinctrl/qcom,pmic-gpio.yaml#
 
   "^haptics@[0-9a-f]+$":
     type: object
     $ref: /schemas/input/qcom,spmi-haptics.yaml#
 

-- 
2.55.0

