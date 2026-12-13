From: Ben Grisdale <bengris32@protonmail.ch>
Subject: [PATCH 0/5] pmdomain: mediatek: Move MT6797 to the new power
 domains driver
Date: Sun, 13 Dec 2026 15:26:08 +0000
Message-Id: <20261213-mt6797-power-domains-v1-0-2bb5854f6ed2@protonmail.ch>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMywrCMBBG4Vcps3bAjCWlvoq4iOlfHaFJydQLl
 L67UZff4pyVDEVhdGxWKniqaU4VbtdQvIV0BetQTbIX78QJT4vv+o7n/ELhIU9BkzHGKAit79u
 Dp5rOBaO+f9vT+W97XO6Iy/dF2/YBT0UjyXgAAAA=
X-Change-ID: 20261212-mt6797-power-domains-efc2ea469436
To: Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 Lee Jones <lee@kernel.org>, Ulf Hansson <ulfh@kernel.org>
Cc: Matthias Brugger <mbrugger@suse.com>, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-mediatek@lists.infradead.org, mfd@lists.linux.dev, 
 linux-pm@vger.kernel.org, Ben Grisdale <bengris32@protonmail.ch>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797175583; l=1839;
 i=bengris32@protonmail.ch; s=20261018; h=from:subject:message-id;
 bh=t/h98J5PnPX0oeh8AMOwLFRi0KyzmAaSWJEDkRVNVxk=;
 b=Ejrka9D2YETrvC1+xQ6GKL1WxQo0SAj8v7mfefkcA4/iBqKxKv/3yB5XRHFcAh+a5Zbfk+iRj
 aa+9tfgfTJoCzIOYlwdP8Ny03OGTaebL/fQR++hO9zY79JUg5TToqwq
X-Developer-Key: i=bengris32@protonmail.ch; a=ed25519;
 pk=4ewFRC2yNph/tXokHVzIDlgOA9Hxecf1AlBuD4eOnaU=
X-Endpoint-Received: by B4 Relay for bengris32@protonmail.ch/20261018 with auth_id=1233
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This series moves MT6797 from the legacy mtk-scpsys driver to the
mtk-pm-domains driver, and adds the MFG and MFG_COREx power domains,
which the legacy mtk-scpsys driver did not support on this SoC.

Existing device trees will keep working as the mtk-scpsys driver
still matches the mediatek,mt6797-scpsys compatible with the older
single node definition. The binding now only documents the new syscon
and power-controller definitions, as was previously done for MT8173.

The MFG domains are kept off by default for now, as they need the
VGPU and GPU SRAM supplies, which will be added in a later series
together with their regulators.

This series has been tested on a 96boards Helio X20 development board.

Signed-off-by: Ben Grisdale <bengris32@protonmail.ch>
---
Ben Grisdale (5):
      dt-bindings: power: Add MediaTek MT6797 power domain controller
      dt-bindings: mfd: mediatek,mt8195-scpsys: Add mediatek,mt6797-scpsys
      pmdomain: mediatek: Support separate SRAM control registers
      pmdomain: mediatek: Add support for MT6797
      arm64: dts: mediatek: mt6797: Switch to the new power domain binding

 .../bindings/mfd/mediatek,mt8195-scpsys.yaml       |   1 +
 .../bindings/power/mediatek,mt2701-scpsys.yaml     |  17 ---
 .../bindings/power/mediatek,power-controller.yaml  |   1 +
 arch/arm64/boot/dts/mediatek/mt6797.dtsi           |  99 +++++++++++-
 drivers/pmdomain/mediatek/mt6797-pm-domains.h      | 170 +++++++++++++++++++++
 drivers/pmdomain/mediatek/mtk-pm-domains.c         |  21 ++-
 drivers/pmdomain/mediatek/mtk-pm-domains.h         |   6 +
 7 files changed, 284 insertions(+), 31 deletions(-)
---
base-commit: b9e6e52465c9671bf006314041a9f8fd5277f9b1
change-id: 20261212-mt6797-power-domains-efc2ea469436

Best regards,
--  
Ben Grisdale <bengris32@protonmail.ch>

