From: Roman Vivchar <rva333@protonmail.com>
Date: Tue, 15 Dec 2026 21:54:00 +0200
Subject: [PATCH] dt-bindings: mmc: mtk-sd: add mt6572
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261215-6572-mmc-v1-1-70bebd084917@protonmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/6tWKk4tykwtVrJSqFYqSi3LLM7MzwNyDHUUlJIzE
 vPSU3UzU4B8JSMDIzNDI0NTXTNTcyPd3Nxk3UQLw0RjMyPLZEMTUyWg8oKi1LTMCrBR0bEQfnF
 pUlZqcglIv1JtLQC31Z6VbAAAAA==
X-Change-ID: 20261215-6572-mmc-a81a3629c145
To: Chaotian Jing <chaotian.jing@mediatek.com>, 
 Ulf Hansson <ulfh@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 Wenbin Mei <wenbin.mei@mediatek.com>
Cc: linux-mmc@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-mediatek@lists.infradead.org, Roman Vivchar <rva333@protonmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797364440; l=1736;
 i=rva333@protonmail.com; s=20260510; h=from:subject:message-id;
 bh=+cmjTcDbGU2bKD29312zZqi20hNeMFNPfFpX6uSOwtQ=;
 b=S83mlRdbAVZkF2XqVeY+gCEUhsPieiz34THkcaQnhx9W3o6WHVGDEBKjFTC+yAArsRaxVucCj
 yguX05yJ8FJCu3cmj7RwFU0FKsRyAD9TsQPFAcYsu3GjEUy2fxmfCO7
X-Developer-Key: i=rva333@protonmail.com; a=ed25519;
 pk=zww/nWjBGoQ4POXCG0BV6fx2iuXK6jx77rsKPA5YK5Y=
X-Endpoint-Received: by B4 Relay for rva333@protonmail.com/20260510 with auth_id=777
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add compatible string for the mt6572 MMC that is compatible with the
mt8135 IP, but doesn't have a source_cg clock input.

Signed-off-by: Roman Vivchar <rva333@protonmail.com>
---
This change was tested on Lenovo A369i and a few other devices. eMMC
successfully reached HS200 mode, while microSD also correctly
initialized in SDR104.
---
 Documentation/devicetree/bindings/mmc/mtk-sd.yaml | 19 +++++++++++++++++++
 1 file changed, 19 insertions(+)

diff --git a/Documentation/devicetree/bindings/mmc/mtk-sd.yaml b/Documentation/devicetree/bindings/mmc/mtk-sd.yaml
index f2687a1f4812..129a332c93b4 100644
--- a/Documentation/devicetree/bindings/mmc/mtk-sd.yaml
+++ b/Documentation/devicetree/bindings/mmc/mtk-sd.yaml
@@ -30,6 +30,9 @@ properties:
           - mediatek,mt8189-mmc
           - mediatek,mt8196-mmc
           - mediatek,mt8516-mmc
+      - items:
+          - const: mediatek,mt6572-mmc
+          - const: mediatek,mt8135-mmc
       - items:
           - const: mediatek,mt7623-mmc
           - const: mediatek,mt2701-mmc
@@ -257,6 +260,22 @@ allOf:
         reg:
           maxItems: 1
 
+  - if:
+      properties:
+        compatible:
+          contains:
+            const: mediatek,mt6572-mmc
+    then:
+      properties:
+        clocks:
+          items:
+            - description: source clock
+            - description: HCLK which used for host
+        clock-names:
+          items:
+            - const: source
+            - const: hclk
+
   - if:
       properties:
         compatible:

---
base-commit: c688a972baa90e00b3a1d0a58433cda484c885a9
change-id: 20261215-6572-mmc-a81a3629c145

Best regards,
--  
Roman Vivchar <rva333@protonmail.com>

