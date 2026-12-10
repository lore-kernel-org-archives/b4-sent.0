From: Fabricio Akio <fabricioakio@gmail.com>
Date: Thu, 10 Dec 2026 13:32:10 -0300
Subject: [PATCH v2 3/7] ASoC: dt-bindings: cirrus,madera: Add the codec's
 SLIMbus device
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261210-madera-slimbus-v2-3-dab7c9fbcab1@gmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796920329; l=1856;
 i=fabricioakio@gmail.com; s=20260928; h=from:subject:message-id;
 bh=VXxAj2lMoq3u3CvU1MtyLQxPP01YQX35jJexUrIq2Ss=;
 b=2Is3WUyH9Cf0/Iiau3zS8QvDCST7AxOH35ngB0FhuZtF+phptd0sR8t3KPZAzMLHpLprZfKn9
 B+sZkMlS0FfD1Hg9nXBUKbg4dorVhtVjtviZi3RkbAgr9dSfJ6wQgcG
X-Developer-Key: i=fabricioakio@gmail.com; a=ed25519;
 pk=TlMUT8bPI/ZQzp2q24BIQTb2qSx/jdUTBlGEXIRCm54=
X-Endpoint-Received: by B4 Relay for fabricioakio@gmail.com/20260928 with auth_id=1076
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Madera codecs other than the CS47L15 have a SLIMbus audio interface
beside their control bus, and on SLIMbus the codec is a device of its
own. Add a phandle from the codec's node to it, for boards that connect
the interface, and refuse it on the CS47L15.

Signed-off-by: Fabricio Akio <fabricioakio@gmail.com>
---
v2: the property is refused on the CS47L15, which has no SLIMbus
interface.
---
 Documentation/devicetree/bindings/mfd/cirrus,madera.yaml   | 3 +++
 Documentation/devicetree/bindings/sound/cirrus,madera.yaml | 6 ++++++
 2 files changed, 9 insertions(+)

diff --git a/Documentation/devicetree/bindings/mfd/cirrus,madera.yaml b/Documentation/devicetree/bindings/mfd/cirrus,madera.yaml
index 68c75a517c92..214468fb4d75 100644
--- a/Documentation/devicetree/bindings/mfd/cirrus,madera.yaml
+++ b/Documentation/devicetree/bindings/mfd/cirrus,madera.yaml
@@ -104,6 +104,9 @@ allOf:
             enum:
               - cirrus,cs47l15
     then:
+      properties:
+        cirrus,slimbus-device: false
+
       required:
         - MICVDD-supply
     else:
diff --git a/Documentation/devicetree/bindings/sound/cirrus,madera.yaml b/Documentation/devicetree/bindings/sound/cirrus,madera.yaml
index 014d4eaa8793..23aa8c3fd4ca 100644
--- a/Documentation/devicetree/bindings/sound/cirrus,madera.yaml
+++ b/Documentation/devicetree/bindings/sound/cirrus,madera.yaml
@@ -31,6 +31,12 @@ properties:
       The first cell indicating the audio interface.
     const: 1
 
+  cirrus,slimbus-device:
+    description:
+      The codec's generic device on SLIMbus, device index 0, on a board
+      that connects the codec's SLIMbus audio interface.
+    $ref: /schemas/types.yaml#/definitions/phandle
+
   cirrus,inmode:
     description:
       A list of input mode settings for each input. A maximum

-- 
2.56.1

