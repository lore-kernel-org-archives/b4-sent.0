From: Ishu Brar <patches@brar.si>
Date: Fri, 18 Dec 2026 20:36:31 +0530
Subject: [PATCH v3 1/2] dt-bindings: clock: qcom,sm7150-dispcc: Add SM7250
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261218-dispcc-sm7250-v3-1-c0012a85e5d7@brar.si>
References: <20261218-dispcc-sm7250-v3-0-c0012a85e5d7@brar.si>
In-Reply-To: <20261218-dispcc-sm7250-v3-0-c0012a85e5d7@brar.si>
To: Bjorn Andersson <andersson@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Stephen Boyd <sboyd@kernel.org>, Brian Masney <bmasney+clk@redhat.com>, 
 Jerome Brunet <jbrunet+clk@baylibre.com>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: linux-arm-msm@vger.kernel.org, linux-clk@vger.kernel.org, 
 devicetree@vger.kernel.org, linux-kernel@vger.kernel.org, 
 David Wronek <david@mainlining.org>, Jens Reidel <adrian@travitia.xyz>, 
 Taniya Das <taniya.das@oss.qualcomm.com>, Ishu Brar <patches@brar.si>, 
 Danila Tikhonov <danila@mainlining.org>, 
 Krzysztof Kozlowski <krzysztof.kozlowski@oss.qualcomm.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797606404; l=1845;
 i=patches@brar.si; h=from:subject:message-id;
 bh=n4rqzxtxcWsmWXDWCwIHjEQrRYnwrI6GTYOO6uzAK/A=;
 b=oZ1dhxHUd+5cx+qD92ruZvafk68l20/xOkcPFLRJI9hpveXtYkI1iDf3U611ky4wA0dhCfw2G
 3+SQfgDX3fVAdxuuE70i5qg0htPdU2PkxEKJiYaWshVYY93Dp+cFaom
X-Developer-Key: i=patches@brar.si; a=ed25519;
 pk=Ds+E23E3ntzjPzuBDyVRkOouclcNI5k75R+N42yJtCk=
X-Endpoint-Received: by B4 Relay for patches@brar.si/default with auth_id=1189
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add the display clock controller (DISPCC) of the Qualcomm SM7250 SoC
(Snapdragon 765/765G/768G) to the SM7150 schema. It has the same input
clocks, power domain and clock, reset and GDSC indices as SM7150, so
the existing header is reused.

The two are not compatible: SM7250 has a Lucid PLL where SM7150 has a
Fabia PLL, with a different register layout and rate, so it gets its
own compatible.

Reviewed-by: Krzysztof Kozlowski <krzysztof.kozlowski@oss.qualcomm.com>
Signed-off-by: Ishu Brar <patches@brar.si>
---
 Documentation/devicetree/bindings/clock/qcom,sm7150-dispcc.yaml | 9 ++++++---
 1 file changed, 6 insertions(+), 3 deletions(-)

diff --git a/Documentation/devicetree/bindings/clock/qcom,sm7150-dispcc.yaml b/Documentation/devicetree/bindings/clock/qcom,sm7150-dispcc.yaml
index 13ab3359b592..d9dff857cb79 100644
--- a/Documentation/devicetree/bindings/clock/qcom,sm7150-dispcc.yaml
+++ b/Documentation/devicetree/bindings/clock/qcom,sm7150-dispcc.yaml
@@ -4,22 +4,25 @@
 $id: http://devicetree.org/schemas/clock/qcom,sm7150-dispcc.yaml#
 $schema: http://devicetree.org/meta-schemas/core.yaml#
 
-title: Qualcomm Display Clock & Reset Controller for SM7150
+title: Qualcomm Display Clock & Reset Controller for SM7150 and SM7250
 
 maintainers:
   - Danila Tikhonov <danila@jiaxyga.com>
   - David Wronek <david@mainlining.org>
   - Jens Reidel <adrian@travitia.xyz>
+  - Ishu Brar <patches@brar.si>
 
 description: |
   Qualcomm display clock control module provides the clocks, resets and power
-  domains on SM7150.
+  domains on SM7150 and SM7250.
 
   See also: include/dt-bindings/clock/qcom,sm7150-dispcc.h
 
 properties:
   compatible:
-    const: qcom,sm7150-dispcc
+    enum:
+      - qcom,sm7150-dispcc
+      - qcom,sm7250-dispcc
 
   clocks:
     items:

-- 
2.56.1

