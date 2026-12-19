From: Roman Vivchar <rva333@protonmail.com>
Subject: [PATCH 0/4] iio: adc: mt6577_auxadc: modernize driver, add efuse
 calibration and mt6768
Date: Sat, 19 Dec 2026 17:04:56 +0200
Message-Id: <20261219-6768-adc-v1-0-6f05e5eb6d37@protonmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMywqAIBCF4VeRWSfkgHZ5lWhhNtW0sNCKIHr3r
 JYf/OdcECkwRajFBYEOjrz4BJUJcJP1I0nukwFzNApVIU1hSml7JwfSaDFXttIVpHwNNPD5XTX
 t77h3M7nt3cN9P2qjv5ZsAAAA
X-Change-ID: 20261217-6768-adc-fe52a201a959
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797692758; l=1196;
 i=rva333@protonmail.com; s=20260510; h=from:subject:message-id;
 bh=66PtIHGWlhSeqYVv9aQlQEfbFPBB1wFtXMHptgL4XmY=;
 b=VwgM93QVjeJG/zMjY9tyTaTIAdH2YsdWxr3gcC7sl5VjCh3fuYmRfAPY3yz5NqAe9Cj7bHKdI
 bk1g7pbtU7uCtjGz1a3E09uHwaMtiWTj9OBF+sYcGCWEWto9EC1719s
X-Developer-Key: i=rva333@protonmail.com; a=ed25519;
 pk=zww/nWjBGoQ4POXCG0BV6fx2iuXK6jx77rsKPA5YK5Y=
X-Endpoint-Received: by B4 Relay for rva333@protonmail.com/20260510 with auth_id=777
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This patch series refactors mt6577 auxadc driver to use modern kernel
APIs like devm_* and guard(). It also adds calibration for mt6765-compatible
AuxADCs for better results. While thermal driver already has calibration,
it applies only to SoC-wide thermal. MediaTek boards routinely have
external board NTCs connected to this ADC. This change helps to provide
better thermal reporting on such boards.

Tested on Xiaomi Redmi Note 9 and Realme C3.

Signed-off-by: Roman Vivchar <rva333@protonmail.com>
---
Ben Grisdale (2):
      dt-bindings: iio: adc: mediatek,mt2701-auxadc: Add support for calibration
      iio: adc: mt6577_auxadc: Add efuse calibration support

Roman Vivchar (2):
      dt-bindings: iio: adc: mediatek,mt2701-auxadc: add mt6768
      iio: adc: mt6577_auxadc: convert driver to modern APIs

 .../bindings/iio/adc/mediatek,mt2701-auxadc.yaml   |  22 ++++-
 drivers/iio/adc/mt6577_auxadc.c                    | 110 +++++++++++++++------
 2 files changed, 103 insertions(+), 29 deletions(-)
---
base-commit: 25e3826fd0e2526f64bf8b664a2da5ea970c2ef0
change-id: 20261217-6768-adc-fe52a201a959

Best regards,
--  
Roman Vivchar <rva333@protonmail.com>

