From: Fabricio Akio <fabricioakio@gmail.com>
Date: Sun, 06 Dec 2026 17:29:25 -0300
Subject: [PATCH 2/7] ASoC: dt-bindings: Add the SLIMbus device of the
 Cirrus Logic CS47L35
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261206-madera-slimbus-v1-2-0ac48aaacaff@gmail.com>
References: <20261206-madera-slimbus-v1-0-0ac48aaacaff@gmail.com>
In-Reply-To: <20261206-madera-slimbus-v1-0-0ac48aaacaff@gmail.com>
To: Liam Girdwood <lgirdwood@gmail.com>, Mark Brown <broonie@kernel.org>, 
 Jaroslav Kysela <perex@perex.cz>, Takashi Iwai <tiwai@suse.com>, 
 Charles Keepax <ckeepax@opensource.cirrus.com>, 
 Richard Fitzgerald <rf@opensource.cirrus.com>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, patches@opensource.cirrus.com, 
 David Rhodes <david.rhodes@cirrus.com>, 
 Srinivas Kandagatla <srini@kernel.org>
Cc: linux-sound@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-arm-msm@vger.kernel.org, 
 Fabricio Akio <fabricioakio@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796588965; l=2412;
 i=fabricioakio@gmail.com; s=20260928; h=from:subject:message-id;
 bh=1s3OQjO0Y4ttIYSsqCwIC+xTmcbR62nciRs8RW/BF/k=;
 b=uzDdHvne4u14mnIDI6JXG5U2vEns67N6wZPzEtgrYCpNYHw3HjZGnLglncRo3aXTAjWVV3ApO
 S5b/5IWgwIJB+kxMR+vZV/aY0Mpmmgm74w0GC3g01whUeYruVBwLrq2
X-Developer-Key: i=fabricioakio@gmail.com; a=ed25519;
 pk=TlMUT8bPI/ZQzp2q24BIQTb2qSx/jdUTBlGEXIRCm54=
X-Endpoint-Received: by B4 Relay for fabricioakio@gmail.com/20260928 with auth_id=1076
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A Madera codec with a SLIMbus audio interface is a device of its own on
that bus, beside the node on its control bus. Describe the one of the
CS47L35, which announces itself as manufacturer 0x01fa, product 0x6360:
its generic device, device index 0.

Signed-off-by: Fabricio Akio <fabricioakio@gmail.com>
---
 .../bindings/sound/cirrus,madera-slimbus.yaml      | 41 ++++++++++++++++++++++
 MAINTAINERS                                        |  1 +
 2 files changed, 42 insertions(+)

diff --git a/Documentation/devicetree/bindings/sound/cirrus,madera-slimbus.yaml b/Documentation/devicetree/bindings/sound/cirrus,madera-slimbus.yaml
new file mode 100644
index 000000000000..6dd4c828384d
--- /dev/null
+++ b/Documentation/devicetree/bindings/sound/cirrus,madera-slimbus.yaml
@@ -0,0 +1,41 @@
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
+    maxItems: 1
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
index bb36b126e531..9e07bb1072b5 100644
--- a/MAINTAINERS
+++ b/MAINTAINERS
@@ -6575,6 +6575,7 @@ W:	https://github.com/CirrusLogic/linux-drivers/wiki
 T:	git https://github.com/CirrusLogic/linux-drivers.git
 F:	Documentation/devicetree/bindings/mfd/cirrus,madera.yaml
 F:	Documentation/devicetree/bindings/pinctrl/cirrus,madera.yaml
+F:	Documentation/devicetree/bindings/sound/cirrus,madera-slimbus.yaml
 F:	Documentation/devicetree/bindings/sound/cirrus,madera.yaml
 F:	drivers/gpio/gpio-madera*
 F:	drivers/irqchip/irq-madera*

-- 
2.56.1

