From: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
Subject: [PATCH v2 00/12] Add the MediaTek MT6375 subPMIC
Date: Sun, 13 Dec 2026 22:20:51 +0530
Message-Id: <20261213-aries-mt6375-v2-0-622da5156ad6@yahoo.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/3WNQQ6CMBBFr0JmbU2naBFX3sOwwHawYwIlLRIJ6
 d2luHb5kvffXyFSYIpwLVYINHNkP2ygDgUY1w5PEmw3BiWVRoWlaLMu+kmX1VmYSuMJlTXUIWy
 TMVDHnz13b34c348XmSk3suE4Tj4s+9+M2fuTnlFIQaa2ymrd1Rd5W1rn/dH4HpqU0hdTEfRqu
 gAAAA==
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797180652; l=5614;
 i=venkat.yadlapati@yahoo.com; s=20261023; h=from:subject:message-id;
 bh=s8AyPq5Uzbtdjcxhm52brZSSwDmOwjFCN33pySH35D8=;
 b=iKnt5Y2PbEc4ucWZ2DeXnYQ6bp91wRh9dlEAeBk5Lrmyw20zbApRec57pdS/REw529mUjE+S+
 YZ0QNJS/wDoCRYwSlFb56MeLPkX2JwQxc7eem9e6ny6ohI2s/9nbphW
X-Developer-Key: i=venkat.yadlapati@yahoo.com; a=ed25519;
 pk=e8KStCtEMvUP1Se/riB/KVnDAQFEVR2Dw2PcuA8/eME=
X-Endpoint-Received: by B4 Relay for venkat.yadlapati@yahoo.com/20261023 with auth_id=1303
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The MT6375 is the charger and USB Type-C companion PMIC of MediaTek
MT6983 boards such as the OnePlus Pad: buck charger, fuel gauge, ADC and
TCPC with BC1.2 detection. Add bindings and drivers for them, the BC1.2
detection submode of the MediaTek XS-PHY that the TCPC uses, and let
TCPM run BC1.2 detection through the port controller.

On the OnePlus Pad the TCPC sits on an I2C bus whose controller has a
vbus-supply child property for the connector. It needs Roman's patch
"i2c: mediatek: fix probe when vbus supply exists in subnode":
https://lore.kernel.org/r/20261121-6768-i2c-v1-1-98d51691fd8d@protonmail.com

Tested on the OnePlus Pad: charging from a PC (SDP, 500 mA) and from a
wall charger (DCP, 1.5 A), the battery level and status, OTG host and
gadget mode.

I used an LLM-based coding assistant to help write and split these
patches. I reviewed every change and tested them on the OnePlus Pad.

Signed-off-by: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
---
Changes in v2:
- mfd: drop the OF dependency, only the of_device_id table is needed;
  mod_devicetable.h instead of of.h, and include what is used (Andy).
- mfd: terminator, wrapping and error message fixes in the read and
  write paths, irq_base 0, interrupts acked before they are unmasked
  (Andy, Sashiko).
- mfd: no regmap cache, with a comment why: most registers the function
  drivers use are volatile (Type-C alert and status, ADC results, gauge
  counters, interrupt status), and the few control registers are rarely
  written, so a cache would mostly be a long volatile list over the six
  banks (Andy). I can switch to a maple cache with a volatile table if
  that is preferred.
- adc: includes fixed (array_size.h, device.h, dev_printk.h, errno.h,
  mod_devicetable.h, types.h; fwnode.h instead of the unused
  property.h), MILLI, Kconfig text (Andy).
- adc: the VBAT monitor is read through its own enable bit and report
  register instead of a one-shot conversion, and timeouts are returned
  for all other channels. The ignored timeout came from the downstream
  driver, where it returned stale results after a real timeout (Andy).
- charger: OTG boost and online state under a lock, limits from the
  monitored battery at registration, AICR updates from TCPM (Sashiko).
- gauge: battery data set before registration, optional shunt resistor
  with a 1.0 default, thermistor properties renamed
  mediatek,thermistor-*-ohms, status refreshed when the charger input
  changes (Sashiko, testing).
- tcpci: VBUS from the connector vbus-supply; the workaround for the I2C
  controller taking that regulator is dropped in favour of Roman's I2C
  fix (see the dependency above) (Roman).
- tcpci: ALERT_MASK cleared until the interrupt is requested and on
  remove (Sashiko).
- tcpm: BC1.2 result applied once PD is done or found absent.
- New 9/12: "phy: mediatek: xsphy: Add a BC1.2 detection submode",
  moved here from the MT6983 USB series (Sashiko).
- Link to v1: https://patch.msgid.link/20261213-aries-mt6375-v1-0-ec9d2d66f980@yahoo.com

---
Venkat Yadlapati (12):
      dt-bindings: power: supply: Add MediaTek MT6375 charger
      dt-bindings: power: supply: Add MediaTek MT6375 fuel gauge
      dt-bindings: usb: Add MediaTek MT6375 Type-C port controller
      dt-bindings: mfd: Add MediaTek MT6375 SubPMIC
      mfd: mt6375: Add MediaTek MT6375 SubPMIC
      iio: adc: Add MediaTek MT6375 ADC
      power: supply: Add MediaTek MT6375 charger
      power: supply: Add MediaTek MT6375 fuel gauge
      phy: mediatek: xsphy: Add a BC1.2 detection submode
      usb: typec: tcpm: Support BC1.2 charger detection
      usb: typec: tcpci: Pass the BC1.2 operations through
      usb: typec: tcpci: Add MediaTek MT6375 driver

 .../devicetree/bindings/mfd/mediatek,mt6375.yaml   | 148 +++++
 .../power/supply/mediatek,mt6375-charger.yaml      |  47 ++
 .../power/supply/mediatek,mt6375-gauge.yaml        | 106 ++++
 .../bindings/usb/mediatek,mt6375-tcpc.yaml         |  66 ++
 MAINTAINERS                                        |  13 +
 drivers/iio/adc/Kconfig                            |   9 +
 drivers/iio/adc/Makefile                           |   1 +
 drivers/iio/adc/mt6375-adc.c                       | 313 +++++++++
 drivers/mfd/Kconfig                                |  12 +
 drivers/mfd/Makefile                               |   1 +
 drivers/mfd/mt6375.c                               | 279 ++++++++
 drivers/phy/mediatek/phy-mtk-xsphy.c               |  16 +
 drivers/power/supply/Kconfig                       |  18 +
 drivers/power/supply/Makefile                      |   2 +
 drivers/power/supply/mt6375-charger.c              | 503 +++++++++++++++
 drivers/power/supply/mt6375-gauge.c                | 702 +++++++++++++++++++++
 drivers/usb/typec/tcpm/Kconfig                     |   9 +
 drivers/usb/typec/tcpm/Makefile                    |   1 +
 drivers/usb/typec/tcpm/tcpci.c                     |  19 +
 drivers/usb/typec/tcpm/tcpci_mt6375.c              | 394 ++++++++++++
 drivers/usb/typec/tcpm/tcpm.c                      | 126 +++-
 include/dt-bindings/iio/adc/mediatek,mt6375-adc.h  |  25 +
 include/linux/phy/phy.h                            |   3 +
 include/linux/usb/tcpci.h                          |   6 +
 include/linux/usb/tcpm.h                           |  11 +
 25 files changed, 2827 insertions(+), 3 deletions(-)
---
base-commit: b9e6e52465c9671bf006314041a9f8fd5277f9b1
change-id: 20261213-aries-mt6375-c761412dcef1

Best regards,
--  
Venkat Yadlapati <venkat.yadlapati@yahoo.com>

