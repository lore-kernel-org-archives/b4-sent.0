From: Roman Vivchar <rva333@protonmail.com>
Date: Sat, 19 Dec 2026 17:04:58 +0200
Subject: [PATCH 2/4] dt-bindings: iio: adc: mediatek,mt2701-auxadc: add
 mt6768
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261219-6768-adc-v1-2-6f05e5eb6d37@protonmail.com>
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
 linux-mediatek@lists.infradead.org, Roman Vivchar <rva333@protonmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797692758; l=966;
 i=rva333@protonmail.com; s=20260510; h=from:subject:message-id;
 bh=AaXBoF77QZkuNGvn5XzDWSJw9Ye8diSKfmSAQ3lZsgY=;
 b=cYNmdGqPmXrMA7QWC+esDBtbFAWzysvyRqfY35Z3ZjXTynxXJQfmdZWuCf8p9zhSI4iNyRSbm
 UAH6bx1ol4fChpcc7X5pYmggWcOpkkJYZKAB7ag2Hi/6YKszUEQOXRJ
X-Developer-Key: i=rva333@protonmail.com; a=ed25519;
 pk=zww/nWjBGoQ4POXCG0BV6fx2iuXK6jx77rsKPA5YK5Y=
X-Endpoint-Received: by B4 Relay for rva333@protonmail.com/20260510 with auth_id=777
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add a compatible string for mt6768 auxadc that is compatible with
mt6765 IP.

Signed-off-by: Roman Vivchar <rva333@protonmail.com>
---
 Documentation/devicetree/bindings/iio/adc/mediatek,mt2701-auxadc.yaml | 4 ++++
 1 file changed, 4 insertions(+)

diff --git a/Documentation/devicetree/bindings/iio/adc/mediatek,mt2701-auxadc.yaml b/Documentation/devicetree/bindings/iio/adc/mediatek,mt2701-auxadc.yaml
index 7ca7a8cdce51..a5533643ed8a 100644
--- a/Documentation/devicetree/bindings/iio/adc/mediatek,mt2701-auxadc.yaml
+++ b/Documentation/devicetree/bindings/iio/adc/mediatek,mt2701-auxadc.yaml
@@ -28,6 +28,10 @@ properties:
           - mediatek,mt7622-auxadc
           - mediatek,mt7986-auxadc
           - mediatek,mt8173-auxadc
+      - items:
+          - enum:
+              - mediatek,mt6768-auxadc
+          - const: mediatek,mt6765-auxadc
       - items:
           - enum:
               - mediatek,mt7623-auxadc

-- 
2.56.1

