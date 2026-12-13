From: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
Date: Sun, 13 Dec 2026 14:04:53 +0530
Subject: [PATCH 1/6] dt-bindings: mailbox: mediatek,mt8196-vcp-mbox: Add
 MT6983
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-aries-scp-v1-1-c971ecd4f07f@yahoo.com>
References: <20261213-aries-scp-v1-0-c971ecd4f07f@yahoo.com>
In-Reply-To: <20261213-aries-scp-v1-0-c971ecd4f07f@yahoo.com>
To: Jassi Brar <jassisinghbrar@gmail.com>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 Jjian Zhou <Jjian.Zhou@mediatek.com>, Jonathan Cameron <jic23@kernel.org>, 
 David Lechner <dlechner@baylibre.com>, 
 =?utf-8?q?Nuno_S=C3=A1?= <nuno.sa@analog.com>, 
 Andy Shevchenko <andy@kernel.org>
Cc: linux-kernel@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, linux-mediatek@lists.infradead.org, 
 linux-iio@vger.kernel.org, phone-devel@vger.kernel.org, 
 Venkat Yadlapati <venkat.yadlapati@yahoo.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797150893; l=1391;
 i=venkat.yadlapati@yahoo.com; s=20261023; h=from:subject:message-id;
 bh=7/25fpu641KzlgGBOsYcnLMblBaRK4Rs6V54sHOqZIc=;
 b=vPGGY+qZEIedOu+K5dkPQ+bmm1dRQG4fKaQMllInywlTTEgZc/KdaITqqr2fED/eLfG5C0E2j
 mz7nkVFnSHXCWxB61R6oX0k+TnuRM135lfbYB17UiFZgmfcO+cNC2lq
X-Developer-Key: i=venkat.yadlapati@yahoo.com; a=ed25519;
 pk=e8KStCtEMvUP1Se/riB/KVnDAQFEVR2Dw2PcuA8/eME=
X-Endpoint-Received: by B4 Relay for venkat.yadlapati@yahoo.com/20261023 with auth_id=1303
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The MT6983 (Dimensity 9000) has the same mailbox as the MT8196 VCP in
front of its SCP and its VCP. Add both, with the MT8196 fallback.

Signed-off-by: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
---
 .../devicetree/bindings/mailbox/mediatek,mt8196-vcp-mbox.yaml | 11 ++++++++---
 1 file changed, 8 insertions(+), 3 deletions(-)

diff --git a/Documentation/devicetree/bindings/mailbox/mediatek,mt8196-vcp-mbox.yaml b/Documentation/devicetree/bindings/mailbox/mediatek,mt8196-vcp-mbox.yaml
index 7b1c5165e64e..c6b358397c27 100644
--- a/Documentation/devicetree/bindings/mailbox/mediatek,mt8196-vcp-mbox.yaml
+++ b/Documentation/devicetree/bindings/mailbox/mediatek,mt8196-vcp-mbox.yaml
@@ -4,7 +4,7 @@
 $id: http://devicetree.org/schemas/mailbox/mediatek,mt8196-vcp-mbox.yaml#
 $schema: http://devicetree.org/meta-schemas/core.yaml#
 
-title: MediaTek Video Companion Processor (VCP) mailbox
+title: MediaTek SCP and VCP mailbox
 
 maintainers:
   - Jjian Zhou <Jjian.Zhou@mediatek.com>
@@ -16,8 +16,13 @@ description:
 
 properties:
   compatible:
-    enum:
-      - mediatek,mt8196-vcp-mbox
+    oneOf:
+      - items:
+          - enum:
+              - mediatek,mt6983-scp-mbox
+              - mediatek,mt6983-vcp-mbox
+          - const: mediatek,mt8196-vcp-mbox
+      - const: mediatek,mt8196-vcp-mbox
 
   reg:
     maxItems: 1

-- 
2.56.1

