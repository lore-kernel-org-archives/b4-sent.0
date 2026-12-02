From: Ben Grisdale <bengris32@protonmail.ch>
Date: Wed, 02 Dec 2026 16:46:59 +0000
Subject: [PATCH 1/4] dt-bindings: pinctrl: mediatek,mt6779-pinctrl: Fix
 MT6797 drive strengths
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261202-mt6797-pinctrl-improvements-v1-1-86e87235fcb8@protonmail.ch>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796230032; l=937;
 i=bengris32@protonmail.ch; s=20261018; h=from:subject:message-id;
 bh=pFT25F36L6TuzhAa3cZKmQ4gagQT2ijh0awZp30XDRI=;
 b=sKvUNg7nt0uJO1DgQbwuqGHsOTiVvyz09d8jWbaNuRgDfwTp1mVznj7DSWE/FyRA4zDPs4GSF
 X8ZKJvHnjZcDsTzbAR3QhlNzyx71l6nxrvnq66cfvV5j8E72YJ1v80E
X-Developer-Key: i=bengris32@protonmail.ch; a=ed25519;
 pk=4ewFRC2yNph/tXokHVzIDlgOA9Hxecf1AlBuD4eOnaU=
X-Endpoint-Received: by B4 Relay for bengris32@protonmail.ch/20261018 with auth_id=1233
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

MT6797 pins support 2/4/6/8mA, 4/8/12/16mA or 2-16mA (in 2mA steps) drive
strength, depending on the pin. Allow 6, 10 and 14mA.

Signed-off-by: Ben Grisdale <bengris32@protonmail.ch>
---
 Documentation/devicetree/bindings/pinctrl/mediatek,mt6779-pinctrl.yaml | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/Documentation/devicetree/bindings/pinctrl/mediatek,mt6779-pinctrl.yaml b/Documentation/devicetree/bindings/pinctrl/mediatek,mt6779-pinctrl.yaml
index 5b61da80da8b..2d394c7f7341 100644
--- a/Documentation/devicetree/bindings/pinctrl/mediatek,mt6779-pinctrl.yaml
+++ b/Documentation/devicetree/bindings/pinctrl/mediatek,mt6779-pinctrl.yaml
@@ -222,7 +222,7 @@ allOf:
             '^pins':
               properties:
                 drive-strength:
-                  enum: [2, 4, 8, 12, 16]
+                  enum: [2, 4, 6, 8, 10, 12, 14, 16]
 
   - if:
       properties:

-- 
2.56.0

