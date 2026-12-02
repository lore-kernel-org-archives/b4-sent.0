From: Ben Grisdale <bengris32@protonmail.ch>
Date: Wed, 02 Dec 2026 16:47:01 +0000
Subject: [PATCH 3/4] dt-bindings: pinctrl: mediatek,mt6779-pinctrl: Add
 EINT registers
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261202-mt6797-pinctrl-improvements-v1-3-86e87235fcb8@protonmail.ch>
References: <20261202-mt6797-pinctrl-improvements-v1-0-86e87235fcb8@protonmail.ch>
In-Reply-To: <20261202-mt6797-pinctrl-improvements-v1-0-86e87235fcb8@protonmail.ch>
To: Sean Wang <sean.wang@kernel.org>, 
 Yassine Oudjana <y.oudjana@protonmail.com>, 
 Linus Walleij <linusw@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 Andy Teng <andy.teng@mediatek.com>
Cc: linux-mediatek@lists.infradead.org, linux-gpio@vger.kernel.org, 
 devicetree@vger.kernel.org, linux-kernel@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, 
 Ben Grisdale <bengris32@protonmail.ch>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796230032; l=1186;
 i=bengris32@protonmail.ch; s=20261018; h=from:subject:message-id;
 bh=VLVZWOCIB9YIe3oNrfe0VlTAQOdnt87mc1TlBV20RRA=;
 b=R8xdSEXfEAkIbtlZkP8pOW3X62NDuRBwXRgPOrHfuBOShmBwVl646YKaT7v4FNgisLEiQk5vk
 A6P+RPGTms5CxdE98r198d4+GkMSI+ysE94bSMAcfjxlmMqiU+UUP3/
X-Developer-Key: i=bengris32@protonmail.ch; a=ed25519;
 pk=4ewFRC2yNph/tXokHVzIDlgOA9Hxecf1AlBuD4eOnaU=
X-Endpoint-Received: by B4 Relay for bengris32@protonmail.ch/20261018 with auth_id=1233
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The MT6797 pin controller has an external interrupt controller (EINT),
like the other SoCs covered by this binding. Allow its register range to
be described as an optional sixth reg entry.

Signed-off-by: Ben Grisdale <bengris32@protonmail.ch>
---
 .../devicetree/bindings/pinctrl/mediatek,mt6779-pinctrl.yaml          | 4 +++-
 1 file changed, 3 insertions(+), 1 deletion(-)

diff --git a/Documentation/devicetree/bindings/pinctrl/mediatek,mt6779-pinctrl.yaml b/Documentation/devicetree/bindings/pinctrl/mediatek,mt6779-pinctrl.yaml
index 2d394c7f7341..57e1f4e832be 100644
--- a/Documentation/devicetree/bindings/pinctrl/mediatek,mt6779-pinctrl.yaml
+++ b/Documentation/devicetree/bindings/pinctrl/mediatek,mt6779-pinctrl.yaml
@@ -206,15 +206,17 @@ allOf:
       properties:
         reg:
           minItems: 5
-          maxItems: 5
+          maxItems: 6
 
         reg-names:
+          minItems: 5
           items:
             - const: gpio
             - const: iocfgl
             - const: iocfgb
             - const: iocfgr
             - const: iocfgt
+            - const: eint
 
       patternProperties:
         '-pins$':

-- 
2.56.0

