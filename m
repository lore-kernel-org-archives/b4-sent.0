From: Roman Vivchar <rva333@protonmail.com>
Date: Wed, 16 Dec 2026 22:31:12 +0200
Subject: [PATCH 1/3] dt-bindings: mfd: mediatek,mt8195-scpsys: add mt6768
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261216-6768-pd-v1-1-290fc3556bfb@protonmail.com>
References: <20261216-6768-pd-v1-0-290fc3556bfb@protonmail.com>
In-Reply-To: <20261216-6768-pd-v1-0-290fc3556bfb@protonmail.com>
To: Lee Jones <lee@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 Ulf Hansson <ulfh@kernel.org>
Cc: mfd@lists.linux.dev, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-mediatek@lists.infradead.org, Matthias Brugger <mbrugger@suse.com>, 
 linux-pm@vger.kernel.org, Roman Vivchar <rva333@protonmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797453089; l=789;
 i=rva333@protonmail.com; s=20260510; h=from:subject:message-id;
 bh=VNUXTb2zQQpa31fAV80eMHUGXyHl7Yek5FfsOQ36Rc4=;
 b=viPZbvfZEiXpu9daNvyfvsMEkUZWK2CpJsPxBLCqFxVxwCQtinJb4vNJvtj3DattrriGqt0NM
 JTBnTC9z9YmDjnhBwM5bzHC9G9MKyuz5Ex//6w+fSQOgua8O8XHiqrF
X-Developer-Key: i=rva333@protonmail.com; a=ed25519;
 pk=zww/nWjBGoQ4POXCG0BV6fx2iuXK6jx77rsKPA5YK5Y=
X-Endpoint-Received: by B4 Relay for rva333@protonmail.com/20260510 with auth_id=777
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add a compatible string for the mt6768 SoC.

Signed-off-by: Roman Vivchar <rva333@protonmail.com>
---
 Documentation/devicetree/bindings/mfd/mediatek,mt8195-scpsys.yaml | 1 +
 1 file changed, 1 insertion(+)

diff --git a/Documentation/devicetree/bindings/mfd/mediatek,mt8195-scpsys.yaml b/Documentation/devicetree/bindings/mfd/mediatek,mt8195-scpsys.yaml
index 9f073d0c28ef..1b0305feaa76 100644
--- a/Documentation/devicetree/bindings/mfd/mediatek,mt8195-scpsys.yaml
+++ b/Documentation/devicetree/bindings/mfd/mediatek,mt8195-scpsys.yaml
@@ -19,6 +19,7 @@ properties:
   compatible:
     items:
       - enum:
+          - mediatek,mt6768-scpsys
           - mediatek,mt6795-scpsys
           - mediatek,mt6893-scpsys
           - mediatek,mt8167-scpsys

-- 
2.56.1

