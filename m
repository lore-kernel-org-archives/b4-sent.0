From: Jiang Tianyou <jiangtianyou189@gmail.com>
Date: Sun, 20 Dec 2026 09:05:25 +0000
Subject: [PATCH 1/2] dt-bindings: mfd: samsung,exynos5433-lpass: Describe
 Exynos7420
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261220-mfd-exynos-lpass-exynos7420-v1-1-76a3c0d303cf@gmail.com>
References: <20261220-mfd-exynos-lpass-exynos7420-v1-0-76a3c0d303cf@gmail.com>
In-Reply-To: <20261220-mfd-exynos-lpass-exynos7420-v1-0-76a3c0d303cf@gmail.com>
To: robh@kernel.org, peter.griffin@linaro.org, lee@kernel.org, 
 krzk+dt@kernel.org, s.nawrocki@samsung.com, conor+dt@kernel.org
Cc: mfd@lists.linux.dev, linux-samsung-soc@vger.kernel.org, 
 alim.akhtar@samsung.com, linux-arm-kernel@lists.infradead.org, 
 linux-kernel@vger.kernel.org, devicetree@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797757525; l=2993;
 i=jiangtianyou189@gmail.com; s=default; h=from:subject:message-id;
 bh=1ho6m5Jrkd2cvixH9VE08qVznJmiqSw9beeCzEmDl8U=;
 b=Xpon43ue92dQVM6U7N0mK0XjCZ2VP8Ji9j/SPp8LyI3a92WZFBOcpCNeN84S4aCf2A+XvP5sW
 ZS2MMNpTEFqDQl7DcAxBk8spkGigCwYjuuiMMu6R/HLySZ9jeZg6oIZ
X-Developer-Key: i=jiangtianyou189@gmail.com; a=ed25519;
 pk=4uLehdKTyYvyZDq7e33C2k5cY7Jo95krjI//yU5NOKo=
X-Endpoint-Received: by B4 Relay for jiangtianyou189@gmail.com/default with auth_id=1914
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Exynos7420 has a single LPASS TOP resource. Use the audio DMA and SRAM
bus clocks during reset. Keep the two register ranges and the sfr0_ctrl
clock required on Exynos5433. Child devices describe their own
registers.

Signed-off-by: Jiang Tianyou <jiangtianyou189@gmail.com>
---
 .../bindings/mfd/samsung,exynos5433-lpass.yaml     | 58 +++++++++++++++++++---
 1 file changed, 50 insertions(+), 8 deletions(-)

diff --git a/Documentation/devicetree/bindings/mfd/samsung,exynos5433-lpass.yaml b/Documentation/devicetree/bindings/mfd/samsung,exynos5433-lpass.yaml
index f154103..264391e 100644
--- a/Documentation/devicetree/bindings/mfd/samsung,exynos5433-lpass.yaml
+++ b/Documentation/devicetree/bindings/mfd/samsung,exynos5433-lpass.yaml
@@ -14,3 +14,5 @@ properties:
   compatible:
-    const: samsung,exynos5433-lpass
+    enum:
+      - samsung,exynos5433-lpass
+      - samsung,exynos7420-lpass
 
@@ -20,7 +22,8 @@ properties:
   clocks:
-    maxItems: 1
+    minItems: 1
+    maxItems: 2
 
   clock-names:
-    items:
-      - const: sfr0_ctrl
+    minItems: 1
+    maxItems: 2
 
@@ -32,3 +35,3 @@ properties:
   reg:
-    minItems: 2
+    minItems: 1
     maxItems: 2
@@ -57,2 +60,30 @@ required:
 
+allOf:
+  - if:
+      properties:
+        compatible:
+          contains:
+            const: samsung,exynos5433-lpass
+    then:
+      properties:
+        reg:
+          minItems: 2
+        clocks:
+          maxItems: 1
+        clock-names:
+          items:
+            - const: sfr0_ctrl
+    else:
+      properties:
+        reg:
+          maxItems: 1
+        clocks:
+          items:
+            - description: Audio DMA controller bus clock
+            - description: Audio SRAM controller bus clock
+        clock-names:
+          items:
+            - const: dmac
+            - const: sramc
+
 additionalProperties: false
@@ -67,2 +98,3 @@ examples:
         reg = <0x11400000 0x100>, <0x11500000 0x08>;
+        ranges;
         clocks = <&cmu_aud CLK_PCLK_SFR0_CTRL>;
@@ -72,3 +104,2 @@ examples:
         #size-cells = <1>;
-        ranges;
 
@@ -99,4 +130,4 @@ examples:
             #clock-cells = <1>;
-            pinctrl-names = "default";
             pinctrl-0 = <&i2s0_bus>;
+            pinctrl-names = "default";
             power-domains = <&pd_aud>;
@@ -112,4 +143,4 @@ examples:
             clock-names = "uart", "clk_uart_baud0";
-            pinctrl-names = "default";
             pinctrl-0 = <&uart_aud_bus>;
+            pinctrl-names = "default";
             power-domains = <&pd_aud>;
@@ -117 +148,12 @@ examples:
     };
+
+  - |
+    audio-subsystem@11400000 {
+        compatible = "samsung,exynos7420-lpass";
+        reg = <0x11400000 0x100>;
+        ranges;
+        clocks = <&dmac_clk>, <&sramc_clk>;
+        clock-names = "dmac", "sramc";
+        #address-cells = <1>;
+        #size-cells = <1>;
+    };

-- 
2.56.1

