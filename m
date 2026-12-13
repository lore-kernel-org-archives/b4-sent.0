From: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
Date: Sun, 13 Dec 2026 14:03:24 +0530
Subject: [PATCH] dt-bindings: spi: mediatek,spi-mt65xx: Add MT6983
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-aries-spi-v1-1-24fa14a70412@yahoo.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQ5AMBBA0avIrDXRIY24ilioDsYC6SAS6d21L
 F/y8x8Q8kwCTfaAp4uFtzVC5xkMc79OpNhFAxZoNOpS9SlXsrMig6Qr45zFGmK/exr5/l5t91t
 Ou9BwpAGE8ALoJ6dGbQAAAA==
X-Change-ID: 20261213-aries-spi-e62e146ddb28
To: Mark Brown <broonie@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 Leilk Liu <leilk.liu@mediatek.com>
Cc: linux-spi@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-mediatek@lists.infradead.org, phone-devel@vger.kernel.org, 
 Venkat Yadlapati <venkat.yadlapati@yahoo.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797150803; l=1018;
 i=venkat.yadlapati@yahoo.com; s=20261023; h=from:subject:message-id;
 bh=s7cWyXdoSDe0L7NC7RPX38GzWjQEXigVe9lIireqquU=;
 b=8pZrgthprz43Ra6L6p/JH/4NiDYgG6jaYtNmx14DnqCrhxuu8wzVKjYDNbgLhjHoW2ZpBin90
 pT1/NVMRKL4C4yFUnHhHReUH6j1/4X00Y5LkgALNovwTnEqs/b45KHI
X-Developer-Key: i=venkat.yadlapati@yahoo.com; a=ed25519;
 pk=e8KStCtEMvUP1Se/riB/KVnDAQFEVR2Dw2PcuA8/eME=
X-Endpoint-Received: by B4 Relay for venkat.yadlapati@yahoo.com/20261023 with auth_id=1303
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The MT6983 (Dimensity 9000) SPI controllers are compatible with the
MT6991 ones.

Signed-off-by: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
---
 Documentation/devicetree/bindings/spi/mediatek,spi-mt65xx.yaml | 1 +
 1 file changed, 1 insertion(+)

diff --git a/Documentation/devicetree/bindings/spi/mediatek,spi-mt65xx.yaml b/Documentation/devicetree/bindings/spi/mediatek,spi-mt65xx.yaml
index 34e83374527c..1dd52db7246a 100644
--- a/Documentation/devicetree/bindings/spi/mediatek,spi-mt65xx.yaml
+++ b/Documentation/devicetree/bindings/spi/mediatek,spi-mt65xx.yaml
@@ -41,6 +41,7 @@ properties:
           - const: mediatek,spi-ipm
       - items:
           - enum:
+              - mediatek,mt6983-spi
               - mediatek,mt8189-spi
               - mediatek,mt8196-spi
           - const: mediatek,mt6991-spi

---
base-commit: b9e6e52465c9671bf006314041a9f8fd5277f9b1
change-id: 20261213-aries-spi-e62e146ddb28

Best regards,
--  
Venkat Yadlapati <venkat.yadlapati@yahoo.com>

