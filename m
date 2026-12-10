From: Fabricio Akio <fabricioakio@gmail.com>
Date: Thu, 10 Dec 2026 13:32:09 -0300
Subject: [PATCH v2 2/7] ASoC: dt-bindings: Add the SLIMbus device of the
 Cirrus Logic CS47L35
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261210-madera-slimbus-v2-2-dab7c9fbcab1@gmail.com>
References: <20261210-madera-slimbus-v2-0-dab7c9fbcab1@gmail.com>
In-Reply-To: <20261210-madera-slimbus-v2-0-dab7c9fbcab1@gmail.com>
To: Liam Girdwood <lgirdwood@gmail.com>, Mark Brown <broonie@kernel.org>, 
 Jaroslav Kysela <perex@perex.cz>, Takashi Iwai <tiwai@suse.com>, 
 Charles Keepax <ckeepax@opensource.cirrus.com>, 
 Richard Fitzgerald <rf@opensource.cirrus.com>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, patches@opensource.cirrus.com, 
 Lee Jones <lee@kernel.org>, David Rhodes <david.rhodes@cirrus.com>, 
 Srinivas Kandagatla <srini@kernel.org>
Cc: linux-sound@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, mfd@lists.linux.dev, 
 linux-arm-msm@vger.kernel.org, Fabricio Akio <fabricioakio@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796920329; l=2740;
 i=fabricioakio@gmail.com; s=20260928; h=from:subject:message-id;
 bh=ByB0rN3fssI9DfsVjltMvPjLY7pwiYb+yknBbjMIDTE=;
 b=T5t8YpKeEQxpsdfGf9OqHxSEyVBpbr09A66xrlo81yyigLYUKbxJnCMtLtXglLCIlc1sLQ70l
 1tTWdI8JNthAxeC2o/yL+1FN962RqDSVnVl+Rre86up6WOzWyKJovK5
X-Developer-Key: i=fabricioakio@gmail.com; a=ed25519;
 pk=TlMUT8bPI/ZQzp2q24BIQTb2qSx/jdUTBlGEXIRCm54=
X-Endpoint-Received: by B4 Relay for fabricioakio@gmail.com/20260928 with auth_id=1076
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A Madera codec with a SLIMbus audio interface is a device of its own on
that bus, beside the node on its control bus. Describe the one of the
CS47L35, which announces itself as manufacturer 0x01fa, product 0x6360:
its generic device, device index 0. The codec's node on its control bus
refers to this node by phandle.

Signed-off-by: Fabricio Akio <fabricioakio@gmail.com>
---
v2: the schema fixes the device index at 0, which the text already
said. The message says what refers to the node.
---
 .../bindings/sound/cirrus,madera-slimbus.yaml      | 45 ++++++++++++++++++++++
 MAINTAINERS                                        |  1 +
 2 files changed, 46 insertions(+)

diff --git a/Documentation/devicetree/bindings/sound/cirrus,madera-slimbus.yaml b/Documentation/devicetree/bindings/sound/cirrus,madera-slimbus.yaml
new file mode 100644
index 000000000000..87211549d42e
--- /dev/null
+++ b/Documentation/devicetree/bindings/sound/cirrus,madera-slimbus.yaml
@@ -0,0 +1,45 @@
+# SPDX-License-Identifier: GPL-2.0-only OR BSD-2-Clause
+%YAML 1.2
+---
+$id: http://devicetree.org/schemas/sound/cirrus,madera-slimbus.yaml#
+$schema: http://devicetree.org/meta-schemas/core.yaml#
+
+title: Cirrus Logic Madera class audio CODECs on SLIMbus
+
+maintainers:
+  - patches@opensource.cirrus.com
+
+description:
+  A Madera codec with a SLIMbus audio interface is a device of its own on
+  that bus, beside the node on its control bus, which is described in
+  Documentation/devicetree/bindings/mfd/cirrus,madera.yaml. This node is
+  the codec's generic device on SLIMbus, device index 0.
+
+properties:
+  compatible:
+    const: slim1fa,6360 # CS47L35
+
+  reg:
+    items:
+      - items:
+          - const: 0
+            description: Device index, 0 for the generic device
+          - description: Instance
+
+required:
+  - compatible
+  - reg
+
+additionalProperties: false
+
+examples:
+  - |
+    slim {
+        #address-cells = <2>;
+        #size-cells = <0>;
+
+        codec@0,0 {
+            compatible = "slim1fa,6360";
+            reg = <0 0>;
+        };
+    };
diff --git a/MAINTAINERS b/MAINTAINERS
index 4ce4a9725d01..e706d4cf38b4 100644
--- a/MAINTAINERS
+++ b/MAINTAINERS
@@ -6591,6 +6591,7 @@ W:	https://github.com/CirrusLogic/linux-drivers/wiki
 T:	git https://github.com/CirrusLogic/linux-drivers.git
 F:	Documentation/devicetree/bindings/mfd/cirrus,madera.yaml
 F:	Documentation/devicetree/bindings/pinctrl/cirrus,madera.yaml
+F:	Documentation/devicetree/bindings/sound/cirrus,madera-slimbus.yaml
 F:	Documentation/devicetree/bindings/sound/cirrus,madera.yaml
 F:	drivers/gpio/gpio-madera*
 F:	drivers/irqchip/irq-madera*

-- 
2.56.1

