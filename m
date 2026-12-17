From: Roman Vivchar <rva333@protonmail.com>
Subject: [PATCH 0/4] iio: accel: kx022a: add support for KX120-1089
Date: Thu, 17 Dec 2026 15:30:57 +0200
Message-Id: <20261217-6768-kx022-v1-0-490d0ccd4c57@protonmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQ5AMBBA0avIrDXRQYuriAU1GBKkRSTi7orlW
 /x/gSPL5KAILrB0sONl9pBhAGao554Et96AESqJUgulVSamM0IUeZtSnBmtk1qBD1ZLHZ/frKx
 +u70ZyWzvAe77AQDiiy5uAAAA
X-Change-ID: 20261217-6768-kx022-9d5e38c774a6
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797514361; l=1391;
 i=rva333@protonmail.com; s=20260510; h=from:subject:message-id;
 bh=iGyoDgORx26e70ZtRKDaBw5SNqZWzJCNTXti+Ezy5FI=;
 b=BcqE8ovI++Emv3fDvM0yViuXAzTMj+1eFvsh2FAEXdS3ZN2KGKfwpiZZih1JcsMgB0MfHuBI7
 T5BU0waMN9xAzx37eoFRbXTU7Fvx7ykQc11KPUB8YEf8yCTadcNW32D
X-Developer-Key: i=rva333@protonmail.com; a=ed25519;
 pk=zww/nWjBGoQ4POXCG0BV6fx2iuXK6jx77rsKPA5YK5Y=
X-Endpoint-Received: by B4 Relay for rva333@protonmail.com/20260510 with auth_id=777
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This patch series adds support for KX120-1089 accelerometer found in
Realme C3 phone.

It appears to be KX122-1037 sibling with unknown differences due to lack
of public datasheet. Register map is based on the KX122 datasheet [1],
while chip ID and register compatibility were verified against vendor
firmware.

Based on next-20261215 tag.

[1] https://fscdn.rohm.com/kionix/en/datasheet/KX122-1037-Specifications-Rev-6.0.pdf

Signed-off-by: Roman Vivchar <rva333@protonmail.com>
---
Roman Vivchar (4):
      dt-bindings: iio: accel: kionix,kx022a: allow SPI properties
      dt-bindings: iio: accel: kionix,kx022a: add KX120-1089
      iio: accel: kx022a: support per-chip ODR mapping and watermark callbacks
      iio: accel: kx022a: add KX120-1089 support

 .../bindings/iio/accel/kionix,kx022a.yaml          |  16 ++-
 drivers/iio/accel/Kconfig                          |   4 +-
 drivers/iio/accel/kionix-kx022a-i2c.c              |   2 +
 drivers/iio/accel/kionix-kx022a-spi.c              |   2 +
 drivers/iio/accel/kionix-kx022a.c                  | 153 ++++++++++++++++++---
 drivers/iio/accel/kionix-kx022a.h                  |  10 ++
 6 files changed, 163 insertions(+), 24 deletions(-)
---
base-commit: 25e3826fd0e2526f64bf8b664a2da5ea970c2ef0
change-id: 20261217-6768-kx022-9d5e38c774a6

Best regards,
--  
Roman Vivchar <rva333@protonmail.com>

