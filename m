From: Jiang Tianyou <jiangtianyou189@gmail.com>
Date: Sat, 26 Dec 2026 11:49:52 +0000
Subject: [PATCH v2 1/2] dt-bindings: mfd: samsung,exynos5433-lpass:
 Describe Exynos7420
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261226-mfd-exynos-lpass-exynos7420-v2-1-88eb74fe39b1@gmail.com>
References: <20261226-mfd-exynos-lpass-exynos7420-v2-0-88eb74fe39b1@gmail.com>
In-Reply-To: <20261226-mfd-exynos-lpass-exynos7420-v2-0-88eb74fe39b1@gmail.com>
To: peter.griffin@linaro.org, s.nawrocki@samsung.com, conor+dt@kernel.org, 
 robh@kernel.org, lee@kernel.org, krzk+dt@kernel.org
Cc: devicetree@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 alim.akhtar@samsung.com, linux-samsung-soc@vger.kernel.org, 
 linux-kernel@vger.kernel.org, mfd@lists.linux.dev
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798285791; l=4815;
 i=jiangtianyou189@gmail.com; s=default; h=from:subject:message-id;
 bh=YrV661nVPryTSwma1n5n9SsDWG5Mesd89TCyjs1zJiM=;
 b=Q/38HGuTsn+hnJXzIV+GLdGgbOEEJXyFgizkQ91YPh/uernucNNW23YOTscqAQ67zaB6BpuWi
 vnmISE/VF9aAFg+kiVYgOSJ0Rq++I6TyHYU5kpdyTFPmrCW/5d5uLFl
X-Developer-Key: i=jiangtianyou189@gmail.com; a=ed25519;
 pk=4uLehdKTyYvyZDq7e33C2k5cY7Jo95krjI//yU5NOKo=
X-Endpoint-Received: by B4 Relay for jiangtianyou189@gmail.com/default with auth_id=1914
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add samsung,exynos7420-lpass alongside samsung,exynos5433-lpass.
Exynos7420 (hardware VERSION register 0x00370100 observed on silicon;
Samsung's universal7420 driver maps the compatible to LPASS_VER_370210
without reading a version register) retains both the LPASS TOP
(0x11400000) and LPASS-s (0x11500000) register ranges, matching
exynos7420.dtsi and sound/soc/samsung/lpass.c.

Keep the existing Exynos5433 sfr0_ctrl clock and example untouched.
Unlike Exynos5433's CLK_PCLK_SFR0_CTRL, Exynos7420 CMU_AUD does not
register a pclk_sfr0 gate (drivers/clk/samsung/clk-exynos7420.c:80,
3320-3332 declares the enum entry without a gate). For Exynos7420,
describe the sramc clock and the reset-only dmac clock (briefly
enabled around the DMA software reset pulse so ADMA can clock-gate
independently afterward) and provide a full example with power-domains
and child nodes. The example uses literal clock IDs corresponding to
ACLK_ADMA (5), ACLK_SRAMC (8), PCLK_I2S (3), SCLK_I2S (1),
PCLK_UART (6) and SCLK_UART (7) from the Exynos7 clock series so it
validates standalone.

Signed-off-by: Jiang Tianyou <jiangtianyou189@gmail.com>
---
 .../bindings/mfd/samsung,exynos5433-lpass.yaml     | 93 +++++++++++++++++++++-
 1 file changed, 89 insertions(+), 4 deletions(-)

diff --git a/Documentation/devicetree/bindings/mfd/samsung,exynos5433-lpass.yaml b/Documentation/devicetree/bindings/mfd/samsung,exynos5433-lpass.yaml
index f154103..6aa6a76 100644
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
 
@@ -57,2 +60,31 @@ required:
 
+allOf:
+  - if:
+      properties:
+        compatible:
+          contains:
+            const: samsung,exynos5433-lpass
+    then:
+      properties:
+        clocks:
+          maxItems: 1
+        clock-names:
+          items:
+            - const: sfr0_ctrl
+  - if:
+      properties:
+        compatible:
+          contains:
+            const: samsung,exynos7420-lpass
+    then:
+      properties:
+        clocks:
+          items:
+            - description: Audio DMA controller bus clock (used around DMA reset)
+            - description: Audio SRAM controller bus clock
+        clock-names:
+          items:
+            - const: dmac
+            - const: sramc
+
 additionalProperties: false
@@ -117 +149,54 @@ examples:
     };
+
+  - |
+    #include <dt-bindings/interrupt-controller/arm-gic.h>
+
+    audio-subsystem@11400000 {
+        compatible = "samsung,exynos7420-lpass";
+        reg = <0x11400000 0x100>, <0x11500000 0x100>;
+        ranges;
+        /* ACLK_ADMA (5), ACLK_SRAMC (8) from exynos7-clk.h */
+        clocks = <&clock_aud 5>,
+                 <&clock_aud 8>;
+        clock-names = "dmac", "sramc";
+        power-domains = <&pd_aud>;
+        #address-cells = <1>;
+        #size-cells = <1>;
+
+        adma: dma-controller@11420000 {
+            compatible = "arm,pl330", "arm,primecell";
+            reg = <0x11420000 0x1000>;
+            interrupts = <GIC_SPI 69 IRQ_TYPE_LEVEL_HIGH>;
+            clocks = <&clock_aud 5>; /* ACLK_ADMA */
+            clock-names = "apb_pclk";
+            power-domains = <&pd_aud>;
+            #dma-cells = <1>;
+        };
+
+        i2s@11440000 {
+            compatible = "samsung,exynos7-i2s";
+            reg = <0x11440000 0x100>;
+            interrupts = <GIC_SPI 70 IRQ_TYPE_LEVEL_HIGH>;
+            dmas = <&adma 0>, <&adma 2>;
+            dma-names = "tx", "rx";
+            /* PCLK_I2S (3), SCLK_I2S (1) from exynos7-clk.h */
+            clocks = <&clock_aud 3>,
+                     <&clock_aud 3>,
+                     <&clock_aud 1>;
+            clock-names = "iis", "i2s_opclk0", "i2s_opclk1";
+            power-domains = <&pd_aud>;
+            #clock-cells = <1>;
+            #sound-dai-cells = <1>;
+        };
+
+        serial@11460000 {
+            compatible = "samsung,exynos7-uart", "samsung,exynos4210-uart";
+            reg = <0x11460000 0x100>;
+            interrupts = <GIC_SPI 91 IRQ_TYPE_LEVEL_HIGH>;
+            /* PCLK_UART (6), SCLK_UART (7) from exynos7-clk.h */
+            clocks = <&clock_aud 6>,
+                     <&clock_aud 7>;
+            clock-names = "uart", "clk_uart_baud0";
+            power-domains = <&pd_aud>;
+        };
+    };

-- 
2.98.0

