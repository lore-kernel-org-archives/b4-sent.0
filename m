From: Devon Openheim <devopenm@proton.me>
Date: Tue, 22 Dec 2026 14:54:54 +0100
Subject: [PATCH v3 1/4] dt-bindings: leds: qcom,spmi-flash-led: Document
 PMI8950 flash LED
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261222-pmi8950-flash-led-v3-1-c7502f8772c5@proton.me>
References: <20261222-pmi8950-flash-led-v3-0-c7502f8772c5@proton.me>
In-Reply-To: <20261222-pmi8950-flash-led-v3-0-c7502f8772c5@proton.me>
To: Lee Jones <lee@kernel.org>, Pavel Machek <pavel@kernel.org>, 
 Griffin Kroah-Hartman <griffin@kroah.com>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Fenglin Wu <quic_fenglinw@quicinc.com>, 
 Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>
Cc: linux-arm-msm@vger.kernel.org, linux-leds@vger.kernel.org, 
 devicetree@vger.kernel.org, Devon Openheim <devopenm@proton.me>, 
 Krzysztof Kozlowski <krzysztof.kozlowski@oss.qualcomm.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797947713; l=4547;
 i=devopenm@proton.me; s=20261208; h=from:subject:message-id;
 bh=KBtxrKrpJxErypxGS369R6VQwDNqY+YaeBqIMrWL1UY=;
 b=j7wKSJFfOvLPW+SzfsIuz+PHKEuo+9zyJuEmYwMZRea94PspPUfYOFBjCavRlGFF55zZEjJk5
 PLWSAzvuOhJBLJlvOOgjFT8MjbnXsQLxubBYJ6K5uZ6Tnh6+q83kkhs
X-Developer-Key: i=devopenm@proton.me; a=ed25519;
 pk=5QN9wX/PLHcvwrRZJtOUPxIcu+sgtgwwMGDIbYnlbeM=
X-Endpoint-Received: by B4 Relay for devopenm@proton.me/20261208 with auth_id=1792
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Document the Qualcomm PMI8950 2-channel SPMI flash LED controller
compatible string and scope its channel count, led-2/led-3 restriction,
and 12.5 mA step current limits (torch up to 200 mA/ch, flash up to
1 A/ch) in an allOf if/then/else block so existing 3- and 4-channel
controllers retain their original constraints.

Reviewed-by: Krzysztof Kozlowski <krzysztof.kozlowski@oss.qualcomm.com>
Signed-off-by: Devon Openheim <devopenm@proton.me>
---
 .../bindings/leds/qcom,spmi-flash-led.yaml         | 83 ++++++++++++++++------
 1 file changed, 61 insertions(+), 22 deletions(-)

diff --git a/Documentation/devicetree/bindings/leds/qcom,spmi-flash-led.yaml b/Documentation/devicetree/bindings/leds/qcom,spmi-flash-led.yaml
index 3bfa24ff5..89ea5b0d5 100644
--- a/Documentation/devicetree/bindings/leds/qcom,spmi-flash-led.yaml
+++ b/Documentation/devicetree/bindings/leds/qcom,spmi-flash-led.yaml
@@ -12,11 +12,12 @@ maintainers:
 description: |
   Flash LED controller is present inside some Qualcomm Technologies, Inc. PMICs.
   The flash LED module can have different number of LED channels supported
-  e.g. 3 or 4. There are some different registers between them but they can
-  both support maximum current up to 1.5 A per channel and they can also support
-  ganging 2 channels together to supply maximum current up to 2 A. The current
-  will be split symmetrically on each channel and they will be enabled and
-  disabled at the same time.
+  e.g. 2, 3 or 4. There are some different registers between them. The 3- and
+  4-channel modules support maximum current up to 1.5 A per channel and can
+  gang 2 channels together to supply up to 2 A. The 2-channel PMI8950 module
+  supports up to 1 A flash current and 200 mA torch current per channel in
+  12.5 mA steps. When 2 channels are ganged, the current is split symmetrically
+  on each channel and they are enabled and disabled at the same time.
 
 properties:
   compatible:
@@ -30,6 +31,7 @@ properties:
           - qcom,pm8350c-flash-led
           - qcom,pm8550-flash-led
           - qcom,pmh0101-flash-led
+          - qcom,pmi8950-flash-led
           - qcom,pmi8998-flash-led
       - const: qcom,spmi-flash-led
 
@@ -56,23 +58,9 @@ patternProperties:
             items:
               enum: [1, 2, 3, 4]
 
-      led-max-microamp:
-        anyOf:
-          - minimum: 5000
-            maximum: 500000
-            multipleOf: 5000
-          - minimum: 10000
-            maximum: 1000000
-            multipleOf: 10000
-
-      flash-max-microamp:
-        anyOf:
-          - minimum: 12500
-            maximum: 1500000
-            multipleOf: 12500
-          - minimum: 25000
-            maximum: 2000000
-            multipleOf: 25000
+      led-max-microamp: true
+
+      flash-max-microamp: true
 
       flash-max-timeout-us:
         minimum: 10000
@@ -87,6 +75,57 @@ required:
   - compatible
   - reg
 
+allOf:
+  - if:
+      properties:
+        compatible:
+          contains:
+            const: qcom,pmi8950-flash-led
+    then:
+      patternProperties:
+        "^led-[0-1]$":
+          properties:
+            led-sources:
+              items:
+                enum: [1, 2]
+            led-max-microamp:
+              anyOf:
+                - minimum: 12500
+                  maximum: 200000
+                  multipleOf: 12500
+                - minimum: 25000
+                  maximum: 400000
+                  multipleOf: 25000
+            flash-max-microamp:
+              anyOf:
+                - minimum: 12500
+                  maximum: 1000000
+                  multipleOf: 12500
+                - minimum: 25000
+                  maximum: 2000000
+                  multipleOf: 25000
+        "^led-[2-3]$": false
+    else:
+      patternProperties:
+        "^led-[0-3]$":
+          properties:
+            led-max-microamp:
+              anyOf:
+                - minimum: 5000
+                  maximum: 500000
+                  multipleOf: 5000
+                - minimum: 10000
+                  maximum: 1000000
+                  multipleOf: 10000
+            flash-max-microamp:
+              anyOf:
+                - minimum: 12500
+                  maximum: 1500000
+                  multipleOf: 12500
+                - minimum: 25000
+                  maximum: 2000000
+                  multipleOf: 25000
+
 additionalProperties: false
 
 examples:

-- 
2.56.1

