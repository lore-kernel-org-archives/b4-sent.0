From: Joseph Morse <still_@mailum.com>
Date: Sat, 02 Jan 2027 03:21:30 -0500
Subject: [PATCH] ASoC: dt-bindings: nxp,uda1334: convert to DT schema
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270102-dt-yaml-uda1334-v1-1-95de11ec182c@mailum.com>
X-B4-Tracking: v=1; b=H4sIAImzOGsC/6tWKk4tykwtVrJSqFYqSi3LLM7MzwNyDHUUlJIzE
 vPSU3UzU4B8JSMDI3MDQwMj3ZQS3crE3Bzd0pREQ2NjE91kQ2Mz02TTNPNUy0QloK6CotS0zAq
 widGxtbUAHB/pfGEAAAA=
X-Change-ID: 20270102-dt-yaml-uda1334-c1365c5f7e9a
To: Liam Girdwood <lgirdwood@gmail.com>, Mark Brown <broonie@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Andra Danciu <andradanciu1997@gmail.com>
Cc: linux-sound@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Joseph Morse <still_@mailum.com>
X-Mailer: b4 0.14.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798878137; l=2821;
 i=still_@mailum.com; h=from:subject:message-id;
 bh=bEVpR6Sxhr30NTO44AFwMekFLhugripzJnNPIgv+N2U=;
 b=Cp1/1YtIdd9s+aZbwR98+HEHSzIOE2A6IgJ+f1GDejyKcixttC466Ar+78BZcA5ZDduQF7Kc0
 suf7xPn6MaHAtJc1FoCfc4rZHEfDfS+keieE2mteg1GCivM3ZZygmpG
X-Developer-Key: i=still_@mailum.com; a=ed25519;
 pk=d7bcGc+qnTDxWd1aJoR3V3NFdLQI+2CPCFcfY0+641o=
X-Endpoint-Received: by B4 Relay for still_@mailum.com/default with auth_id=2077
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Rewrite the UDA1334 audio CODEC binding from plain text to YAML schema
so dt_binding_check can validate it automatically instead of relying on
manual reading.

Signed-off-by: Joseph Morse <still_@mailum.com>
---
 .../devicetree/bindings/sound/nxp,uda1334.yaml     | 49 ++++++++++++++++++++++
 .../devicetree/bindings/sound/uda1334.txt          | 17 --------
 2 files changed, 49 insertions(+), 17 deletions(-)

diff --git a/Documentation/devicetree/bindings/sound/nxp,uda1334.yaml b/Documentation/devicetree/bindings/sound/nxp,uda1334.yaml
new file mode 100644
index 0000000000000000000000000000000000000000..25daa8ca6124b3bb725c203ee9f315e02b473ac6
--- /dev/null
+++ b/Documentation/devicetree/bindings/sound/nxp,uda1334.yaml
@@ -0,0 +1,49 @@
+# SPDX-License-Identifier: (GPL-2.0-only OR BSD-2-Clause)
+%YAML 1.2
+---
+$id: http://devicetree.org/schemas/sound/nxp,uda1334.yaml#
+$schema: http://devicetree.org/meta-schemas/core.yaml#
+
+title: NXP UDA1334 Audio CODEC
+
+maintainers:
+  - Andra Danciu <andradanciu1997@gmail.com>
+
+description:
+  The NXP UDA1334 is a low-power audio DAC controlled via simple GPIO pins
+  for mute and de-emphasis settings.
+
+properties:
+  compatible:
+    const: nxp,uda1334
+
+  nxp,mute-gpios:
+    description: GPIO specifier for the MUTE pin.
+    maxItems: 1
+
+  nxp,deemph-gpios:
+    description: GPIO specifier for the De-emphasis pin.
+    maxItems: 1
+
+  "#sound-dai-cells":
+    const: 0
+
+required:
+  - compatible
+  - nxp,mute-gpios
+  - nxp,deemph-gpios
+
+allOf:
+  - $ref: dai-common.yaml#
+
+additionalProperties: false
+
+examples:
+  - |
+    #include <dt-bindings/gpio/gpio.h>
+
+    audio-codec {
+        compatible = "nxp,uda1334";
+        nxp,mute-gpios = <&gpio1 8 GPIO_ACTIVE_LOW>;
+        nxp,deemph-gpios = <&gpio3 3 GPIO_ACTIVE_LOW>;
+    };
diff --git a/Documentation/devicetree/bindings/sound/uda1334.txt b/Documentation/devicetree/bindings/sound/uda1334.txt
deleted file mode 100644
index f64071b25e8d271f764cd6c419bc21085ea3766c..0000000000000000000000000000000000000000
--- a/Documentation/devicetree/bindings/sound/uda1334.txt
+++ /dev/null
@@ -1,17 +0,0 @@
-UDA1334 audio CODEC
-
-This device uses simple GPIO pins for controlling codec settings.
-
-Required properties:
-
-  - compatible : "nxp,uda1334"
-  - nxp,mute-gpios: a GPIO spec for the MUTE pin.
-  - nxp,deemph-gpios: a GPIO spec for the De-emphasis pin
-
-Example:
-
-uda1334: audio-codec {
-	compatible = "nxp,uda1334";
-	nxp,mute-gpios = <&gpio1 8 GPIO_ACTIVE_LOW>;
-	nxp,deemph-gpios = <&gpio3 3 GPIO_ACTIVE_LOW>;
-};

---
base-commit: 7fb701e686ca2395cb196a473617499557d0e56c
change-id: 20270102-dt-yaml-uda1334-c1365c5f7e9a

Abra cadabra,
-- 
Joseph Morse <still_@mailum.com>

