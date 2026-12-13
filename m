From: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
Date: Sun, 13 Dec 2026 14:03:26 +0530
Subject: [PATCH] dt-bindings: watchdog: mediatek,mtk-wdt: Add MT6983
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-aries-wdt-v1-1-de94f8a6eba0@yahoo.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMyQ5AMBRG4VeRu9akrSF4FbEw/LgWSFtDIt5ds
 fySk3ORhWFYKoKLDHa2vMweKgyoHet5gODOm7TUqdIqEvWbi6NzQsmsgQTiJJfk+9Wg5/N7ldV
 vuzUTWvcO6L4fLHv6OW0AAAA=
X-Change-ID: 20261213-aries-wdt-108be0ee4590
To: Wim Van Sebroeck <wim@linux-watchdog.org>, 
 Guenter Roeck <linux@roeck-us.net>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>
Cc: linux-watchdog@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-mediatek@lists.infradead.org, phone-devel@vger.kernel.org, 
 Venkat Yadlapati <venkat.yadlapati@yahoo.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797150805; l=1054;
 i=venkat.yadlapati@yahoo.com; s=20261023; h=from:subject:message-id;
 bh=Raq3T9nrEYhCpF8htvut+Z6oRE9i5HVqiA2I3i3TgIo=;
 b=sHkAzdJov66PDI7TcYB/aWR48ofE6iH3Jab6K+uBbG5cGxPFgQjpG3wDJtHDoW47WgeUqUE5o
 2MbeoTOjkdlCTk0GGY3h4LsG4SbfihkCXdODfeHtIOwf/mhlWoev3l8
X-Developer-Key: i=venkat.yadlapati@yahoo.com; a=ed25519;
 pk=e8KStCtEMvUP1Se/riB/KVnDAQFEVR2Dw2PcuA8/eME=
X-Endpoint-Received: by B4 Relay for venkat.yadlapati@yahoo.com/20261023 with auth_id=1303
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The MT6983 (Dimensity 9000) watchdog is compatible with the MT6589 one.

Signed-off-by: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
---
 Documentation/devicetree/bindings/watchdog/mediatek,mtk-wdt.yaml | 1 +
 1 file changed, 1 insertion(+)

diff --git a/Documentation/devicetree/bindings/watchdog/mediatek,mtk-wdt.yaml b/Documentation/devicetree/bindings/watchdog/mediatek,mtk-wdt.yaml
index 55e687b4a6fa..f5840cf6657b 100644
--- a/Documentation/devicetree/bindings/watchdog/mediatek,mtk-wdt.yaml
+++ b/Documentation/devicetree/bindings/watchdog/mediatek,mtk-wdt.yaml
@@ -42,6 +42,7 @@ properties:
               - mediatek,mt2701-wdt
               - mediatek,mt6572-wdt
               - mediatek,mt6582-wdt
+              - mediatek,mt6983-wdt
               - mediatek,mt7622-wdt
               - mediatek,mt7623-wdt
               - mediatek,mt7629-wdt

---
base-commit: b9e6e52465c9671bf006314041a9f8fd5277f9b1
change-id: 20261213-aries-wdt-108be0ee4590

Best regards,
--  
Venkat Yadlapati <venkat.yadlapati@yahoo.com>

