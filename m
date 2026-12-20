From: Jiang Tianyou <jiangtianyou189@gmail.com>
Date: Sun, 20 Dec 2026 09:10:38 +0000
Subject: [PATCH 1/2] regulator: dt-bindings: Describe Samsung S2MPB02
 regulators
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261220-regulator-s2mpb02-v1-1-5159300e96fa@gmail.com>
References: <20261220-regulator-s2mpb02-v1-0-5159300e96fa@gmail.com>
In-Reply-To: <20261220-regulator-s2mpb02-v1-0-5159300e96fa@gmail.com>
To: lgirdwood@gmail.com, robh@kernel.org, krzk+dt@kernel.org, 
 broonie@kernel.org, conor+dt@kernel.org, andre.draszik@linaro.org
Cc: devicetree@vger.kernel.org, linux-samsung-soc@vger.kernel.org, 
 linux-kernel@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797757837; l=2718;
 i=jiangtianyou189@gmail.com; s=default; h=from:subject:message-id;
 bh=FT5/Yk/AD33vNRfis62tPWzmYh2q46Yl7+jKA+kyJYw=;
 b=Qc4DAtkSW0meI+P+Q8baBIeH/4rABE8TSNfO7hiXng5uy2XaGrpMijkkyLLoFk+/tRowSFYb2
 2dyU/2tRprkCQ/9ry5voYjANsd0aPTPYLX/SmsQIsvA91O9V9oCdOkt
X-Developer-Key: i=jiangtianyou189@gmail.com; a=ed25519;
 pk=4uLehdKTyYvyZDq7e33C2k5cY7Jo95krjI//yU5NOKo=
X-Endpoint-Received: by B4 Relay for jiangtianyou189@gmail.com/default with auth_id=1914
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Describe BUCK1, BUCK2 and the eighteen LDOs of the S2MPB02 companion
PMIC under a single I2C node. Other functions including BB1 share the
same address and are outside this initial regulator binding.

Signed-off-by: Jiang Tianyou <jiangtianyou189@gmail.com>
---
 .../bindings/regulator/samsung,s2mpb02.yaml        | 75 ++++++++++++++++++++++
 1 file changed, 75 insertions(+)

diff --git a/Documentation/devicetree/bindings/regulator/samsung,s2mpb02.yaml b/Documentation/devicetree/bindings/regulator/samsung,s2mpb02.yaml
new file mode 100644
index 0000000..c364a74
--- /dev/null
+++ b/Documentation/devicetree/bindings/regulator/samsung,s2mpb02.yaml
@@ -0,0 +1,75 @@
+# SPDX-License-Identifier: (GPL-2.0-only OR BSD-2-Clause)
+%YAML 1.2
+---
+$id: http://devicetree.org/schemas/regulator/samsung,s2mpb02.yaml#
+$schema: http://devicetree.org/meta-schemas/core.yaml#
+
+title: Samsung S2MPB02 Power Management IC regulators
+
+maintainers:
+  - Jiang Tianyou <jiangtianyou189@gmail.com>
+
+description:
+  The S2MPB02 is an I2C-controlled companion PMIC. This binding describes
+  its two buck converters (BUCK1-BUCK2) and eighteen LDOs (LDO1-LDO18).
+  The buck-boost converter (BB1) and other functions share the PMIC's
+  I2C address and are currently outside the scope of this binding.
+
+properties:
+  compatible:
+    const: samsung,s2mpb02
+
+  reg:
+    maxItems: 1
+
+  regulators:
+    type: object
+    additionalProperties: false
+
+    patternProperties:
+      "^buck[12]$":
+        type: object
+        $ref: regulator.yaml#
+        unevaluatedProperties: false
+        description:
+          Properties for a single buck regulator.
+
+      "^ldo([1-9]|1[0-8])$":
+        type: object
+        $ref: regulator.yaml#
+        unevaluatedProperties: false
+        description:
+          Properties for a single LDO regulator.
+
+required:
+  - compatible
+  - reg
+  - regulators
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

