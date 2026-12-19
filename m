From: Roman Vivchar <rva333@protonmail.com>
Date: Sat, 19 Dec 2026 17:04:57 +0200
Subject: [PATCH 1/4] dt-bindings: iio: adc: mediatek,mt2701-auxadc: Add
 support for calibration
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261219-6768-adc-v1-1-6f05e5eb6d37@protonmail.com>
References: <20261219-6768-adc-v1-0-6f05e5eb6d37@protonmail.com>
In-Reply-To: <20261219-6768-adc-v1-0-6f05e5eb6d37@protonmail.com>
To: Jonathan Cameron <jic23@kernel.org>, 
 David Lechner <dlechner@baylibre.com>, 
 =?utf-8?q?Nuno_S=C3=A1?= <nuno.sa@analog.com>, 
 Andy Shevchenko <andy@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 Zhiyong Tao <zhiyong.tao@mediatek.com>
Cc: linux-iio@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-mediatek@lists.infradead.org, Roman Vivchar <rva333@protonmail.com>, 
 Ben Grisdale <bengris32@protonmail.ch>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797692758; l=1448;
 i=rva333@protonmail.com; s=20260510; h=from:subject:message-id;
 bh=ZUl33UmBp5XUfyD/O4oqcdi0M4mq20frwNYaJlyaXu4=;
 b=xBetmNRlYqQhzQGMskQeiP5HnwM6qWVHLNVEk3Mbw0AvLdHoHTYvmUxNF0UNBLqztWzXuU1rr
 XjBbX618bUPA748IQ7jUyQjDloP7jtGox8HtsUZAI7sD4a+aFXx4/s+
X-Developer-Key: i=rva333@protonmail.com; a=ed25519;
 pk=zww/nWjBGoQ4POXCG0BV6fx2iuXK6jx77rsKPA5YK5Y=
X-Endpoint-Received: by B4 Relay for rva333@protonmail.com/20260510 with auth_id=777
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Ben Grisdale <bengris32@protonmail.ch>

Document nvmem-cells property that provides calibration data on SoCs
compatible with the mt6765 auxadc.

Signed-off-by: Ben Grisdale <bengris32@protonmail.ch>
[rva333: drop nvmem-cell-names, add nvmem-cells bounds, reword commit]
Signed-off-by: Roman Vivchar <rva333@protonmail.com>
---
 .../bindings/iio/adc/mediatek,mt2701-auxadc.yaml       | 18 +++++++++++++++++-
 1 file changed, 17 insertions(+), 1 deletion(-)

diff --git a/Documentation/devicetree/bindings/iio/adc/mediatek,mt2701-auxadc.yaml b/Documentation/devicetree/bindings/iio/adc/mediatek,mt2701-auxadc.yaml
index 750e1e837fb8..7ca7a8cdce51 100644
--- a/Documentation/devicetree/bindings/iio/adc/mediatek,mt2701-auxadc.yaml
+++ b/Documentation/devicetree/bindings/iio/adc/mediatek,mt2701-auxadc.yaml
@@ -60,7 +60,10 @@ properties:
   "#io-channel-cells":
     const: 1
 
-additionalProperties: false
+  nvmem-cells:
+    maxItems: 1
+    description:
+      Phandle to the NVMEM cell containing the AUXADC calibration data.
 
 required:
   - compatible
@@ -69,6 +72,19 @@ required:
   - clock-names
   - "#io-channel-cells"
 
+allOf:
+  - if:
+      not:
+        properties:
+          compatible:
+            contains:
+              const: mediatek,mt6765-auxadc
+    then:
+      properties:
+        nvmem-cells: false
+
+additionalProperties: false
+
 examples:
   - |
     #include <dt-bindings/clock/mt8183-clk.h>

-- 
2.56.1

