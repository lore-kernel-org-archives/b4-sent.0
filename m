From: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
Date: Sun, 13 Dec 2026 14:04:59 +0530
Subject: [PATCH 1/6] dt-bindings: leds: Add Awinic AW36515
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-aries-camera-v1-1-88d84cb310dc@yahoo.com>
References: <20261213-aries-camera-v1-0-88d84cb310dc@yahoo.com>
In-Reply-To: <20261213-aries-camera-v1-0-88d84cb310dc@yahoo.com>
To: Lee Jones <lee@kernel.org>, Pavel Machek <pavel@kernel.org>, 
 Griffin Kroah-Hartman <griffin@kroah.com>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Mauro Carvalho Chehab <mchehab@kernel.org>, 
 Sakari Ailus <sakari.ailus@linux.intel.com>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>
Cc: linux-leds@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-media@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, linux-mediatek@lists.infradead.org, 
 phone-devel@vger.kernel.org, Venkat Yadlapati <venkat.yadlapati@yahoo.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797150899; l=2037;
 i=venkat.yadlapati@yahoo.com; s=20261023; h=from:subject:message-id;
 bh=AGBi5cqh4x4mjxClrlYgCv7H6IR1WYVtWa0iKbHudqI=;
 b=JODqTiIJgDHpq3HLuG2vWvATVKN2+OeVNGM3bc9+Q7QwUOs7/7TRT/bIM/QwEPJ12o8aHgKyj
 SePILkH15THBu77tztMoaAqTbR5LDWk60BeYYS1tAyZaSWwqLh/AWkH
X-Developer-Key: i=venkat.yadlapati@yahoo.com; a=ed25519;
 pk=e8KStCtEMvUP1Se/riB/KVnDAQFEVR2Dw2PcuA8/eME=
X-Endpoint-Received: by B4 Relay for venkat.yadlapati@yahoo.com/20261023 with auth_id=1303
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The AW36515 is a dual flash and torch LED controller, controlled over
I2C, with an enable GPIO.

Signed-off-by: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
---
 .../devicetree/bindings/leds/awinic,aw36515.yaml   | 72 ++++++++++++++++++++++
 1 file changed, 72 insertions(+)

diff --git a/Documentation/devicetree/bindings/leds/awinic,aw36515.yaml b/Documentation/devicetree/bindings/leds/awinic,aw36515.yaml
new file mode 100644
index 000000000000..b795e82e1a9f
--- /dev/null
+++ b/Documentation/devicetree/bindings/leds/awinic,aw36515.yaml
@@ -0,0 +1,72 @@
+# SPDX-License-Identifier: (GPL-2.0-only OR BSD-2-Clause)
+%YAML 1.2
+---
+$id: http://devicetree.org/schemas/leds/awinic,aw36515.yaml#
+$schema: http://devicetree.org/meta-schemas/core.yaml#
+
+title: Awinic AW36515 dual flash LED controller
+
+maintainers:
+  - Venkat Yadlapati <venkat.yadlapati@yahoo.com>
+
+description:
+  An I2C-controlled dual LED driver with selectable torch current, flash
+  current, and a hardware flash timeout.
+
+properties:
+  compatible:
+    const: awinic,aw36515
+
+  reg:
+    maxItems: 1
+
+  enable-gpios:
+    maxItems: 1
+    description: Active-high HWEN input.
+
+  "#address-cells":
+    const: 1
+
+  "#size-cells":
+    const: 0
+
+patternProperties:
+  "^led@[01]$":
+    type: object
+    $ref: common.yaml#
+    unevaluatedProperties: false
+
+    properties:
+      reg:
+        enum: [0, 1]
+
+      led-max-microamp:
+        minimum: 980
+        maximum: 249900
+
+      flash-max-microamp:
+        minimum: 3910
+        maximum: 2000000
+
+      flash-max-timeout-us:
+        minimum: 200000
+        maximum: 1600000
+
+    required:
+      - reg
+      - led-max-microamp
+      - flash-max-microamp
+      - flash-max-timeout-us
+
+required:
+  - compatible
+  - reg
+  - enable-gpios
+  - "#address-cells"
+  - "#size-cells"
+
+anyOf:
+  - required: [led@0]
+  - required: [led@1]
+
+additionalProperties: false

-- 
2.56.1

