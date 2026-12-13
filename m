From: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
Date: Sun, 13 Dec 2026 22:20:39 +0530
Subject: [PATCH v2 1/3] dt-bindings: pinctrl: mediatek,mt6895-pinctrl: Add
 MT6983
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-aries-pinctrl-v2-1-73445c27e3f6@yahoo.com>
References: <20261213-aries-pinctrl-v2-0-73445c27e3f6@yahoo.com>
In-Reply-To: <20261213-aries-pinctrl-v2-0-73445c27e3f6@yahoo.com>
To: Linus Walleij <linusw@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 Alexander Letuchiy <asalde.le1@gmail.com>, Sean Wang <sean.wang@kernel.org>
Cc: linux-gpio@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-mediatek@lists.infradead.org, phone-devel@vger.kernel.org, 
 Venkat Yadlapati <venkat.yadlapati@yahoo.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797180638; l=2398;
 i=venkat.yadlapati@yahoo.com; s=20261023; h=from:subject:message-id;
 bh=dLMpS197RHE2vWcaqg6CuUnvaMVg/1cLEAMgDDi8ifw=;
 b=T5BNqVFPdTQofK/cCLiON2Rd9jhUbLagYmKf7cqE2tpyLk8rxif8PVVSotl1gFjJYf7sMduO7
 G5VluRxrFaLCHL64Pa7eB2MzWdt28JbAivCbanvZ7q2ooj1z7MkZhJl
X-Developer-Key: i=venkat.yadlapati@yahoo.com; a=ed25519;
 pk=e8KStCtEMvUP1Se/riB/KVnDAQFEVR2Dw2PcuA8/eME=
X-Endpoint-Received: by B4 Relay for venkat.yadlapati@yahoo.com/20261023 with auth_id=1303
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The MT6983 (Dimensity 9000) pin controller has the same register layout
as the MT6895 one: the same thirteen IO configuration groups and five
EINT blocks, with the same names, and the same pin configuration
properties.

Add its compatible to the MT6895 binding. The MT6983 has fewer GPIOs,
234 plus 11 virtual EINT pins, so limit its gpio-line-names to 245.

Signed-off-by: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
---
 .../bindings/pinctrl/mediatek,mt6895-pinctrl.yaml   | 21 +++++++++++++++++----
 1 file changed, 17 insertions(+), 4 deletions(-)

diff --git a/Documentation/devicetree/bindings/pinctrl/mediatek,mt6895-pinctrl.yaml b/Documentation/devicetree/bindings/pinctrl/mediatek,mt6895-pinctrl.yaml
index e3ecfffc084e..01bbb23ddc74 100644
--- a/Documentation/devicetree/bindings/pinctrl/mediatek,mt6895-pinctrl.yaml
+++ b/Documentation/devicetree/bindings/pinctrl/mediatek,mt6895-pinctrl.yaml
@@ -4,17 +4,19 @@
 $id: http://devicetree.org/schemas/pinctrl/mediatek,mt6895-pinctrl.yaml#
 $schema: http://devicetree.org/meta-schemas/core.yaml#
 
-title: MediaTek MT6895 Pin Controller
+title: MediaTek MT6895 and MT6983 Pin Controller
 
 maintainers:
   - Alexander Letuchiy <asalde.le1@gmail.com>
 
 description:
-  The MediaTek MT6895 Pin controller is used to control SoC pins.
+  The MediaTek MT6895 and MT6983 Pin controllers are used to control SoC pins.
 
 properties:
   compatible:
-    const: mediatek,mt6895-pinctrl
+    enum:
+      - mediatek,mt6895-pinctrl
+      - mediatek,mt6983-pinctrl
 
   reg:
     items:
@@ -108,7 +110,8 @@ patternProperties:
             description:
               Integer array, represents gpio pin number and mux setting.
               Supported pin number and mux are defined as macros in
-              arch/arm64/boot/dts/mediatek/mt6895-pinfunc.h for this SoC.
+              arch/arm64/boot/dts/mediatek/mt6895-pinfunc.h and
+              arch/arm64/boot/dts/mediatek/mt6983-pinfunc.h.
 
           drive-strength:
             enum: [2, 4, 6, 8, 10, 12, 14, 16]
@@ -168,6 +171,16 @@ required:
   - '#gpio-cells'
   - gpio-ranges
 
+allOf:
+  - if:
+      properties:
+        compatible:
+          const: mediatek,mt6983-pinctrl
+    then:
+      properties:
+        gpio-line-names:
+          maxItems: 245
+
 additionalProperties: false
 
 examples:

-- 
2.56.1

