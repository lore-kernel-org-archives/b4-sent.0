From: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
Date: Sun, 13 Dec 2026 14:05:01 +0530
Subject: [PATCH 3/6] dt-bindings: media: i2c: Add SK Hynix HI1336
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-aries-camera-v1-3-88d84cb310dc@yahoo.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797150899; l=2232;
 i=venkat.yadlapati@yahoo.com; s=20261023; h=from:subject:message-id;
 bh=MqvPB9pyIyG+XPSKB6yCW6bRfbuOKMQtidgJ9baeAP4=;
 b=edMTLLsmuav072oQzQzoZe0s/kjDBX41r+rUT1Q5ZFDE1YUk4yARQ9/vikOjktM1PAnHzwHWY
 xYAVRdZPB/gDnc5dNjY8bEUdt2zY72yWsF3Xmu3qCUY63kiunUOIukp
X-Developer-Key: i=venkat.yadlapati@yahoo.com; a=ed25519;
 pk=e8KStCtEMvUP1Se/riB/KVnDAQFEVR2Dw2PcuA8/eME=
X-Endpoint-Received: by B4 Relay for venkat.yadlapati@yahoo.com/20261023 with auth_id=1303
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The HI1336 is a 13 megapixel Bayer camera sensor with a four lane MIPI
CSI-2 output.

Signed-off-by: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
---
 .../bindings/media/i2c/hynix,hi1336.yaml           | 73 ++++++++++++++++++++++
 1 file changed, 73 insertions(+)

diff --git a/Documentation/devicetree/bindings/media/i2c/hynix,hi1336.yaml b/Documentation/devicetree/bindings/media/i2c/hynix,hi1336.yaml
new file mode 100644
index 000000000000..6fd0e36a88b2
--- /dev/null
+++ b/Documentation/devicetree/bindings/media/i2c/hynix,hi1336.yaml
@@ -0,0 +1,73 @@
+# SPDX-License-Identifier: (GPL-2.0-only OR BSD-2-Clause)
+%YAML 1.2
+---
+$id: http://devicetree.org/schemas/media/i2c/hynix,hi1336.yaml#
+$schema: http://devicetree.org/meta-schemas/core.yaml#
+
+title: SK Hynix HI1336 MIPI CSI-2 image sensor
+
+maintainers:
+  - Venkat Yadlapati <venkat.yadlapati@yahoo.com>
+
+description:
+  The HI1336 is a raw Bayer image sensor with an I2C control bus and a
+  four-lane MIPI CSI-2 output.
+
+allOf:
+  - $ref: /schemas/media/video-interface-devices.yaml#
+
+properties:
+  compatible:
+    const: hynix,hi1336
+
+  reg:
+    maxItems: 1
+
+  clocks:
+    maxItems: 1
+    description: 24 MHz reference clock.
+
+  reset-gpios:
+    maxItems: 1
+    description: Active-low reset.
+
+  vddio-supply:
+    description: Digital I/O supply at 1.8 V.
+
+  vdda-supply:
+    description: Analog supply at 2.8 V.
+
+  vddd-supply:
+    description: Digital core supply at 1.1 V.
+
+  port:
+    $ref: /schemas/graph.yaml#/$defs/port-base
+    unevaluatedProperties: false
+
+    properties:
+      endpoint:
+        $ref: /schemas/media/video-interfaces.yaml#
+        unevaluatedProperties: false
+        properties:
+          data-lanes:
+            items:
+              - const: 1
+              - const: 2
+              - const: 3
+              - const: 4
+          link-frequencies: true
+        required:
+          - data-lanes
+          - link-frequencies
+
+required:
+  - compatible
+  - reg
+  - clocks
+  - reset-gpios
+  - vddio-supply
+  - vdda-supply
+  - vddd-supply
+  - port
+
+unevaluatedProperties: false

-- 
2.56.1

