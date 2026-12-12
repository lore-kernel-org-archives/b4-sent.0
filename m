From: Shashwath <shashwath.manjunath@gmail.com>
Date: Fri, 11 Dec 2026 22:53:29 -0800
Subject: [PATCH 5/5] dt-bindings: interrupt-controller: Fix apple,aic1
 schema and compatible
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261211-b4-n94ap-dts-v1-5-01c7eb3459b1@gmail.com>
References: <20261211-b4-n94ap-dts-v1-0-01c7eb3459b1@gmail.com>
In-Reply-To: <20261211-b4-n94ap-dts-v1-0-01c7eb3459b1@gmail.com>
To: krzk+dt@kernel.org, conor+dt@kernel.org, robh@kernel.org
Cc: Shashwath <shashwath.manjunath@gmail.com>, linux-kernel@vger.kernel.org, 
 devicetree@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797058454; l=3074;
 i=shashwath.manjunath@gmail.com; s=20261212; h=from:subject:message-id;
 bh=GsKeK81Gugj7BGNK02oHtsW6t3Gg0xtzX02Z7K8Y64k=;
 b=eKm+KZqPnPiTYvzXvPYc77BpfkfsKBUq3ag+1eqGtMSHFwezrNxyNGelctztU1VPJVQvISmOL
 Fl/4M0wpb5aDvJ4d0vvLMByWEH7vEgdMNwiRHTaXryEYG8vch3J3SXk
X-Developer-Key: i=shashwath.manjunath@gmail.com; a=ed25519;
 pk=OqQm/YEIYLuONoRtwHHf3VSE6Jg4wn21ww0OWzg6Wgg=
X-Endpoint-Received: by B4 Relay for shashwath.manjunath@gmail.com/20261212 with auth_id=1852
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Signed-off-by: Shashwath <shashwath.manjunath@gmail.com>
---
 .../bindings/interrupt-controller/apple,aic1.yaml  | 22 ++++++----------------
 arch/arm/boot/dts/apple/s5l8940x-iphone4s.dts      |  2 +-
 drivers/irqchip/irq-apple-aic1.c                   |  2 +-
 3 files changed, 8 insertions(+), 18 deletions(-)

diff --git a/Documentation/devicetree/bindings/interrupt-controller/apple,aic1.yaml b/Documentation/devicetree/bindings/interrupt-controller/apple,aic1.yaml
index 12bd136f9..17aa2c616 100644
--- a/Documentation/devicetree/bindings/interrupt-controller/apple,aic1.yaml
+++ b/Documentation/devicetree/bindings/interrupt-controller/apple,aic1.yaml
@@ -4,27 +4,18 @@
 $id: http://devicetree.org/schemas/interrupt-controller/apple,aic1.yaml#
 $schema: http://devicetree.org/meta-schemas/core.yaml#
 
-title: Apple Interrupt Controller revision 1 (aic,1)
+title: Apple Interrupt Controller revision 1 (apple,aic1)
 
 description: |
   The first-generation Apple Interrupt Controller used on 32-bit S5L SoCs
-  (Apple A4 through A6X).  Found at 0x3f200000 on S5L894x (iPad mini 1 /
-  P105AP).
-
-  On aic,1 (P105 lab): per-CPU EVENT is at offset 0x5004 + (cpu << 7);
-  the shared 0x2004 view stays idle.  EVENT words are type<<16|num with
-  HW type=1.  Do not clock-gate PMGR id 0x4D while AIC must remain live.
+  (Apple A4 through A6X). Found at 0x3f200000 on S5L894x.
 
 maintainers:
-  - Apple S5L Linux port <noreply@localhost>
+  - Shashwath <shashwath.manjunath@gmail.com>
 
 properties:
   compatible:
-    oneOf:
-      - const: aic,1
-      - items:
-          - const: apple,aic1
-          - const: aic,1
+    const: apple,aic1
 
   reg:
     maxItems: 1
@@ -39,9 +30,8 @@ properties:
     $ref: /schemas/types.yaml#/definitions/uint32
     description: Number of CPU targets wired to the controller.
 
-  use-ldrex:
-    type: boolean
-    description: Present in Apple ADT; driver may use LDREX/STREX for masks.
+  "#address-cells":
+    const: 0
 
 required:
   - compatible
diff --git a/arch/arm/boot/dts/apple/s5l8940x-iphone4s.dts b/arch/arm/boot/dts/apple/s5l8940x-iphone4s.dts
index fb0d85610..d8e577ece 100644
--- a/arch/arm/boot/dts/apple/s5l8940x-iphone4s.dts
+++ b/arch/arm/boot/dts/apple/s5l8940x-iphone4s.dts
@@ -251,7 +251,7 @@ soc: soc@30000000 {
 		ranges = <0x0 0x30000000 0x10000000>;
 
 		aic: interrupt-controller@f200000 {
-			compatible = "aic,1";
+			compatible = "apple,aic1";
 			reg = <0xf200000 0x10000>;
 			interrupt-controller;
 			#interrupt-cells = <1>;
diff --git a/drivers/irqchip/irq-apple-aic1.c b/drivers/irqchip/irq-apple-aic1.c
index c2eba37f8..b5e6dded7 100644
--- a/drivers/irqchip/irq-apple-aic1.c
+++ b/drivers/irqchip/irq-apple-aic1.c
@@ -1074,5 +1074,5 @@ static int __init aic1_timer_init(void)
 }
 early_initcall(aic1_timer_init);
 
-IRQCHIP_DECLARE(apple_aic1, "aic,1", aic1_of_init);
+IRQCHIP_DECLARE(apple_aic1, "apple,aic1", aic1_of_init);
 IRQCHIP_DECLARE(apple_aic1_vendor, "apple,aic1", aic1_of_init);

-- 
Git-157)

