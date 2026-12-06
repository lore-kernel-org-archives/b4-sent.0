From: David Heidelberg <david@ixit.cz>
Date: Mon, 07 Dec 2026 00:12:53 +0100
Subject: [PATCH v9 02/10] dt-bindings: mfd: qcom,spmi-pmic: Allow the
 PMI8998 haptics child node
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261207-qcom-pmi8998-haptics-v9-2-96f5d7ab4ee9@ixit.cz>
References: <20261207-qcom-pmi8998-haptics-v9-0-96f5d7ab4ee9@ixit.cz>
In-Reply-To: <20261207-qcom-pmi8998-haptics-v9-0-96f5d7ab4ee9@ixit.cz>
To: Dmitry Torokhov <dmitry.torokhov@gmail.com>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Lee Jones <lee@kernel.org>, 
 Stephen Boyd <sboyd@kernel.org>, Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 David Heidelberg <david@ixit.cz>
Cc: Subbaraman Narayanamurthy <subbaraman.narayanamurthy@oss.qualcomm.com>, 
 Kamal Wadhwa <kamal.wadhwa@oss.qualcomm.com>, 
 Fenglin Wu <fenglin.wu@oss.qualcomm.com>, 
 Casey Connolly <casey@connolly.tech>, linux-arm-msm@vger.kernel.org, 
 linux-input@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, mfd@lists.linux.dev, 
 phone-devel@vger.kernel.org, Andrey Derkach <gabin278@gmail.com>, 
 Alexey Minnekhanov <alexeymin@minlexx.ru>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=1348; i=david@ixit.cz;
 h=from:subject:message-id; bh=iHpDHn7lPwampnx4gsZVhykCCDefIKrxqc/WqJwAP6M=;
 b=owEBbQKS/ZANAwAIAWACP8TTSSByAcsmYgBrFev2Mb0m2fTWetyBlws5Yvewv3FiKPP+0upLH
 NwoiPiqOdOJAjMEAAEIAB0WIQTXegnP7twrvVOnBHRgAj/E00kgcgUCaxXr9gAKCRBgAj/E00kg
 cnBED/9+XpvEi87kpkserGPXpMkYHvlRNif3DYq68+YYX24CS8ib30GYHpNQjKKPLHjQzFJ7VRd
 8aUyKPxZhmKvQioxPYyHyJhAhKjpQun68gQ3sAkvIDPft0Dcl0kp6tryFWi04pXu/wFPMvEcFe7
 PdPEzCmuGYh87LEj+9i+fLOerGHyMmPKlHbeGYKfXq09gryLQ7orR06/4MViKltFNQd9wqTVmuc
 LDQpI/ejmXYP/8b/sK4sh9usjDvWIgJNIwJF9usY0Y/QB6woqebO+LhEYIYrCoNrQVhnVLo81/5
 kfHOFxo5MX8fLUmzb1I+OeTdypGbkscQfoPMbmrqABb3U56J7o84hHhwP0prhO7vEqyIs5GoA5V
 p6rTwa+uT4snL2ijcvVJfsZUCS9+gXBCK3tQuleiv31VTiwSsNG7LG8EH9VzDYCMz6x+6a6aEIl
 kXlsSY0UbyJ6iS62cfChRjZa1Ia47a2jm24sRc9r82vzQ7cKuUq2lQijPf3ILswqhRreLVE1yik
 wnEOPJcjY/0ZmPSIg+N5d287HBPzTp2mgJu0YAzxyLStxXrHNgCtZ4xNMlt/RK716U5JwBlFYMt
 K6I/svB7VpU3zLAgpRwJTtyZJg+NXPvMPYqBxL2vDfiVwbi2XDdZsZx83D9mgfuysC3wMIHeIRz
 qXsXhyTQD52ZU9w==
X-Developer-Key: i=david@ixit.cz; a=openpgp;
 fpr=D77A09CFEEDC2BBD53A7047460023FC4D3492072
X-Endpoint-Received: by B4 Relay for david@ixit.cz/default with auth_id=355
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The haptics child node currently validates only against the
qcom,spmi-haptics schema. Let it also match qcom,pmi8998-haptics.yaml,
which describes the older haptics module in PMI8998 with a different
register layout.

Signed-off-by: David Heidelberg <david@ixit.cz>
---
 Documentation/devicetree/bindings/mfd/qcom,spmi-pmic.yaml | 4 +++-
 1 file changed, 3 insertions(+), 1 deletion(-)

diff --git a/Documentation/devicetree/bindings/mfd/qcom,spmi-pmic.yaml b/Documentation/devicetree/bindings/mfd/qcom,spmi-pmic.yaml
index 7a889d8883835..3ed0e69e43ad2 100644
--- a/Documentation/devicetree/bindings/mfd/qcom,spmi-pmic.yaml
+++ b/Documentation/devicetree/bindings/mfd/qcom,spmi-pmic.yaml
@@ -166,17 +166,19 @@ patternProperties:
       - $ref: /schemas/power/supply/qcom,pmi8998-charger.yaml#
 
   "gpio@[0-9a-f]+$":
     type: object
     $ref: /schemas/pinctrl/qcom,pmic-gpio.yaml#
 
   "^haptics@[0-9a-f]+$":
     type: object
-    $ref: /schemas/input/qcom,spmi-haptics.yaml#
+    oneOf:
+      - $ref: /schemas/input/qcom,pmi8998-haptics.yaml#
+      - $ref: /schemas/input/qcom,spmi-haptics.yaml#
 
   "^led-controller@[0-9a-f]+$":
     type: object
     $ref: /schemas/leds/qcom,spmi-flash-led.yaml#
 
   "^nvram@[0-9a-f]+$":
     type: object
     $ref: /schemas/nvmem/qcom,spmi-sdam.yaml#

-- 
2.55.0

