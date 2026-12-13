From: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
Subject: [PATCH 00/11] Add the MediaTek MT6375 subPMIC
Date: Sun, 13 Dec 2026 14:04:23 +0530
Message-Id: <20261213-aries-mt6375-v1-0-ec9d2d66f980@yahoo.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMywqAIBCF4VeJWSc0Vga9SrQwnWqCLmhFIL17V
 ssPzvkDeHJMHuokgKOTPa9LBKYJmFEvAwm20SAzqVBiLvQ7F/Ou8qoUplJYoLSGeoR42Rz1fH2
 5pv3tj24is78NuO8Hd48SPHAAAAA=
X-Change-ID: 20261213-aries-mt6375-c761412dcef1
To: Sebastian Reichel <sre@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 Chunfeng Yun <chunfeng.yun@mediatek.com>, 
 Greg Kroah-Hartman <gregkh@linuxfoundation.org>, Lee Jones <lee@kernel.org>, 
 Jonathan Cameron <jic23@kernel.org>, David Lechner <dlechner@baylibre.com>, 
 =?utf-8?q?Nuno_S=C3=A1?= <nuno.sa@analog.com>, 
 Andy Shevchenko <andy@kernel.org>, 
 Badhri Jagan Sridharan <badhri@google.com>, 
 Heikki Krogerus <heikki.krogerus@linux.intel.com>, 
 Liam Girdwood <lgirdwood@gmail.com>, Mark Brown <broonie@kernel.org>
Cc: linux-pm@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-mediatek@lists.infradead.org, linux-usb@vger.kernel.org, 
 mfd@lists.linux.dev, linux-iio@vger.kernel.org, phone-devel@vger.kernel.org, 
 Venkat Yadlapati <venkat.yadlapati@yahoo.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797150863; l=3125;
 i=venkat.yadlapati@yahoo.com; s=20261023; h=from:subject:message-id;
 bh=hxzhcqh7+7k1jO698GMZ9sOY3AsixWDwWU0r48bQhFM=;
 b=5ybvixGCmc6LWvRYkF6vtOmirUElfmMlqdWl6elx5yLoBFacfiOn0L/6z4j34keS6Fu0hR9Gc
 llbOPvzhb2ZBK4Q3/xB5FBK0p2shOSgYC/yVvRe7veWDESIIjfGzv/H
X-Developer-Key: i=venkat.yadlapati@yahoo.com; a=ed25519;
 pk=e8KStCtEMvUP1Se/riB/KVnDAQFEVR2Dw2PcuA8/eME=
X-Endpoint-Received: by B4 Relay for venkat.yadlapati@yahoo.com/20261023 with auth_id=1303
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The MT6375 is the charger and USB Type-C companion PMIC of MediaTek
MT6983 boards such as the OnePlus Pad: buck charger, fuel gauge, ADC and
TCPC with BC1.2 detection. Add bindings and drivers for them, and let
TCPM run BC1.2 detection through the port controller.

The Type-C driver (last patch) uses PHY_USB_DEVICE_BC12, added by
"phy: mediatek: xsphy: Add a BC1.2 detection submode" in the MT6983 USB
series sent at the same time. The other patches don't depend on it.

Tested on the OnePlus Pad: charging, the battery level and the Type-C
port in gadget mode.

I used an LLM-based coding assistant to help write and split these
patches. I reviewed every change and tested them on the OnePlus Pad.

Signed-off-by: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
---
Venkat Yadlapati (11):
      dt-bindings: power: supply: Add MediaTek MT6375 charger
      dt-bindings: power: supply: Add MediaTek MT6375 fuel gauge
      dt-bindings: usb: Add MediaTek MT6375 Type-C port controller
      dt-bindings: mfd: Add MediaTek MT6375 SubPMIC
      mfd: Add MediaTek MT6375 SubPMIC
      iio: adc: Add MediaTek MT6375 ADC
      power: supply: Add MediaTek MT6375 charger
      power: supply: Add MediaTek MT6375 fuel gauge
      usb: typec: tcpm: Support BC1.2 charger detection
      usb: typec: tcpci: Pass the BC1.2 operations through
      usb: typec: tcpci: Add MediaTek MT6375 driver

 .../devicetree/bindings/mfd/mediatek,mt6375.yaml   | 152 ++++++
 .../power/supply/mediatek,mt6375-charger.yaml      |  47 ++
 .../power/supply/mediatek,mt6375-gauge.yaml        |  93 ++++
 .../bindings/usb/mediatek,mt6375-tcpc.yaml         |  58 ++
 MAINTAINERS                                        |  13 +
 drivers/iio/adc/Kconfig                            |   9 +
 drivers/iio/adc/Makefile                           |   1 +
 drivers/iio/adc/mt6375-adc.c                       | 272 ++++++++++
 drivers/mfd/Kconfig                                |  12 +
 drivers/mfd/Makefile                               |   1 +
 drivers/mfd/mt6375.c                               | 259 +++++++++
 drivers/power/supply/Kconfig                       |  18 +
 drivers/power/supply/Makefile                      |   2 +
 drivers/power/supply/mt6375-charger.c              | 466 ++++++++++++++++
 drivers/power/supply/mt6375-gauge.c                | 604 +++++++++++++++++++++
 drivers/usb/typec/tcpm/Kconfig                     |   9 +
 drivers/usb/typec/tcpm/Makefile                    |   1 +
 drivers/usb/typec/tcpm/tcpci.c                     |  19 +
 drivers/usb/typec/tcpm/tcpci_mt6375.c              | 356 ++++++++++++
 drivers/usb/typec/tcpm/tcpm.c                      | 104 +++-
 include/dt-bindings/iio/adc/mediatek,mt6375-adc.h  |  26 +
 include/linux/usb/tcpci.h                          |   6 +
 include/linux/usb/tcpm.h                           |  10 +
 23 files changed, 2535 insertions(+), 3 deletions(-)
---
base-commit: b9e6e52465c9671bf006314041a9f8fd5277f9b1
change-id: 20261213-aries-mt6375-c761412dcef1

Best regards,
--  
Venkat Yadlapati <venkat.yadlapati@yahoo.com>

