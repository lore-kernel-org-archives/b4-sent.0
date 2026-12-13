From: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
Subject: [PATCH 0/5] thermal: mediatek: lvts: Add MT6983
Date: Sun, 13 Dec 2026 14:03:56 +0530
Message-Id: <20261213-aries-thermal-v1-0-0629a8ab2e4b@yahoo.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXM3QpAMBjG8VvRe2xloym3IgfDg1e+2pBa7t1w+
 Kvn+XtysAxHReTJ4mTH6xIg44iawSw9BLfBpBKlpZKpMO9c7APsbCYBk7fIVZpB1xQ+m0XH19c
 rq9/uqEc0+xuh+34AQ6CConEAAAA=
X-Change-ID: 20261213-aries-thermal-ea7de7234e6b
To: "Rafael J. Wysocki" <rafael@kernel.org>, 
 Daniel Lezcano <daniel.lezcano@kernel.org>, Zhang Rui <rui.zhang@intel.com>, 
 Lukasz Luba <lukasz.luba@arm.com>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 Balsam CHIHI <bchihi@baylibre.com>, Laxman Dewangan <ldewangan@nvidia.com>
Cc: linux-pm@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-mediatek@lists.infradead.org, phone-devel@vger.kernel.org, 
 Venkat Yadlapati <venkat.yadlapati@yahoo.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797150837; l=1398;
 i=venkat.yadlapati@yahoo.com; s=20261023; h=from:subject:message-id;
 bh=rxMN3q9tHhNZABW96GGPQ9dC9KsdjezVGb+g4ERpgdI=;
 b=lBUqyGIJ+IWbmCnV8HmwbzOFXSXcPWFKvBM4oDBay9xLGZv4t6wPe1ztkZtY9WKs+QJjwnE/l
 UVLGQbghje0DdKaU1cZdTzi/oZHEqE2v0Dqq71Pj7daD0MtK7Ttn/V3
X-Developer-Key: i=venkat.yadlapati@yahoo.com; a=ed25519;
 pk=e8KStCtEMvUP1Se/riB/KVnDAQFEVR2Dw2PcuA8/eME=
X-Endpoint-Received: by B4 Relay for venkat.yadlapati@yahoo.com/20261023 with auth_id=1303
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add the LVTS thermal sensors of the MediaTek MT6983 (Dimensity 9000).
Its sensors use different temperature factors and its controllers
have their own RC calibration data, so make both per sensor and per
controller first.

The generic ADC thermal binding also gets #io-channel-cells, for the
board NTCs read through the PMIC AUXADC.

I used an LLM-based coding assistant to help write and split these
patches. I reviewed every change and tested them on the OnePlus Pad.

Signed-off-by: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
---
Venkat Yadlapati (5):
      dt-bindings: thermal: mediatek: lvts: Add MT6983
      dt-bindings: thermal: generic-adc-thermal: Allow #io-channel-cells
      thermal: mediatek: lvts: Make the temperature factor per sensor
      thermal: mediatek: lvts: Support per controller RC calibration data
      thermal: mediatek: lvts: Add MT6983 support

 .../bindings/thermal/generic-adc-thermal.yaml      |   3 +
 .../bindings/thermal/mediatek,lvts-thermal.yaml    |   4 +
 drivers/thermal/mediatek/lvts_thermal.c            | 281 ++++++++++++++++++++-
 .../dt-bindings/thermal/mediatek,lvts-thermal.h    |  29 +++
 4 files changed, 308 insertions(+), 9 deletions(-)
---
base-commit: b9e6e52465c9671bf006314041a9f8fd5277f9b1
change-id: 20261213-aries-thermal-ea7de7234e6b

Best regards,
--  
Venkat Yadlapati <venkat.yadlapati@yahoo.com>

