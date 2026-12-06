From: Fabricio Akio <fabricioakio@gmail.com>
Date: Sun, 06 Dec 2026 17:29:26 -0300
Subject: [PATCH 3/7] ASoC: dt-bindings: cirrus,madera: Add the codec's
 SLIMbus device
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261206-madera-slimbus-v1-3-0ac48aaacaff@gmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796588965; l=1163;
 i=fabricioakio@gmail.com; s=20260928; h=from:subject:message-id;
 bh=N9l04U+EwHxI0m2/vP4DwAvPfKV1Nn9OiY6n9ODoKeg=;
 b=53zdLHVdvzfReV28s42qOsGp7w2vyA7LZmG2gkLodb9X4OR7yQp4Hey8CNvqn+A1orsIPLTLe
 +kWPawbhFBbDd+MoyB1Xo1hzl/NdgLRIke7C5cd+PJ7zxLtVrmixjYX
X-Developer-Key: i=fabricioakio@gmail.com; a=ed25519;
 pk=TlMUT8bPI/ZQzp2q24BIQTb2qSx/jdUTBlGEXIRCm54=
X-Endpoint-Received: by B4 Relay for fabricioakio@gmail.com/20260928 with auth_id=1076
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Madera codecs other than the CS47L15 have a SLIMbus audio interface
beside their control bus, and on SLIMbus the codec is a device of its
own. Add a phandle from the codec's node to it, for boards that connect
the interface.

Signed-off-by: Fabricio Akio <fabricioakio@gmail.com>
---
 Documentation/devicetree/bindings/sound/cirrus,madera.yaml | 6 ++++++
 1 file changed, 6 insertions(+)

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

