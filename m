From: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
Subject: [PATCH 0/7] usb: mtu3, phy: xsphy: Add MT6983
Date: Sun, 13 Dec 2026 14:04:02 +0530
Message-Id: <20261213-aries-usb-v1-0-6760cea7bdb0@yahoo.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQqAIBBA0avErBPSQqirRAu1saZFhZMRRHdPa
 /ng829gDIQMXXFDwJOYtjVBlgW42awTChqTQVVKSyVrYXIuIlsh60r71lg3Ng5Svwf0dH2vfvj
 N0S7ojjyA53kBCA0al20AAAA=
X-Change-ID: 20261213-aries-usb-1306f9abcd4c
To: Chunfeng Yun <chunfeng.yun@mediatek.com>, 
 Greg Kroah-Hartman <gregkh@linuxfoundation.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 Vinod Koul <vkoul@kernel.org>, Neil Armstrong <neil.armstrong@linaro.org>, 
 Manivannan Sadhasivam <mani@kernel.org>, Neill Kapron <nkapron@google.com>
Cc: linux-usb@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-mediatek@lists.infradead.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-phy@lists.infradead.org, 
 phone-devel@vger.kernel.org, Venkat Yadlapati <venkat.yadlapati@yahoo.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797150842; l=2137;
 i=venkat.yadlapati@yahoo.com; s=20261023; h=from:subject:message-id;
 bh=va5uzFXa92cU00uBdc6c/v5VMCLsuDus1kBMXLfuCHg=;
 b=SsFoWwpL5FkT5gjfkOQJ45M224GY/x9V5H0A1toV/qncaFk2BgWCHG/Oq4wFFUqQnMrvB6D+5
 xo9/Df+pflVBb9gTad9OiIl7mmRWzkf9fTO854JPzS8gYnCGHENSsJE
X-Developer-Key: i=venkat.yadlapati@yahoo.com; a=ed25519;
 pk=e8KStCtEMvUP1Se/riB/KVnDAQFEVR2Dw2PcuA8/eME=
X-Endpoint-Received: by B4 Relay for venkat.yadlapati@yahoo.com/20261023 with auth_id=1303
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

USB for the MediaTek MT6983 (Dimensity 9000) on the OnePlus Pad: xHCI
and MTU3 controllers, and the XS-PHY with a BC1.2 detection submode.
The VBUS is sensed by the MT6375 Type-C controller, not by the MTU3, so
add a way to have the VBUS sensed outside the controller, and a
synchronous variant of usb_udc_vbus_handler() for it.

The BC1.2 submode is also used by the MT6375 Type-C driver, sent at the
same time.

Tested on the OnePlus Pad in gadget mode (USB networking).

I used an LLM-based coding assistant to help write and split these
patches. I reviewed every change and tested them on the OnePlus Pad.

Signed-off-by: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
---
Venkat Yadlapati (7):
      dt-bindings: usb: mediatek: Add MT6983 xHCI and MTU3
      dt-bindings: usb: mediatek,mtu3: Add mediatek,force-vbus
      dt-bindings: phy: mediatek,xsphy: Add MT6983
      phy: mediatek: xsphy: Add a BC1.2 detection submode
      usb: gadget: udc: Add usb_udc_vbus_handler_sync()
      usb: mtu3: Support VBUS sensed outside the controller
      usb: mtu3: Set the USB2 PHY mode on role switches on MT6983

 .../devicetree/bindings/phy/mediatek,xsphy.yaml    |   1 +
 .../devicetree/bindings/usb/mediatek,mtk-xhci.yaml |   1 +
 .../devicetree/bindings/usb/mediatek,mtu3.yaml     |   6 ++
 drivers/phy/mediatek/phy-mtk-xsphy.c               |  10 ++
 drivers/usb/gadget/udc/core.c                      |  22 +++++
 drivers/usb/mtu3/mtu3.h                            |   9 ++
 drivers/usb/mtu3/mtu3_core.c                       |  23 +++--
 drivers/usb/mtu3/mtu3_dr.c                         | 101 +++++++++++++++++----
 drivers/usb/mtu3/mtu3_gadget.c                     |  35 ++++++-
 drivers/usb/mtu3/mtu3_plat.c                       |  12 +++
 include/linux/phy/phy.h                            |   3 +
 include/linux/usb/gadget.h                         |   1 +
 12 files changed, 197 insertions(+), 27 deletions(-)
---
base-commit: b9e6e52465c9671bf006314041a9f8fd5277f9b1
change-id: 20261213-aries-usb-1306f9abcd4c

Best regards,
--  
Venkat Yadlapati <venkat.yadlapati@yahoo.com>

