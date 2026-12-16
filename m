From: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
Date: Thu, 17 Dec 2026 02:30:15 +0530
Subject: [PATCH v3 06/16] ASoC: dt-bindings: Add MediaTek MT6338
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261217-aries-audio-v3-6-d756b6ec56c3@yahoo.com>
References: <20261217-aries-audio-v3-0-d756b6ec56c3@yahoo.com>
In-Reply-To: <20261217-aries-audio-v3-0-d756b6ec56c3@yahoo.com>
To: Liam Girdwood <lgirdwood@gmail.com>, Mark Brown <broonie@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 Jiaxin Yu <jiaxin.yu@mediatek.com>, Shane Chien <shane.chien@mediatek.com>, 
 Chen-Yu Tsai <wenst@chromium.org>, Jaroslav Kysela <perex@perex.cz>, 
 Takashi Iwai <tiwai@suse.com>, bui duc phuc <phucduc.bui@gmail.com>, 
 Philipp Zabel <p.zabel@pengutronix.de>
Cc: linux-sound@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-mediatek@lists.infradead.org, phone-devel@vger.kernel.org, 
 David Heidelberg <david@ixit.cz>, Stephan Gerhold <stephan@gerhold.net>, 
 Venkat Yadlapati <venkat.yadlapati@yahoo.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797454810; l=2144;
 i=venkat.yadlapati@yahoo.com; s=20261023; h=from:subject:message-id;
 bh=ma2eZQIcVmGrZxdl+bemrL3fMZWkht9OP9dtWkDng1I=;
 b=S4xQ+TQt6SIwsEP9SBe3OvF7KNJlZ9C7U/mt6S/WdYLrzD7BlmsGmc0mD0scXeuzD65QvZXpo
 Qp7XR7HbbYyB2HR5ubUOyt9mUSOACZKRMItLWxNBOZcrBiyn4WKwZQw
X-Developer-Key: i=venkat.yadlapati@yahoo.com; a=ed25519;
 pk=e8KStCtEMvUP1Se/riB/KVnDAQFEVR2Dw2PcuA8/eME=
X-Endpoint-Received: by B4 Relay for venkat.yadlapati@yahoo.com/20261023 with auth_id=1303
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add the MT6338 audio codec found on MT6983 (Dimensity 9000) boards. It
is controlled over I2C, and returns its analog microphone inputs to the
AFE of the SoC over MTKAIF.

Signed-off-by: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
---
 .../devicetree/bindings/sound/mediatek,mt6338.yaml | 61 ++++++++++++++++++++++
 1 file changed, 61 insertions(+)

diff --git a/Documentation/devicetree/bindings/sound/mediatek,mt6338.yaml b/Documentation/devicetree/bindings/sound/mediatek,mt6338.yaml
new file mode 100644
index 000000000000..f60da7e199d2
--- /dev/null
+++ b/Documentation/devicetree/bindings/sound/mediatek,mt6338.yaml
@@ -0,0 +1,61 @@
+# SPDX-License-Identifier: (GPL-2.0-only OR BSD-2-Clause)
+%YAML 1.2
+---
+$id: http://devicetree.org/schemas/sound/mediatek,mt6338.yaml#
+$schema: http://devicetree.org/meta-schemas/core.yaml#
+
+title: MediaTek MT6338 Audio Codec
+
+maintainers:
+  - Venkat Yadlapati <venkat.yadlapati@yahoo.com>
+
+description:
+  The MT6338 is an audio codec controlled over I2C, found on boards with
+  the MediaTek Dimensity 9000 (MT6983). Its analog microphone inputs are
+  returned to the AFE of the SoC over the MTKAIF interface.
+
+allOf:
+  - $ref: dai-common.yaml#
+
+properties:
+  compatible:
+    const: mediatek,mt6338
+
+  reg:
+    maxItems: 1
+
+  clocks:
+    items:
+      - description: 26 MHz audio reference clock
+
+  '#sound-dai-cells':
+    const: 0
+
+  mediatek,micbias0-microvolt:
+    description: Output voltage of microphone bias 0.
+    enum: [1700000, 1800000, 1900000, 2000000,
+           2100000, 2500000, 2600000, 2700000]
+    default: 1700000
+
+required:
+  - compatible
+  - reg
+  - clocks
+  - '#sound-dai-cells'
+
+unevaluatedProperties: false
+
+examples:
+  - |
+    i2c {
+        #address-cells = <1>;
+        #size-cells = <0>;
+
+        audio-codec@6b {
+            compatible = "mediatek,mt6338";
+            reg = <0x6b>;
+            clocks = <&audio_xo>;
+            #sound-dai-cells = <0>;
+            mediatek,micbias0-microvolt = <2700000>;
+        };
+    };

-- 
2.56.1

