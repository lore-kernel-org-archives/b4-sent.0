From: Devon Openheim <devopenm@proton.me>
Date: Mon, 21 Dec 2026 11:34:12 +0100
Subject: [PATCH 1/4] dt-bindings: leds: qcom,spmi-flash-led: Document
 PMI8950 flash LED
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261221-pmi8950-flash-led-v1-1-47b6344ae892@proton.me>
References: <20261221-pmi8950-flash-led-v1-0-47b6344ae892@proton.me>
In-Reply-To: <20261221-pmi8950-flash-led-v1-0-47b6344ae892@proton.me>
To: Lee Jones <lee@kernel.org>, Pavel Machek <pavel@kernel.org>, 
 Griffin Kroah-Hartman <griffin@kroah.com>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Fenglin Wu <quic_fenglinw@quicinc.com>, 
 Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>
Cc: linux-arm-msm@vger.kernel.org, linux-leds@vger.kernel.org, 
 devicetree@vger.kernel.org, Devon Openheim <devopenm@proton.me>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797849251; l=2308;
 i=devopenm@proton.me; s=20261208; h=from:subject:message-id;
 bh=syAjw0q5LPA13wylY8kAennKkech0a+QcYkk4tVKsXQ=;
 b=1vMjNbxk6beiGRJKIG3qq8Md30Ie4SmT3pzYqLePBJx82zIzci3KL7r8+WRF5fWheP5+s1w6e
 z5+PPj8IZ5zDTMo05kEnbVr7txLF0p9toge+UuDl/XYuR5ZjSWlLlhe
X-Developer-Key: i=devopenm@proton.me; a=ed25519;
 pk=5QN9wX/PLHcvwrRZJtOUPxIcu+sgtgwwMGDIbYnlbeM=
X-Endpoint-Received: by B4 Relay for devopenm@proton.me/20261208 with auth_id=1792
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Document the Qualcomm PMI8950 2-channel SPMI flash LED controller
compatible string and allow 12.5 mA step torch current limits in
led-max-microamp to match the PMI8950 hardware resolution.

Signed-off-by: Devon Openheim <devopenm@proton.me>
---
 .../devicetree/bindings/leds/qcom,spmi-flash-led.yaml     | 15 ++++++++++-----
 1 file changed, 10 insertions(+), 5 deletions(-)

diff --git a/Documentation/devicetree/bindings/leds/qcom,spmi-flash-led.yaml b/Documentation/devicetree/bindings/leds/qcom,spmi-flash-led.yaml
index 3bfa24ff5..cff116d17 100644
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
 
@@ -64,6 +66,9 @@ patternProperties:
           - minimum: 10000
             maximum: 1000000
             multipleOf: 10000
+          - minimum: 12500
+            maximum: 400000
+            multipleOf: 12500
 
       flash-max-microamp:
         anyOf:

-- 
2.56.1

