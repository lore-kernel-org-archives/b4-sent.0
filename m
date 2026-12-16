From: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
Date: Thu, 17 Dec 2026 02:30:16 +0530
Subject: [PATCH v3 07/16] ASoC: dt-bindings: nxp,tfa9865: Add TFA9873 and
 TFA9874
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261217-aries-audio-v3-7-d756b6ec56c3@yahoo.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797454810; l=2283;
 i=venkat.yadlapati@yahoo.com; s=20261023; h=from:subject:message-id;
 bh=lT/IVhaewGMXQiIrUMINg7eZO/6v0/hnX666oPiuIzU=;
 b=5mzlbuqubRqeIgmLRVkwuMVmWGTmwidpngXupuu+FVAO6GlUMlvgWkeCP+CHqFpIHXX/aq4Zf
 k8UnZ4QsrwIAUKuAJztmi/LntCqKF5bRFiwGr1pCVMmd979HGjLyBhC
X-Developer-Key: i=venkat.yadlapati@yahoo.com; a=ed25519;
 pk=e8KStCtEMvUP1Se/riB/KVnDAQFEVR2Dw2PcuA8/eME=
X-Endpoint-Received: by B4 Relay for venkat.yadlapati@yahoo.com/20261023 with auth_id=1303
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The TFA9873 and TFA9874 are mono class-D speaker amplifiers of the same
family as the TFA9865, with the same control interface and supplies.

Unlike the TFA9865 ones, their board settings come from an NXP container
file, which firmware-name can name.

Signed-off-by: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
---
 .../devicetree/bindings/sound/nxp,tfa9865.yaml     | 29 ++++++++++++++++++----
 1 file changed, 24 insertions(+), 5 deletions(-)

diff --git a/Documentation/devicetree/bindings/sound/nxp,tfa9865.yaml b/Documentation/devicetree/bindings/sound/nxp,tfa9865.yaml
index ff8fd35d9d10..6a7ccf7cb44d 100644
--- a/Documentation/devicetree/bindings/sound/nxp,tfa9865.yaml
+++ b/Documentation/devicetree/bindings/sound/nxp,tfa9865.yaml
@@ -4,22 +4,35 @@
 $id: http://devicetree.org/schemas/sound/nxp,tfa9865.yaml#
 $schema: http://devicetree.org/meta-schemas/core.yaml#
 
-title: NXP/Goodix TFA9865 Audio Amplifier
+title: NXP/Goodix TFA9865, TFA9873 and TFA9874 Audio Amplifiers
 
 maintainers:
   - Venkat Yadlapati <venkat.yadlapati@yahoo.com>
 
 description:
-  The TFA9865 is a mono class-D speaker amplifier with an integrated boost
-  converter and voltage/current sensing. It is controlled over I2C and
-  receives audio over I2S/TDM.
+  The TFA9865, TFA9873 and TFA9874 are mono class-D speaker amplifiers with
+  an integrated boost converter and voltage/current sensing, and no on-chip
+  DSP. They are controlled over I2C and receive audio over I2S/TDM. The
+  board specific settings of the TFA9873 and TFA9874 come from an NXP
+  container file.
 
 allOf:
   - $ref: dai-common.yaml#
+  - if:
+      properties:
+        compatible:
+          contains:
+            const: nxp,tfa9865
+    then:
+      properties:
+        firmware-name: false
 
 properties:
   compatible:
-    const: nxp,tfa9865
+    enum:
+      - nxp,tfa9865
+      - nxp,tfa9873
+      - nxp,tfa9874
 
   reg:
     maxItems: 1
@@ -33,6 +46,12 @@ properties:
   vddd-supply:
     description: Digital supply (1.8 V)
 
+  firmware-name:
+    maxItems: 1
+    description:
+      Name of the NXP container file holding the board settings, if not
+      tfa98xx.cnt.
+
   '#sound-dai-cells':
     const: 0
 

-- 
2.56.1

