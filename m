From: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
Subject: [PATCH 0/6] Add raw camera capture for the MediaTek MT6983
Date: Sun, 13 Dec 2026 14:04:58 +0530
Message-Id: <20261213-aries-camera-v1-0-88d84cb310dc@yahoo.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMSQqAMBBE0atIrw1kAAleRVy0sdUWHEhUhJC7G
 3X5oOpHCOSZAtRFBE8XB97WDFUW4CZcRxLcZ4OWulJaGYHvXDhcyKOQaE2nejtIspAvu6eB7y/
 XtL/D2c3kjrcBKT37o9xpcAAAAA==
X-Change-ID: 20261213-aries-camera-0a83b1d8f0e8
To: Lee Jones <lee@kernel.org>, Pavel Machek <pavel@kernel.org>, 
 Griffin Kroah-Hartman <griffin@kroah.com>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Mauro Carvalho Chehab <mchehab@kernel.org>, 
 Sakari Ailus <sakari.ailus@linux.intel.com>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>
Cc: linux-leds@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-media@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, linux-mediatek@lists.infradead.org, 
 phone-devel@vger.kernel.org, Venkat Yadlapati <venkat.yadlapati@yahoo.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797150899; l=2196;
 i=venkat.yadlapati@yahoo.com; s=20261023; h=from:subject:message-id;
 bh=GK6KiUGUiihhX4rwcy6F9NN9jc8BxDvEYkW1ljgLJ4c=;
 b=7AaOQghcYZhVyIoDccC+KjF8hhFyMGRa3KaYe2am/sIyObH3YC7sHta3gmC4FsMO8Wxoo3qIb
 38KZ2Eia8CtA1YGNSvhMoO8+sLGS7NAi+M0/WyNKJs6XtLVPoy4eYsR
X-Developer-Key: i=venkat.yadlapati@yahoo.com; a=ed25519;
 pk=e8KStCtEMvUP1Se/riB/KVnDAQFEVR2Dw2PcuA8/eME=
X-Endpoint-Received: by B4 Relay for venkat.yadlapati@yahoo.com/20261023 with auth_id=1303
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Raw capture through the SENINF CSI-2 receivers and CAMSV DMA engines of
the MT6983 (Dimensity 9000), the HI1336 rear sensor and the AW36515
flash of the OnePlus Pad. The image signal processor isn't used.

I used an LLM-based coding assistant to help write and split these
patches. I reviewed every change and tested them on the OnePlus Pad.

Signed-off-by: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
---
Venkat Yadlapati (6):
      dt-bindings: leds: Add Awinic AW36515
      leds: flash: Add Awinic AW36515
      dt-bindings: media: i2c: Add SK Hynix HI1336
      media: i2c: Add SK Hynix HI1336
      dt-bindings: media: Add the MediaTek MT6983 SENINF and CAMSV
      media: mediatek: Add MT6983 raw camera capture

 .../devicetree/bindings/leds/awinic,aw36515.yaml   |   72 ++
 .../bindings/media/i2c/hynix,hi1336.yaml           |   73 ++
 .../bindings/media/mediatek,mt6983-camsv.yaml      |   68 ++
 .../bindings/media/mediatek,mt6983-seninf.yaml     |   85 ++
 MAINTAINERS                                        |   22 +
 drivers/leds/flash/Kconfig                         |   14 +
 drivers/leds/flash/Makefile                        |    1 +
 drivers/leds/flash/leds-aw36515.c                  |  392 ++++++++
 drivers/media/i2c/Kconfig                          |   11 +
 drivers/media/i2c/Makefile                         |    1 +
 drivers/media/i2c/hi1336-regs.h                    | 1026 +++++++++++++++++++
 drivers/media/i2c/hi1336.c                         |  470 +++++++++
 drivers/media/platform/mediatek/Kconfig            |    1 +
 drivers/media/platform/mediatek/Makefile           |    1 +
 drivers/media/platform/mediatek/isp7/Kconfig       |   14 +
 drivers/media/platform/mediatek/isp7/Makefile      |    3 +
 .../media/platform/mediatek/isp7/mtk-isp7-camsv.c  | 1036 ++++++++++++++++++++
 .../media/platform/mediatek/isp7/mtk-isp7-seninf.c |  395 ++++++++
 drivers/media/platform/mediatek/isp7/mtk-isp7.h    |   21 +
 19 files changed, 3706 insertions(+)
---
base-commit: b9e6e52465c9671bf006314041a9f8fd5277f9b1
change-id: 20261213-aries-camera-0a83b1d8f0e8

Best regards,
--  
Venkat Yadlapati <venkat.yadlapati@yahoo.com>

