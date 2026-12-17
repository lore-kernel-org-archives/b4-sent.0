From: Roman Vivchar <rva333@protonmail.com>
Date: Thu, 17 Dec 2026 15:30:59 +0200
Subject: [PATCH 2/4] dt-bindings: iio: accel: kionix,kx022a: add KX120-1089
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261217-6768-kx022-v1-2-490d0ccd4c57@protonmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797514361; l=1915;
 i=rva333@protonmail.com; s=20260510; h=from:subject:message-id;
 bh=NDyzDRpYMNCrX82eK+uRLuC++wR2lwuNuSvGtfyIVsk=;
 b=ipBSTQJkbYMfkW9nsapKZWeeyKgRVNWoYtzafrZXpkkl4HOV9Fkvzqoc7QS0KWkD5nm2aA6dO
 K2E0efarro4DKwZINZbDbL0u1Vbg1I+h5p5HBAtmGoIXTVdp0+O901O
X-Developer-Key: i=rva333@protonmail.com; a=ed25519;
 pk=zww/nWjBGoQ4POXCG0BV6fx2iuXK6jx77rsKPA5YK5Y=
X-Endpoint-Received: by B4 Relay for rva333@protonmail.com/20260510 with auth_id=777
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

KX120-1089 is an accelerometer supporting +/- 2G, 4G and 8G ranges with
2048-byte FIFO, found in smartphones such as Realme C3. Add compatible
string for it.

Signed-off-by: Roman Vivchar <rva333@protonmail.com>
---
 .../devicetree/bindings/iio/accel/kionix,kx022a.yaml          | 11 ++++++-----
 1 file changed, 6 insertions(+), 5 deletions(-)

diff --git a/Documentation/devicetree/bindings/iio/accel/kionix,kx022a.yaml b/Documentation/devicetree/bindings/iio/accel/kionix,kx022a.yaml
index 2e2b516c9e5f..76c191cda2d8 100644
--- a/Documentation/devicetree/bindings/iio/accel/kionix,kx022a.yaml
+++ b/Documentation/devicetree/bindings/iio/accel/kionix,kx022a.yaml
@@ -4,22 +4,23 @@
 $id: http://devicetree.org/schemas/iio/accel/kionix,kx022a.yaml#
 $schema: http://devicetree.org/meta-schemas/core.yaml#
 
-title: ROHM/Kionix KX022A, KX132/134-1211 and KX132/134ACR-LBZ Accelerometers
+title: ROHM/Kionix KX022A, KX120-1089, KX132/134-1211 and KX132/134ACR-LBZ Accelerometers
 
 maintainers:
   - Matti Vaittinen <mazziesaccount@gmail.com>
 
 description: |
   KX022A, KX132ACR-LBZ and KX132-1211 are 3-axis accelerometers supporting
-  +/- 2G, 4G, 8G and 16G ranges. The KX134ACR-LBZ and KX134-1211 support
-  +/- 8G, 16G, 32G and 64G. All the sensors also have variable output
-  data-rates and a hardware-fifo buffering. These accelerometers can be
-  accessed either via I2C or SPI.
+  +/- 2G, 4G, 8G and 16G ranges. The KX120-1089 supports +/- 2G, 4G and 8G,
+  while KX134ACR-LBZ and KX134-1211 support +/- 8G, 16G, 32G and 64G. All the
+  sensors also have variable output data-rates and a hardware-fifo buffering.
+  These accelerometers can be accessed either via I2C or SPI.
 
 properties:
   compatible:
     enum:
       - kionix,kx022a
+      - kionix,kx120-1089
       - kionix,kx132-1211
       - kionix,kx134-1211
       - rohm,kx132acr-lbz

-- 
2.56.1

