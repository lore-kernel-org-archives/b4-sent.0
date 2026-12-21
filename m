From: Jiang Tianyou <jiangtianyou189@gmail.com>
Date: Mon, 21 Dec 2026 13:27:27 +0000
Subject: [PATCH v4 1/2] ASoC: dt-bindings: maxim,max98505: Describe the
 speaker amplifier
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261221-asoc-max98505-v4-1-3acdd3927c97@gmail.com>
References: <20261221-asoc-max98505-v4-0-3acdd3927c97@gmail.com>
In-Reply-To: <20261221-asoc-max98505-v4-0-3acdd3927c97@gmail.com>
To: lgirdwood@gmail.com, krzk+dt@kernel.org, broonie@kernel.org, 
 robh@kernel.org, conor+dt@kernel.org
Cc: perex@perex.cz, tiwai@suse.com, linux-sound@vger.kernel.org, 
 linux-kernel@vger.kernel.org, devicetree@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797859646; l=2210;
 i=jiangtianyou189@gmail.com; s=default; h=from:subject:message-id;
 bh=jpHRwWLujx6gGnMvsTxckRj/UkJ8Zin+Zyq9sX+oB3Q=;
 b=Bo3v/9laPotM6i5jUa6Y0U0bfO3O7uEyCVOBKtJ/Mk6+vhw9sMVS9Ci/+v4nAnpFbs5mIhFkg
 vhCg6WVhPL5B9GkvN8is3P0GkNYkaMW4UTf43MJ19nxfuJNrdM7kY4N
X-Developer-Key: i=jiangtianyou189@gmail.com; a=ed25519;
 pk=4uLehdKTyYvyZDq7e33C2k5cY7Jo95krjI//yU5NOKo=
X-Endpoint-Received: by B4 Relay for jiangtianyou189@gmail.com/default with auth_id=1914
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Describe the MAX98505 mono amplifier, its supplies, interrupt and
optional external reference clock. Boards using the serial bit clock
do not need to provide MCLK.

Reviewed-by: Krzysztof Kozlowski <krzysztof.kozlowski@oss.qualcomm.com>
Signed-off-by: Jiang Tianyou <jiangtianyou189@gmail.com>
---
 .../devicetree/bindings/sound/maxim,max98505.yaml  | 67 ++++++++++++++++++++++
 1 file changed, 67 insertions(+)

diff --git a/Documentation/devicetree/bindings/sound/maxim,max98505.yaml b/Documentation/devicetree/bindings/sound/maxim,max98505.yaml
new file mode 100644
index 0000000..f25e1ab
--- /dev/null
+++ b/Documentation/devicetree/bindings/sound/maxim,max98505.yaml
@@ -0,0 +1,67 @@
+# SPDX-License-Identifier: (GPL-2.0-only OR BSD-2-Clause)
+%YAML 1.2
+---
+$id: http://devicetree.org/schemas/sound/maxim,max98505.yaml#
+$schema: http://devicetree.org/meta-schemas/core.yaml#
+
+title: Maxim Integrated MAX98505 Class-D speaker amplifier
+
+maintainers:
+  - Jiang Tianyou <jiangtianyou189@gmail.com>
+
+description:
+  Maxim Integrated MAX98505 is an I2C-controlled Class-D mono speaker
+  amplifier with an integrated boost converter. A single digital audio
+  interface receives stereo samples for the mono output.
+
+allOf:
+  - $ref: dai-common.yaml#
+
+properties:
+  compatible:
+    const: maxim,max98505
+
+  reg:
+    maxItems: 1
+
+  clocks:
+    maxItems: 1
+    description: Optional external MCLK input. BCLK can be used instead.
+
+  vbat-supply:
+    description: Battery supply for the boost converter.
+
+  dvdd-supply:
+    description: Digital supply.
+
+  pvdd-supply:
+    description: Power amplifier supply.
+
+  vioc-supply:
+    description: Digital interface supply.
+
+  interrupts:
+    maxItems: 1
+
+  "#sound-dai-cells":
+    const: 0
+
+required:
+  - compatible
+  - reg
+  - "#sound-dai-cells"
+
+unevaluatedProperties: false
+
+examples:
+  - |
+    i2c {
+        #address-cells = <1>;
+        #size-cells = <0>;
+
+        amplifier@31 {
+            compatible = "maxim,max98505";
+            reg = <0x31>;
+            #sound-dai-cells = <0>;
+        };
+    };

-- 
2.56.1

