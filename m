From: Xingjian Du <xingjian.du97@gmail.com>
Date: Mon, 28 Dec 2026 12:04:21 -0500
Subject: [PATCH v2 1/2] regulator: dt-bindings: add Intersil ISL6271A
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261228-b4-series-2-isl6271a-v2-1-f2a5cc874aec@gmail.com>
References: <20261228-b4-series-2-isl6271a-v2-0-f2a5cc874aec@gmail.com>
In-Reply-To: <20261228-b4-series-2-isl6271a-v2-0-f2a5cc874aec@gmail.com>
To: Liam Girdwood <lgirdwood@gmail.com>, Mark Brown <broonie@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Xingjian Du <xingjian.du97@gmail.com>
Cc: Uwe Kleine-Koenig <u.kleine-koenig@baylibre.com>, 
 devicetree@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-kernel@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798477460; l=3239;
 i=xingjian.du97@gmail.com; s=20261228; h=from:subject:message-id;
 bh=4dhP+8hESAjcSWk72wHUXu6EOtuq6kHjd9KOrFGbtsk=;
 b=3ikKw5KucQJz/lccqtyrDM4LEu9aMTE9pIobp8kL9qUtF3vI8tkTXPTnnfs9S2nIzayugmEMO
 3QhqmttXDfyCA9GsysUGS426QSnhTyTpQ3YYB2/Ijm0PgEUPHIaSTsZ
X-Developer-Key: i=xingjian.du97@gmail.com; a=ed25519;
 pk=GpFy4vAWEcPF9KpjB4bG0NmCI97UaWCgbQow8i5E0gc=
X-Endpoint-Received: by B4 Relay for xingjian.du97@gmail.com/20261228 with auth_id=2024
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add a binding for the Intersil ISL6271A I2C voltage regulator used with
Intel/Marvell PXA27x SoCs.

The chip provides one programmable core buck converter (core-buck,
0.85 V to 1.60 V in 50 mV steps) and two fixed LDO outputs (ldo1 at
1.1 V and ldo2 at 1.3 V).

Signed-off-by: Xingjian Du <xingjian.du97@gmail.com>
---
 .../bindings/regulator/isil,isl6271a.yaml          | 74 ++++++++++++++++++++++
 MAINTAINERS                                        |  5 ++
 2 files changed, 79 insertions(+)

diff --git a/Documentation/devicetree/bindings/regulator/isil,isl6271a.yaml b/Documentation/devicetree/bindings/regulator/isil,isl6271a.yaml
new file mode 100644
index 000000000..5445c8e4c
--- /dev/null
+++ b/Documentation/devicetree/bindings/regulator/isil,isl6271a.yaml
@@ -0,0 +1,74 @@
+# SPDX-License-Identifier: (GPL-2.0-only OR BSD-2-Clause)
+%YAML 1.2
+---
+$id: http://devicetree.org/schemas/regulator/isil,isl6271a.yaml#
+$schema: http://devicetree.org/meta-schemas/core.yaml#
+
+title: Intersil ISL6271A Voltage Regulator
+
+maintainers:
+  - Xingjian Du <xingjian.du97@gmail.com>
+
+description:
+  The Intersil ISL6271A is a single-phase buck regulator with two fixed LDOs
+  intended for Intel XScale PXA27x core voltage scaling over I2C.
+
+properties:
+  compatible:
+    const: isil,isl6271a
+
+  reg:
+    maxItems: 1
+
+  regulators:
+    type: object
+    additionalProperties: false
+
+    properties:
+      core-buck:
+        type: object
+        $ref: regulator.yaml#
+        unevaluatedProperties: false
+        description: Core buck converter (0.85 V to 1.60 V in 50 mV steps).
+
+      ldo1:
+        type: object
+        $ref: regulator.yaml#
+        unevaluatedProperties: false
+        description: Fixed 1.1 V LDO regulator.
+
+      ldo2:
+        type: object
+        $ref: regulator.yaml#
+        unevaluatedProperties: false
+        description: Fixed 1.3 V LDO regulator.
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
+        pmic@c {
+            compatible = "isil,isl6271a";
+            reg = <0x0c>;
+
+            regulators {
+                core-buck {
+                    regulator-name = "vcc_core";
+                    regulator-min-microvolt = <850000>;
+                    regulator-max-microvolt = <1600000>;
+                    regulator-always-on;
+                    regulator-boot-on;
+                };
+            };
+        };
+    };
+...
diff --git a/MAINTAINERS b/MAINTAINERS
index f5e41ccac..4ba55d977 100644
--- a/MAINTAINERS
+++ b/MAINTAINERS
@@ -14101,6 +14101,11 @@ L:	linux-iio@vger.kernel.org
 F:	Documentation/devicetree/bindings/counter/interrupt-counter.yaml
 F:	drivers/counter/interrupt-cnt.c
 
+INTERSIL ISL6271A VOLTAGE REGULATOR
+M:	Xingjian Du <xingjian.du97@gmail.com>
+S:	Maintained
+F:	Documentation/devicetree/bindings/regulator/isil,isl6271a.yaml
+
 INTERSIL ISL7998X VIDEO DECODER DRIVER
 M:	Michael Tretter <m.tretter@pengutronix.de>
 R:	Pengutronix Kernel Team <kernel@pengutronix.de>

-- 
2.98.0

