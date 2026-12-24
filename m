From: Erik Peterson <emcp@enser.io>
Date: Thu, 24 Dec 2026 03:29:05 +0000
Subject: [PATCH v2 1/4] media: dt-bindings: dongwoon,dw9807-vcm: Add DW9808
 and supplies
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261224-b4-dw9808-v2-1-bd526d8a1176@enser.io>
References: <20261224-b4-dw9808-v2-0-bd526d8a1176@enser.io>
In-Reply-To: <20261224-b4-dw9808-v2-0-bd526d8a1176@enser.io>
To: Sakari Ailus <sakari.ailus@linux.intel.com>, 
 Mauro Carvalho Chehab <mchehab@kernel.org>
Cc: Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Liam Girdwood <lgirdwood@gmail.com>, 
 Mark Brown <broonie@kernel.org>, linux-media@vger.kernel.org, 
 devicetree@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Erik Peterson <emcp@enser.io>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798082947; l=2792;
 i=emcp@enser.io; s=ultron; h=from:subject:message-id;
 bh=HPXjnXaKoarSb/yQI1vrN4rDVZVWS2m/eRev+bPm/UU=;
 b=BLAOnt73cmDSv5u23wTbhZklIbnRilHQtxAj4OqO7vW+hT0/wwkVDDp5IvAzu9Lp0NdWAMhdg
 CjAhMBt2Kp/Ah9W78PEuNAnPBPVuKSpHj5UdwEJoMmcKtIRnIULS1uf
X-Developer-Key: i=emcp@enser.io; a=ed25519;
 pk=5sG48Lul+Vn7OzXu3VZrCWk5uvEFPYMXYnAV0TZR/tY=
X-Endpoint-Received: by B4 Relay for emcp@enser.io/ultron with auth_id=1598
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The DW9808 is a voice coil lens driver programmed through the DW9807
registers: CTL, the 10-bit DAC in MSB/LSB and STATUS at the same
addresses. Add it with "dongwoon,dw9807-vcm" as the fallback, so that
a driver that knows only the DW9807 still binds and drives the lens.

Also document the core and I/O supplies. The part does not work without
them. They are required for the DW9808. For "dongwoon,dw9807-vcm" alone
they stay optional, because its users so far are ACPI systems that
describe no supplies in DT.

On the Samsung Galaxy Tab S6 and Tab S7+ the two rails are switched and
shared with the rear camera sensor, and they are off whenever the sensor
is powered down.

Signed-off-by: Erik Peterson <emcp@enser.io>
---
 .../bindings/media/i2c/dongwoon,dw9807-vcm.yaml    | 35 ++++++++++++++++++++--
 1 file changed, 32 insertions(+), 3 deletions(-)

diff --git a/Documentation/devicetree/bindings/media/i2c/dongwoon,dw9807-vcm.yaml b/Documentation/devicetree/bindings/media/i2c/dongwoon,dw9807-vcm.yaml
index aae246ca3fcf..e2483daac536 100644
--- a/Documentation/devicetree/bindings/media/i2c/dongwoon,dw9807-vcm.yaml
+++ b/Documentation/devicetree/bindings/media/i2c/dongwoon,dw9807-vcm.yaml
@@ -5,26 +5,48 @@
 $id: http://devicetree.org/schemas/media/i2c/dongwoon,dw9807-vcm.yaml#
 $schema: http://devicetree.org/meta-schemas/core.yaml#
 
-title: Dongwoon Anatech DW9807 voice coil lens driver
+title: Dongwoon Anatech DW9807 and DW9808 voice coil lens drivers
 
 maintainers:
   - Sakari Ailus <sakari.ailus@linux.intel.com>
 
 description: |
   DW9807 is a 10-bit DAC with current sink capability. It is intended for
-  controlling voice coil lenses.
+  controlling voice coil lenses. DW9808 is programmed through the same
+  registers.
 
 properties:
   compatible:
-    const: dongwoon,dw9807-vcm
+    oneOf:
+      - const: dongwoon,dw9807-vcm
+      - items:
+          - const: dongwoon,dw9808
+          - const: dongwoon,dw9807-vcm
 
   reg:
     maxItems: 1
 
+  vdd-supply:
+    description: Core supply.
+
+  vio-supply:
+    description: I2C I/O supply.
+
 required:
   - compatible
   - reg
 
+allOf:
+  - if:
+      properties:
+        compatible:
+          contains:
+            const: dongwoon,dw9808
+    then:
+      required:
+        - vdd-supply
+        - vio-supply
+
 additionalProperties: false
 
 examples:
@@ -37,5 +59,12 @@ examples:
             compatible = "dongwoon,dw9807-vcm";
             reg = <0x0e>;
         };
+
+        lens@c {
+            compatible = "dongwoon,dw9808", "dongwoon,dw9807-vcm";
+            reg = <0x0c>;
+            vdd-supply = <&vreg_cam_vaf>;
+            vio-supply = <&vreg_cam_vio>;
+        };
     };
 ...

-- 
2.56.1

