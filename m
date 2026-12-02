From: Ben Grisdale <bengris32@protonmail.ch>
Date: Wed, 02 Dec 2026 19:13:07 +0000
Subject: [PATCH 1/2] dt-bindings: mmc: mtk-sd: Add MT6797 compatible
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261202-mt6797-msdc-support-v1-1-1e78263a95c2@protonmail.ch>
References: <20261202-mt6797-msdc-support-v1-0-1e78263a95c2@protonmail.ch>
In-Reply-To: <20261202-mt6797-msdc-support-v1-0-1e78263a95c2@protonmail.ch>
To: Chaotian Jing <chaotian.jing@mediatek.com>, 
 Ulf Hansson <ulfh@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 Wenbin Mei <wenbin.mei@mediatek.com>
Cc: linux-mmc@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-mediatek@lists.infradead.org, Ben Grisdale <bengris32@protonmail.ch>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796238801; l=1049;
 i=bengris32@protonmail.ch; s=20261018; h=from:subject:message-id;
 bh=osRt5MXHfbxeioozgNqs3o9Ne4QtnVw9+wtYB5bzJgo=;
 b=zbt9eHQaL9VEYtXM/YCMHbZWEdWWFW14/TB5sXs1+VyDP8f42eCyQvVikizKodKlINu24utb7
 2fQYkM0DDAIASruKdk/TWt/uPzaJO74Zpl9/GlPr6ZG+7HVmBOyOi0H
X-Developer-Key: i=bengris32@protonmail.ch; a=ed25519;
 pk=4ewFRC2yNph/tXokHVzIDlgOA9Hxecf1AlBuD4eOnaU=
X-Endpoint-Received: by B4 Relay for bengris32@protonmail.ch/20261018 with auth_id=1233
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add a new compatible string for MSDC on the MT6797 SoC.

Signed-off-by: Ben Grisdale <bengris32@protonmail.ch>
---
 Documentation/devicetree/bindings/mmc/mtk-sd.yaml | 2 ++
 1 file changed, 2 insertions(+)

diff --git a/Documentation/devicetree/bindings/mmc/mtk-sd.yaml b/Documentation/devicetree/bindings/mmc/mtk-sd.yaml
index 704d59360bcb..f2687a1f4812 100644
--- a/Documentation/devicetree/bindings/mmc/mtk-sd.yaml
+++ b/Documentation/devicetree/bindings/mmc/mtk-sd.yaml
@@ -19,6 +19,7 @@ properties:
           - mediatek,mt2712-mmc
           - mediatek,mt6779-mmc
           - mediatek,mt6795-mmc
+          - mediatek,mt6797-mmc
           - mediatek,mt7620-mmc
           - mediatek,mt7622-mmc
           - mediatek,mt7986-mmc
@@ -187,6 +188,7 @@ allOf:
             - mediatek,mt2701-mmc
             - mediatek,mt6779-mmc
             - mediatek,mt6795-mmc
+            - mediatek,mt6797-mmc
             - mediatek,mt7620-mmc
             - mediatek,mt7622-mmc
             - mediatek,mt7623-mmc

-- 
2.56.0

