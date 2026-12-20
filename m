From: Jiang Tianyou <jiangtianyou189@gmail.com>
Date: Sun, 20 Dec 2026 14:54:30 +0000
Subject: [PATCH v2 1/2] dt-bindings: mfd: Describe Samsung S2MPB02
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261220-regulator-s2mpb02-v2-1-cc370e902cb4@gmail.com>
References: <20261220-regulator-s2mpb02-v2-0-cc370e902cb4@gmail.com>
In-Reply-To: <20261220-regulator-s2mpb02-v2-0-cc370e902cb4@gmail.com>
To: lgirdwood@gmail.com, krzk+dt@kernel.org, lee@kernel.org, 
 robh@kernel.org, conor+dt@kernel.org, broonie@kernel.org, 
 andre.draszik@linaro.org
Cc: linux-kernel@vger.kernel.org, mfd@lists.linux.dev, 
 linux-samsung-soc@vger.kernel.org, linux-leds@vger.kernel.org, 
 devicetree@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797778469; l=3515;
 i=jiangtianyou189@gmail.com; s=default; h=from:subject:message-id;
 bh=GxZDMNw7jx/R+JbxwiJTv4j+4ef4d/WBCJguNIEh2hs=;
 b=Cjql5fs05og8hhqfUFVRMODjszRoWqx8mtWju71rX5HpWCfmi3JpBW0T7i7pTaCXUm2G8ZVaK
 l5XjsQ6Wc0wAvg1mrNXAP/T/r941QMWv00c8fzw5ZaEA3XRPXxK0KdA
X-Developer-Key: i=jiangtianyou189@gmail.com; a=ed25519;
 pk=4uLehdKTyYvyZDq7e33C2k5cY7Jo95krjI//yU5NOKo=
X-Endpoint-Received: by B4 Relay for jiangtianyou189@gmail.com/default with auth_id=1914
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Describe the PMIC at its shared I2C address, including its interrupt,
two buck regulators, the BB1 buck-boost regulator, eighteen LDOs and
flash LED outputs. Boards can describe the functions they use.

Signed-off-by: Jiang Tianyou <jiangtianyou189@gmail.com>
---
 .../devicetree/bindings/mfd/samsung,s2mpb02.yaml   | 113 +++++++++++++++++++++
 1 file changed, 113 insertions(+)

diff --git a/Documentation/devicetree/bindings/mfd/samsung,s2mpb02.yaml b/Documentation/devicetree/bindings/mfd/samsung,s2mpb02.yaml
new file mode 100644
index 0000000..34472e0
--- /dev/null
+++ b/Documentation/devicetree/bindings/mfd/samsung,s2mpb02.yaml
@@ -0,0 +1,113 @@
+# SPDX-License-Identifier: (GPL-2.0-only OR BSD-2-Clause)
+%YAML 1.2
+---
+$id: http://devicetree.org/schemas/mfd/samsung,s2mpb02.yaml#
+$schema: http://devicetree.org/meta-schemas/core.yaml#
+
+title: Samsung S2MPB02 Power Management IC
+
+maintainers:
+  - Jiang Tianyou <jiangtianyou189@gmail.com>
+
+description:
+  The S2MPB02 is an I2C-controlled companion PMIC with two buck
+  converters, a buck-boost converter (BB1), eighteen LDOs and a flash
+  LED controller. All functions share one I2C address.
+
+properties:
+  compatible:
+    const: samsung,s2mpb02
+
+  reg:
+    maxItems: 1
+
+  interrupts:
+    maxItems: 1
+
+  leds:
+    type: object
+    additionalProperties: false
+
+    properties:
+      "#address-cells":
+        const: 1
+      "#size-cells":
+        const: 0
+
+    patternProperties:
+      "^led@[01]$":
+        type: object
+        $ref: /schemas/leds/common.yaml#
+        unevaluatedProperties: false
+        properties:
+          reg:
+            description: Flash LED output index, starting at zero.
+            enum: [0, 1]
+        required:
+          - reg
+
+    required:
+      - "#address-cells"
+      - "#size-cells"
+
+  regulators:
+    type: object
+    additionalProperties: false
+
+    properties:
+      bb1:
+        type: object
+        $ref: /schemas/regulator/regulator.yaml#
+        unevaluatedProperties: false
+        description: Buck-boost regulator.
+
+    patternProperties:
+      "^buck[12]$":
+        type: object
+        $ref: /schemas/regulator/regulator.yaml#
+        unevaluatedProperties: false
+        description:
+          Properties for a single buck regulator.
+
+      "^ldo([1-9]|1[0-8])$":
+        type: object
+        $ref: /schemas/regulator/regulator.yaml#
+        unevaluatedProperties: false
+        description:
+          Properties for a single LDO regulator.
+
+required:
+  - compatible
+  - reg
+
+additionalProperties: false
+
+examples:
+  - |
+    i2c {
+        #address-cells = <1>;
+        #size-cells = <0>;
+
+        pmic@59 {
+            compatible = "samsung,s2mpb02";
+            reg = <0x59>;
+
+            regulators {
+                bb1 {
+                    regulator-name = "s2mpb02-bb1";
+                };
+
+                buck2 {
+                    regulator-name = "s2mpb02-buck2";
+                    regulator-min-microvolt = <1000000>;
+                    regulator-max-microvolt = <1200000>;
+                };
+
+                ldo1 {
+                    regulator-name = "s2mpb02-ldo1";
+                    regulator-min-microvolt = <1800000>;
+                    regulator-max-microvolt = <1800000>;
+                };
+            };
+        };
+    };

-- 
2.56.1

