From: =?utf-8?q?Moln=C3=A1r_M=C3=A1t=C3=A9?= <r4nd3l8888@gmail.com>
Date: Mon, 07 Dec 2026 13:39:23 +0100
Subject: [PATCH v8 03/10] dt-bindings: mfd: x-powers,axp152: Describe
 AXP192 regulator properties
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
Message-Id: <20261207-axp192-v8-3-26fc6a4890b4@gmail.com>
References: <20261207-axp192-v8-0-26fc6a4890b4@gmail.com>
In-Reply-To: <20261207-axp192-v8-0-26fc6a4890b4@gmail.com>
To: Jonathan Cameron <jic23@kernel.org>, Andy Shevchenko <andy@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Chen-Yu Tsai <wens@kernel.org>, 
 Sebastian Reichel <sre@kernel.org>, Liam Girdwood <lgirdwood@gmail.com>, 
 Mark Brown <broonie@kernel.org>, 
 Dmitry Torokhov <dmitry.torokhov@gmail.com>, Lee Jones <lee@kernel.org>
Cc: devicetree@vger.kernel.org, linux-kernel@vger.kernel.org, 
 linux-pm@vger.kernel.org, linux-input@vger.kernel.org, mfd@lists.linux.dev, 
 Aidan MacDonald <aidanmacdonald.0x0@gmail.com>, 
 Alex Bee <knaerzche@gmail.com>, 
 =?utf-8?q?Moln=C3=A1r_M=C3=A1t=C3=A9?= <r4nd3l8888@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796647162; l=2646;
 i=r4nd3l8888@gmail.com; s=20261206; h=from:subject:message-id;
 bh=TpFTW0B0P2Y0X4H/8NEDJlfnW17qgG91FTVe1qi54e8=;
 b=XhvDbDNnrRdDvW4RD3dEdwuf6utQ4NDKNTaC0Kn1MNhOF7Rr8mru/+PEr6CYS1R75zY5hUfOg
 ufknfEYRU09CGo6IGLDqpFH598vESaYyvVuePEzV/RvmrnDV1h9xWW6
X-Developer-Key: i=r4nd3l8888@gmail.com; a=ed25519;
 pk=o0eaP3d+Tu4uOuWOIB+3z9PU2PVp44IJx39jgd4q4F4=
X-Endpoint-Received: by B4 Relay for r4nd3l8888@gmail.com/20261206 with auth_id=1775
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The AXP192 was added to the binding without its regulator specifics, so
AXP192 boards fail dtbs_check:

- x-powers,dcdc-freq falls into the 1800-4050 kHz branch meant for the
  AXP22x and newer, but the AXP192 DC-DC runs at 900-2025 kHz with a
  1500 kHz default.
- LDO2 and LDO3 share one input pin, LDOIN, which has no supply property.
- N_VBUSEN is an input on the AXP192, as on the AXP20x, so
  x-powers,drive-vbus-en does not apply.

Also note that the AXP192 DCDC2 takes the same ramp delay values as the
AXP209.

Signed-off-by: Molnár Máté <r4nd3l8888@gmail.com>
---
 .../devicetree/bindings/mfd/x-powers,axp152.yaml   | 35 ++++++++++++++++++++--
 1 file changed, 33 insertions(+), 2 deletions(-)

diff --git a/Documentation/devicetree/bindings/mfd/x-powers,axp152.yaml b/Documentation/devicetree/bindings/mfd/x-powers,axp152.yaml
index 45f015d63..fc82ae9f3 100644
--- a/Documentation/devicetree/bindings/mfd/x-powers,axp152.yaml
+++ b/Documentation/devicetree/bindings/mfd/x-powers,axp152.yaml
@@ -28,7 +28,33 @@ allOf:
               maximum: 1875
               default: 1500
 
-    else:
+  - if:
+      properties:
+        compatible:
+          contains:
+            const: x-powers,axp192
+
+    then:
+      properties:
+        regulators:
+          properties:
+            x-powers,dcdc-freq:
+              minimum: 900
+              maximum: 2025
+              default: 1500
+
+  - if:
+      not:
+        properties:
+          compatible:
+            contains:
+              enum:
+                - x-powers,axp152
+                - x-powers,axp192
+                - x-powers,axp202
+                - x-powers,axp209
+
+    then:
       properties:
         regulators:
           properties:
@@ -43,6 +69,7 @@ allOf:
           contains:
             enum:
               - x-powers,axp152
+              - x-powers,axp192
               - x-powers,axp202
               - x-powers,axp209
 
@@ -212,6 +239,10 @@ properties:
     description: >
       LDO3 power supply node, if present.
 
+  ldoin-supply:
+    description: >
+      LDO2 and LDO3 power supply node on the AXP192, if present.
+
   ldo5in-supply:
     description: >
       LDO5 power supply node, if present.
@@ -286,7 +317,7 @@ properties:
           regulator-ramp-delay:
             description: >
               Only 800 and 1600 are valid for the DCDC2 and LDO3 regulators on
-              the AXP209.
+              the AXP209, and for the DCDC2 regulator on the AXP192.
 
           regulator-soft-start:
             description: >

-- 
2.43.0

