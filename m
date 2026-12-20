From: Jiang Tianyou <jiangtianyou189@gmail.com>
Date: Sun, 20 Dec 2026 14:54:41 +0000
Subject: [PATCH v2 3/4] dt-bindings: phy: samsung,usb2-phy: Describe
 Exynos7420 HSIC
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261220-phy-samsung-usb2-exynos7420-hsic-v2-3-54976033741d@gmail.com>
References: <20261220-phy-samsung-usb2-exynos7420-hsic-v2-0-54976033741d@gmail.com>
In-Reply-To: <20261220-phy-samsung-usb2-exynos7420-hsic-v2-0-54976033741d@gmail.com>
To: jbrunet+clk@baylibre.com, robh@kernel.org, peter.griffin@linaro.org, 
 bmasney+clk@redhat.com, sboyd@kernel.org, s.nawrocki@samsung.com, 
 vkoul@kernel.org, conor+dt@kernel.org, krzk+dt@kernel.org, 
 cw00.choi@samsung.com
Cc: linux-samsung-soc@vger.kernel.org, linux-kernel@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, linux-phy@lists.infradead.org, 
 linux-clk@vger.kernel.org, m.szyprowski@samsung.com, 
 devicetree@vger.kernel.org, alim.akhtar@samsung.com, mani@kernel.org, 
 neil.armstrong@linaro.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797778479; l=3603;
 i=jiangtianyou189@gmail.com; s=default; h=from:subject:message-id;
 bh=cNqpr+c/68SlfDQ8Iuvc2SmXJSoaBdst0m+StvXQD7g=;
 b=FZ2rss4Upr/VT6SG5BwRIxViL0pYIIa85HSZ+FISzMrYt5ZmO8MxZuOmf0WoqdOuByFI2c5H6
 kp1zEuioFSoC9UQCuOB1Y4DynfBQQlCHezfCf39DTSyQu7OOhgKhlQZ
X-Developer-Key: i=jiangtianyou189@gmail.com; a=ed25519;
 pk=4uLehdKTyYvyZDq7e33C2k5cY7Jo95krjI//yU5NOKo=
X-Endpoint-Received: by B4 Relay for jiangtianyou189@gmail.com/default with auth_id=1914
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Exynos7420 exposes a single host HSIC PHY at index zero. Describe the
reference and bus clocks, three bridge clocks and four functional
clocks. Isolation uses a PMU bit and there is no mode switch. Keep the
two-clock interface on older SoCs.

The Samsung Exynos7420 device tree lists these bus clocks on both the
host and PHY. Keep the bridge and 48 MHz host clocks available for the
whole PHY power sequence, which also programs the host interface.

Signed-off-by: Jiang Tianyou <jiangtianyou189@gmail.com>
---
 .../devicetree/bindings/phy/samsung,usb2-phy.yaml  | 52 +++++++++++++++++++++-
 1 file changed, 50 insertions(+), 2 deletions(-)

diff --git a/Documentation/devicetree/bindings/phy/samsung,usb2-phy.yaml b/Documentation/devicetree/bindings/phy/samsung,usb2-phy.yaml
index 7db7605..7889c32 100644
--- a/Documentation/devicetree/bindings/phy/samsung,usb2-phy.yaml
+++ b/Documentation/devicetree/bindings/phy/samsung,usb2-phy.yaml
@@ -20,6 +20,7 @@ description: |
     2 - HSIC0 ("hsic0"),
     3 - HSIC1 ("hsic1"),
   Exynos3250 has only USB device phy available as phy 0.
+  Exynos7420 has only the HSIC PHY available as phy 0.
 
   Exynos4210 and Exynos4212 use mode switching and require that mode switch
   register is supplied.
@@ -32,17 +33,34 @@ properties:
       - samsung,exynos4x12-usb2-phy
       - samsung,exynos5250-usb2-phy
       - samsung,exynos5420-usb2-phy
+      - samsung,exynos7420-usb2-phy
       - samsung,s5pv210-usb2-phy
 
   clocks:
+    minItems: 2
     items:
-      - description: PHY module gate clock.
-      - description: Reference rate clock of PHY module.
+      - description: PHY module gate clock
+      - description: PHY reference clock (12 MHz on Exynos7420)
+      - description: USB high speed AHB bus clock
+      - description: USB high speed AHB to AXI bridge clock
+      - description: USB high speed AXI upsizer clock
+      - description: HSIC PLL output gate at 480 MHz
+      - description: USB host clock at 48 MHz
+      - description: HSIC free-running clock at 60 MHz
+      - description: HSIC PHY clock at 60 MHz
 
   clock-names:
+    minItems: 2
     items:
       - const: phy
       - const: ref
+      - const: ahb
+      - const: ahb2axi
+      - const: axius
+      - const: hsic
+      - const: usbhost
+      - const: free
+      - const: hsic_phy
 
   "#phy-cells":
     const: 1
@@ -73,6 +91,24 @@ required:
   - samsung,pmureg-phandle
 
 allOf:
+  - if:
+      properties:
+        compatible:
+          const: samsung,exynos7420-usb2-phy
+    then:
+      properties:
+        clocks:
+          minItems: 9
+        clock-names:
+          minItems: 9
+        samsung,sysreg-phandle: false
+    else:
+      properties:
+        clocks:
+          maxItems: 2
+        clock-names:
+          maxItems: 2
+
   - if:
       properties:
         compatible:
@@ -100,3 +136,15 @@ examples:
         samsung,sysreg-phandle = <&sysreg_system_controller>;
         samsung,pmureg-phandle = <&pmu_system_controller>;
     };
+
+  - |
+    phy@15530000 {
+        compatible = "samsung,exynos7420-usb2-phy";
+        reg = <0x15530000 0x100>;
+        #phy-cells = <1>;
+        clocks = <&host_aclk>, <&hsic_ref>, <&ahb>, <&ahb2axi>, <&axius>,
+                 <&hsic_480m>, <&host_48m>, <&freeclk>, <&phyclk>;
+        clock-names = "phy", "ref", "ahb", "ahb2axi", "axius",
+                      "hsic", "usbhost", "free", "hsic_phy";
+        samsung,pmureg-phandle = <&pmu_system_controller>;
+    };

-- 
2.56.1

