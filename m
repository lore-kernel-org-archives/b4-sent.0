From: Ben Grisdale <bengris32@protonmail.ch>
Date: Mon, 21 Dec 2026 12:13:37 +0000
Subject: [PATCH v2 4/5] dt-bindings: thermal: mediatek,thermal: Add MT6797
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261221-mt6797-thermal-support-v2-4-3ba853f2f264@protonmail.ch>
References: <20261221-mt6797-thermal-support-v2-0-3ba853f2f264@protonmail.ch>
In-Reply-To: <20261221-mt6797-thermal-support-v2-0-3ba853f2f264@protonmail.ch>
To: "Rafael J. Wysocki" <rafael@kernel.org>, 
 Daniel Lezcano <daniel.lezcano@kernel.org>, Zhang Rui <rui.zhang@intel.com>, 
 Lukasz Luba <lukasz.luba@arm.com>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Sascha Hauer <s.hauer@pengutronix.de>, 
 Henry Yen <henry.yen@mediatek.com>
Cc: Roman Vivchar <rva333@protonmail.com>, linux-pm@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-mediatek@lists.infradead.org, devicetree@vger.kernel.org, 
 Ben Grisdale <bengris32@protonmail.ch>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797855223; l=885;
 i=bengris32@protonmail.ch; s=20261018; h=from:subject:message-id;
 bh=4BTHy/f39B/pyrHXHQFI4shBkDlGab3YCAYlcBm/tdk=;
 b=J2WjqYMShxlm0nWH73znMz3/Exsv0uaqcVJO4fMT0WGHNNG+tBhBJ6YRqCvnXZEapVDBX6vaU
 Hdkk6QrJZRiBgZAdLcqXfAPJNYLXLSigQukfiWPvIgdM81mQ1sSqAiB
X-Developer-Key: i=bengris32@protonmail.ch; a=ed25519;
 pk=4ewFRC2yNph/tXokHVzIDlgOA9Hxecf1AlBuD4eOnaU=
X-Endpoint-Received: by B4 Relay for bengris32@protonmail.ch/20261018 with auth_id=1233
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Roman Vivchar <rva333@protonmail.com>

Add a compatible string for the mt6797 SoC.

Signed-off-by: Roman Vivchar <rva333@protonmail.com>
Signed-off-by: Ben Grisdale <bengris32@protonmail.ch>
---
 Documentation/devicetree/bindings/thermal/mediatek,thermal.yaml | 1 +
 1 file changed, 1 insertion(+)

diff --git a/Documentation/devicetree/bindings/thermal/mediatek,thermal.yaml b/Documentation/devicetree/bindings/thermal/mediatek,thermal.yaml
index 7bd0955e6d04..9f85d37d925a 100644
--- a/Documentation/devicetree/bindings/thermal/mediatek,thermal.yaml
+++ b/Documentation/devicetree/bindings/thermal/mediatek,thermal.yaml
@@ -24,6 +24,7 @@ properties:
       - enum:
           - mediatek,mt2701-thermal
           - mediatek,mt2712-thermal
+          - mediatek,mt6797-thermal
           - mediatek,mt7622-thermal
           - mediatek,mt7986-thermal
           - mediatek,mt8173-thermal

-- 
2.56.1

