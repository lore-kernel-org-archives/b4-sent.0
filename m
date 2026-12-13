From: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
Date: Sun, 13 Dec 2026 14:03:16 +0530
Subject: [PATCH] dt-bindings: mfd: syscon: Add MediaTek MT6983 VLPCFG
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-aries-syscon-v1-1-c0fb226016d3@yahoo.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMyw5AMBCF4VeRWWuildTlVcSi2sFYlHQQIt5ds
 fySc/4LGAMhQ51cEHAnptlHyDQBOxo/oCAXDSpTWiqZC/POBZ9sZy90ljvZVUVpsIR4WQL2dHy
 5pv3NWzehXd8G3PcDqg0kt3AAAAA=
X-Change-ID: 20261213-aries-syscon-603d1b978ae8
To: Lee Jones <lee@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>
Cc: mfd@lists.linux.dev, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-mediatek@lists.infradead.org, phone-devel@vger.kernel.org, 
 Venkat Yadlapati <venkat.yadlapati@yahoo.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797150795; l=1218;
 i=venkat.yadlapati@yahoo.com; s=20261023; h=from:subject:message-id;
 bh=YcRd2y06/iZAI4sd2L4KJAmk1IZiE5owHW3+/qIa3X4=;
 b=p04+9kAGc8GQd8s2k/V25lv3LvisCBYlfIPzqVY3ikdnHGiNa7HNOLWPjD6/rja1gLyCaFfP5
 vhK2djdDxoADVSaylvGK73PR/RfXYRWV8o3GYnDTkek3460wpZNHGvq
X-Developer-Key: i=venkat.yadlapati@yahoo.com; a=ed25519;
 pk=e8KStCtEMvUP1Se/riB/KVnDAQFEVR2Dw2PcuA8/eME=
X-Endpoint-Received: by B4 Relay for venkat.yadlapati@yahoo.com/20261023 with auth_id=1303
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The VLPCFG block of the MT6983 (Dimensity 9000) contains, among other
miscellaneous controls of the always-on VLP domain, the bus protection
registers used by the power controller for the VCP domain.

Add its compatible to the list of plain syscons.

Signed-off-by: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
---
 Documentation/devicetree/bindings/mfd/syscon.yaml | 1 +
 1 file changed, 1 insertion(+)

diff --git a/Documentation/devicetree/bindings/mfd/syscon.yaml b/Documentation/devicetree/bindings/mfd/syscon.yaml
index c8bf46035913..b33205cdc720 100644
--- a/Documentation/devicetree/bindings/mfd/syscon.yaml
+++ b/Documentation/devicetree/bindings/mfd/syscon.yaml
@@ -92,6 +92,7 @@ properties:
               - mediatek,mt2701-pctl-a-syscfg
               - mediatek,mt2712-pctl-a-syscfg
               - mediatek,mt6397-pctl-pmic-syscfg
+              - mediatek,mt6983-vlpcfg
               - mediatek,mt7981-topmisc
               - mediatek,mt7988-topmisc
               - mediatek,mt8135-pctl-a-syscfg

---
base-commit: b9e6e52465c9671bf006314041a9f8fd5277f9b1
change-id: 20261213-aries-syscon-603d1b978ae8

Best regards,
--  
Venkat Yadlapati <venkat.yadlapati@yahoo.com>

