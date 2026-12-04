From: Fabricio Akio <fabricioakio@gmail.com>
Date: Thu, 03 Dec 2026 22:30:06 -0300
Subject: [PATCH] dt-bindings: mfd: cirrus,madera: Reference the SPI
 peripheral properties
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261203-madera-spi-props-v1-1-5a1d8e3d5289@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQqDMBBA0avIrB3QiE3wKuIijdN2CtUwo1II3
 t2oy7f4P4GSMCl0RQKhjZXnKaMuCwgfP70JecwGU5lHbaoGf34k8aiRMcocFV3rrAvWWUsBcha
 FXvy/lv1wW9fnl8JyfmDfD+Zc/Hh0AAAA
X-Change-ID: 20261203-madera-spi-props-85878c7877ec
To: Charles Keepax <ckeepax@opensource.cirrus.com>, 
 Richard Fitzgerald <rf@opensource.cirrus.com>, Lee Jones <lee@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, patches@opensource.cirrus.com
Cc: linux-sound@vger.kernel.org, mfd@lists.linux.dev, 
 devicetree@vger.kernel.org, Fabricio Akio <fabricioakio@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796347806; l=1642;
 i=fabricioakio@gmail.com; s=20260928; h=from:subject:message-id;
 bh=Vi6hozFIgQMaEYzuCJSLCdexxuXJCp2ZH56rznsIS9g=;
 b=3VjrW2NGOZ1cArZaffP0JdX+MNFmPl2y1BPOQb0Jex6hUIAN+o3U13PBc1qJ7uBUApJJxlo50
 XwOPMHFXUsvAl0iZI7gA7knFi/wUnt7aPQX1+dn3ozXsMmpEIXI+avN
X-Developer-Key: i=fabricioakio@gmail.com; a=ed25519;
 pk=TlMUT8bPI/ZQzp2q24BIQTb2qSx/jdUTBlGEXIRCm54=
X-Endpoint-Received: by B4 Relay for fabricioakio@gmail.com/20260928 with auth_id=1076
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The Madera codecs sit on SPI or I2C. On an SPI bus the node carries
spi-max-frequency, which the schema rejects:

  codec@0 (cirrus,cs47l35): Unevaluated properties are not allowed
  ('spi-max-frequency' was unexpected)

Reference spi-peripheral-props.yaml, as wlf,arizona.yaml does for the
Arizona codecs.

Fixes: 2cb80529811b ("mfd: madera: Move binding over to dtschema")
Signed-off-by: Fabricio Akio <fabricioakio@gmail.com>
---
No board in mainline has a Madera codec on SPI. Found with the board
file of a Motorola Moto X4, not in mainline yet; the vendor's node for
it, on SPI with spi-max-frequency:
https://github.com/LineageOS/android_kernel_motorola_msm8998/blob/ce9ea8f125c7302ae9b2fec84f23a69271e957c3/arch/arm/boot/dts/qcom/sdm660-moto-audio.dtsi#L235-L256
---
 Documentation/devicetree/bindings/mfd/cirrus,madera.yaml | 1 +
 1 file changed, 1 insertion(+)

diff --git a/Documentation/devicetree/bindings/mfd/cirrus,madera.yaml b/Documentation/devicetree/bindings/mfd/cirrus,madera.yaml
index 68c75a517c92..d7103c1357d0 100644
--- a/Documentation/devicetree/bindings/mfd/cirrus,madera.yaml
+++ b/Documentation/devicetree/bindings/mfd/cirrus,madera.yaml
@@ -23,6 +23,7 @@ allOf:
   - $ref: /schemas/pinctrl/cirrus,madera.yaml#
   - $ref: /schemas/regulator/wlf,arizona.yaml#
   - $ref: /schemas/sound/cirrus,madera.yaml#
+  - $ref: /schemas/spi/spi-peripheral-props.yaml#
   - if:
       properties:
         compatible:

---
base-commit: 799dd936553182df5770dde7f38d94c8337df75a
change-id: 20261203-madera-spi-props-85878c7877ec

Best regards,
--  
Fabricio Akio <fabricioakio@gmail.com>

