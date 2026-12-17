From: Roman Vivchar <rva333@protonmail.com>
Date: Thu, 17 Dec 2026 15:30:58 +0200
Subject: [PATCH 1/4] dt-bindings: iio: accel: kionix,kx022a: allow SPI
 properties
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261217-6768-kx022-v1-1-490d0ccd4c57@protonmail.com>
References: <20261217-6768-kx022-v1-0-490d0ccd4c57@protonmail.com>
In-Reply-To: <20261217-6768-kx022-v1-0-490d0ccd4c57@protonmail.com>
To: Jonathan Cameron <jic23@kernel.org>, 
 David Lechner <dlechner@baylibre.com>, 
 =?utf-8?q?Nuno_S=C3=A1?= <nuno.sa@analog.com>, 
 Andy Shevchenko <andy@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Matti Vaittinen <mazziesaccount@gmail.com>
Cc: linux-iio@vger.kernel.org, devicetree@vger.kernel.org, 
 Roman Vivchar <rva333@protonmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797514361; l=889;
 i=rva333@protonmail.com; s=20260510; h=from:subject:message-id;
 bh=UvLWTy/AgBvtWHlWWWVfxG8QTYrY4bnQ0Id+J2NOGTc=;
 b=dLjLNKMMCOwmxOufWwdNdYJfBkQomuFlg5zJUfw2iVnIZF39os/KgPe648Ou5tTO0hURXahjZ
 TWXuIH17WlRDWmKfKSIp+ZmQkKoNAl5yn4/OTCfquiKAlBU4VMwbKre
X-Developer-Key: i=rva333@protonmail.com; a=ed25519;
 pk=zww/nWjBGoQ4POXCG0BV6fx2iuXK6jx77rsKPA5YK5Y=
X-Endpoint-Received: by B4 Relay for rva333@protonmail.com/20260510 with auth_id=777
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The description says that the chip can be accessed using SPI, but
currently properties like spi-max-frequency will fail the check. Add
support for them.

Signed-off-by: Roman Vivchar <rva333@protonmail.com>
---
 Documentation/devicetree/bindings/iio/accel/kionix,kx022a.yaml | 5 ++++-
 1 file changed, 4 insertions(+), 1 deletion(-)

diff --git a/Documentation/devicetree/bindings/iio/accel/kionix,kx022a.yaml b/Documentation/devicetree/bindings/iio/accel/kionix,kx022a.yaml
index f07c70e51c45..2e2b516c9e5f 100644
--- a/Documentation/devicetree/bindings/iio/accel/kionix,kx022a.yaml
+++ b/Documentation/devicetree/bindings/iio/accel/kionix,kx022a.yaml
@@ -50,7 +50,10 @@ required:
   - reg
   - interrupts
 
-additionalProperties: false
+allOf:
+  - $ref: /schemas/spi/spi-peripheral-props.yaml#
+
+unevaluatedProperties: false
 
 examples:
   - |

-- 
2.56.1

