From: David Heidelberg <david@ixit.cz>
Date: Mon, 30 Nov 2026 01:13:49 +0100
Subject: [PATCH v8 2/9] dt-bindings: mfd: qcom,spmi-pmic: Allow the PMI8998
 haptics child node
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261130-qcom-pmi8998-haptics-v8-2-a64ecd72d3bb@ixit.cz>
References: <20261130-qcom-pmi8998-haptics-v8-0-a64ecd72d3bb@ixit.cz>
In-Reply-To: <20261130-qcom-pmi8998-haptics-v8-0-a64ecd72d3bb@ixit.cz>
To: Dmitry Torokhov <dmitry.torokhov@gmail.com>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Lee Jones <lee@kernel.org>, 
 Stephen Boyd <sboyd@kernel.org>, Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 David Heidelberg <david@ixit.cz>
Cc: David Collins <david.collins@oss.qualcomm.com>, 
 Subbaraman Narayanamurthy <subbaraman.narayanamurthy@oss.qualcomm.com>, 
 Kamal Wadhwa <kamal.wadhwa@oss.qualcomm.com>, 
 Fenglin Wu <fenglin.wu@oss.qualcomm.com>, 
 Casey Connolly <casey@connolly.tech>, linux-arm-msm@vger.kernel.org, 
 linux-input@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, mfd@lists.linux.dev, 
 phone-devel@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=1348; i=david@ixit.cz;
 h=from:subject:message-id; bh=iHpDHn7lPwampnx4gsZVhykCCDefIKrxqc/WqJwAP6M=;
 b=owEBbQKS/ZANAwAIAWACP8TTSSByAcsmYgBrDL/FvbfO41rH/dmsLzX933Ky3OwFqi5haTOJB
 5unpaphvg+JAjMEAAEIAB0WIQTXegnP7twrvVOnBHRgAj/E00kgcgUCawy/xQAKCRBgAj/E00kg
 cpTiD/0dr2YKcrfXioP8i8ozojsQcDJjRxW0LBNzFMaMdR/8crg7B14AZjybyoBisFs3ZsfHo7m
 8jujIJOccVNqg/VK/3yw7qkcl6/9XggjVSE3JE2GJ6d4l/0N3SaV2rMAc28QyQ9i95Ktnu//USP
 EhOAAtA4h0aPdacphte+p6hLs3WVoVrY6jg+pxxFqwaubPL6kVsFC9H1EP98PEDuGFEg+vgrorM
 XlWKGj47H1HT3GrPoaV7bzdrhQN1GZzjnEl0N5aUBC8lzdaHyQLZlrxS39MNUvFSR6x0EbP/3O/
 zwZMISma+ZWl0H8J1/vyw7izQ2VWlc3Bgw5RfD3G/d7lGCZGX3Eus/CgqajymjoLlQIfzhqt3s9
 lba7q/uZDuMDFsWVkNNFqLnbQuO0QmSJU7StOg8bY4950t3YXxfUxpq/J3g05GvmT8vPdC22mAk
 O6bt3rUErBqL5V0jaIpTGdeuh97VyUnto5z3Y+zOZK9rDiTGDeX7mG68RgB3FxFFQOvCN6GlHYX
 uZSi+lhW0zrCfQlf36GSpenv7xHD1wS0QWHtF5yGbemOmHuhoc+12tUWZSAgLY+RuvKY7YBRdxC
 TRXvczUt+x6ofib+aaZIjJaAgIOnRlaIZN1xrLE80dQUjcej9GqzdkqVVZV7mNR83f9mW4zQ1/N
 OCVTTKIEvkKjrsQ==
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

