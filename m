From: Roman Vivchar <rva333@protonmail.com>
Date: Wed, 02 Dec 2026 20:11:46 +0200
Subject: [PATCH 1/3] dt-bindings: memory-controllers: mediatek,smi-larb:
 add mt6797
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261202-6797-smi-v1-1-993ac3c36b8e@protonmail.com>
References: <20261202-6797-smi-v1-0-993ac3c36b8e@protonmail.com>
In-Reply-To: <20261202-6797-smi-v1-0-993ac3c36b8e@protonmail.com>
To: Yong Wu <yong.wu@mediatek.com>, Krzysztof Kozlowski <krzk@kernel.org>, 
 Rob Herring <robh@kernel.org>, Conor Dooley <conor+dt@kernel.org>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>
Cc: linux-mediatek@lists.infradead.org, linux-kernel@vger.kernel.org, 
 devicetree@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 Roman Vivchar <rva333@protonmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796235251; l=974;
 i=rva333@protonmail.com; s=20260510; h=from:subject:message-id;
 bh=3EmKZic9dvhjqyZDaP6rNxdOHlg9BJCI3fFwV5DGWhQ=;
 b=Q/iForSTgwTzxemUmeB7NrQGGej3mcNsYzNiaZakTQrBIWnUtvakSHUS2Iexm3vyxDoDDw1La
 bqvCMQYGll5AxiNyi3SDYsuZu3uztq15746Z7lnsJw034oE7bvyHxhO
X-Developer-Key: i=rva333@protonmail.com; a=ed25519;
 pk=zww/nWjBGoQ4POXCG0BV6fx2iuXK6jx77rsKPA5YK5Y=
X-Endpoint-Received: by B4 Relay for rva333@protonmail.com/20260510 with auth_id=777
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add compatible string for the mt6797 SMI LARB that is compatible with
the mt8167.

Signed-off-by: Roman Vivchar <rva333@protonmail.com>
---
 .../devicetree/bindings/memory-controllers/mediatek,smi-larb.yaml     | 4 ++++
 1 file changed, 4 insertions(+)

diff --git a/Documentation/devicetree/bindings/memory-controllers/mediatek,smi-larb.yaml b/Documentation/devicetree/bindings/memory-controllers/mediatek,smi-larb.yaml
index 79ef73e52c5d..fbccb1bea277 100644
--- a/Documentation/devicetree/bindings/memory-controllers/mediatek,smi-larb.yaml
+++ b/Documentation/devicetree/bindings/memory-controllers/mediatek,smi-larb.yaml
@@ -31,6 +31,10 @@ properties:
           - mediatek,mt8192-smi-larb
           - mediatek,mt8195-smi-larb
 
+      - items:
+          - const: mediatek,mt6797-smi-larb
+          - const: mediatek,mt8167-smi-larb
+
       - description: for mt7623
         items:
           - const: mediatek,mt7623-smi-larb

-- 
2.56.1

