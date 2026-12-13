From: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
Date: Sun, 13 Dec 2026 14:03:50 +0530
Subject: [PATCH 2/3] dt-bindings: spmi: mtk,spmi-mtk-pmif: Add MT6983 and
 the RCS interrupt
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-aries-spmi-v1-2-1a034162f18d@yahoo.com>
References: <20261213-aries-spmi-v1-0-1a034162f18d@yahoo.com>
In-Reply-To: <20261213-aries-spmi-v1-0-1a034162f18d@yahoo.com>
To: Stephen Boyd <sboyd@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 Greg Kroah-Hartman <gregkh@linuxfoundation.org>, 
 =?utf-8?q?N=C3=ADcolas_F=2E_R=2E_A=2E_Prado?= <nfraprado@collabora.com>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Hsin-Hsiung Wang <hsin-hsiung.wang@mediatek.com>
Cc: linux-kernel@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-mediatek@lists.infradead.org, devicetree@vger.kernel.org, 
 phone-devel@vger.kernel.org, Venkat Yadlapati <venkat.yadlapati@yahoo.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797150829; l=1926;
 i=venkat.yadlapati@yahoo.com; s=20261023; h=from:subject:message-id;
 bh=YIQGJ/5ZWAYevEtXZJ+GfmKwLOGKv1ZcFHX+o4GHJJ8=;
 b=P1x5Tl+1ZmR99ihT0dDGqcLuCOVGaPlsAiLHn0PXCZmmL/vnaZyMG6v8Rphr1oBtULuVL0TEk
 9ATC5qBEMvFCChweDr6SMu3vpPNQylaTS2LE+64ZAieYmj1vSt7PUvg
X-Developer-Key: i=venkat.yadlapati@yahoo.com; a=ed25519;
 pk=e8KStCtEMvUP1Se/riB/KVnDAQFEVR2Dw2PcuA8/eME=
X-Endpoint-Received: by B4 Relay for venkat.yadlapati@yahoo.com/20261023 with auth_id=1303
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The MT6983 has a SPMI 2.0 controller compatible with the MT8195 one for
its register layout, with in addition the Request Capable Slave (RCS)
interrupt that the driver already supports: the slaves signal their
interrupts through it, and the controller acts as an interrupt
controller for them, with three cells (SID, interrupt number of the
slave and sense type).

Document the compatible, the RCS interrupt and the interrupt controller
properties, and require them on MT6983.

Signed-off-by: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
---
 .../bindings/spmi/mtk,spmi-mtk-pmif.yaml           | 26 ++++++++++++++++++++++
 1 file changed, 26 insertions(+)

diff --git a/Documentation/devicetree/bindings/spmi/mtk,spmi-mtk-pmif.yaml b/Documentation/devicetree/bindings/spmi/mtk,spmi-mtk-pmif.yaml
index dc61d88008a9..8f61a3b7cd26 100644
--- a/Documentation/devicetree/bindings/spmi/mtk,spmi-mtk-pmif.yaml
+++ b/Documentation/devicetree/bindings/spmi/mtk,spmi-mtk-pmif.yaml
@@ -21,6 +21,7 @@ properties:
     oneOf:
       - enum:
           - mediatek,mt6873-spmi
+          - mediatek,mt6983-spmi
           - mediatek,mt8195-spmi
       - items:
           - enum:
@@ -37,6 +38,19 @@ properties:
       - const: pmif
       - const: spmimst
 
+  interrupts:
+    maxItems: 1
+    description: Remote Control Slave (RCS) interrupt, only on SPMI 2.x controllers
+
+  interrupt-names:
+    items:
+      - const: rcs
+
+  interrupt-controller: true
+
+  '#interrupt-cells':
+    const: 3
+
   clocks:
     minItems: 3
     maxItems: 3
@@ -60,6 +74,18 @@ required:
   - clocks
   - clock-names
 
+if:
+  properties:
+    compatible:
+      contains:
+        const: mediatek,mt6983-spmi
+then:
+  required:
+    - interrupts
+    - interrupt-names
+    - interrupt-controller
+    - '#interrupt-cells'
+
 unevaluatedProperties: false
 
 examples:

-- 
2.56.1

