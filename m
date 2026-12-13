From: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
Subject: [PATCH 0/4] rtc: mt6397: Add the MT6685 RTC
Date: Sun, 13 Dec 2026 14:04:14 +0530
Message-Id: <20261213-aries-rtc-v1-0-f47b95696e4f@yahoo.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMTQqAIBBA4avIrBMa+4OuEi1Mp5oWFWoRSHfPa
 vnB40Xw5Jg8tCKCo5M9b2sCZgLMrNeJJNtkULmqUWEh9ZtLF4y0la3HAkssmwpSvzsa+fpeXf/
 bH8NCJrwDuO8H7E+Gjm0AAAA=
X-Change-ID: 20261213-aries-rtc-d5d6f3141475
To: Alexandre Belloni <alexandre.belloni@bootlin.com>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 Eddie Huang <eddie.huang@mediatek.com>, Sean Wang <sean.wang@mediatek.com>, 
 Lee Jones <lee@kernel.org>
Cc: linux-rtc@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-mediatek@lists.infradead.org, mfd@lists.linux.dev, 
 phone-devel@vger.kernel.org, Venkat Yadlapati <venkat.yadlapati@yahoo.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797150854; l=1471;
 i=venkat.yadlapati@yahoo.com; s=20261023; h=from:subject:message-id;
 bh=lDRydE0C4KJbnacHsq2p3QVCcZKaWkX2Dv9Lg2NvJnM=;
 b=csnHvrEumcUzs8oTM9UlKYS91S2drxV7o1lS5QxjpWjC5LNloYFm+Vtmsusy5p+XZXs1I51wJ
 cX/L45RzKojAeMUCDOhvFaWDbuBhiW434+gEDagIwqXesMYrE9EwO6o
X-Developer-Key: i=venkat.yadlapati@yahoo.com; a=ed25519;
 pk=e8KStCtEMvUP1Se/riB/KVnDAQFEVR2Dw2PcuA8/eME=
X-Endpoint-Received: by B4 Relay for venkat.yadlapati@yahoo.com/20261023 with auth_id=1303
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add the RTC of the MediaTek MT6685 SPMI PMIC, found on MT6983 boards such
as the OnePlus Pad: battery backed bytes behind key sequences, a year
counter starting in 1968, two alarm quirks, and 16 bit registers over an
8 bit SPMI regmap.

The MT6685 is a child of the MediaTek SPMI PMIC MFD, which isn't merged
yet (AngeloGioacchino Del Regno's series, v12). These patches build and
apply on their own; the RTC probes once the MFD and its MT6685 variant
are in.

Tested on the OnePlus Pad: time keeping across reboots and RTC alarm
wakeup from s2idle.

I used an LLM-based coding assistant to help write and split these
patches. I reviewed every change and tested them on the OnePlus Pad.

Signed-off-by: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
---
Venkat Yadlapati (4):
      dt-bindings: rtc: Add MediaTek MT6685 RTC
      rtc: mt6397: Allow other spare bytes
      rtc: mt6397: Add a year offset and alarm quirks
      rtc: mt6397: Add MT6685

 .../bindings/rtc/mediatek,mt6685-rtc.yaml          |  35 +++
 drivers/rtc/Kconfig                                |   2 +-
 drivers/rtc/rtc-mt6397.c                           | 303 +++++++++++++++++----
 include/linux/mfd/mt6397/rtc.h                     |  27 ++
 4 files changed, 314 insertions(+), 53 deletions(-)
---
base-commit: b9e6e52465c9671bf006314041a9f8fd5277f9b1
change-id: 20261213-aries-rtc-d5d6f3141475

Best regards,
--  
Venkat Yadlapati <venkat.yadlapati@yahoo.com>

