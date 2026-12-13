From: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
Subject: [PATCH v2 0/5] usb: mtu3, phy: xsphy: Add MT6983
Date: Sun, 13 Dec 2026 22:20:46 +0530
Message-Id: <20261213-aries-usb-v2-0-0ed499698d2f@yahoo.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/22NSwrCMBQAr1Le2idJKim68h6li3xebQQbSdpgK
 bm7Sd26HBhmdogUHEW4NTsESi46PxcQpwbMpOYHobOFQTAhueAtqqrjGjXylsnxqrSxFwPFfwc
 a3edo9cOP46qfZJYaqMbk4uLDdswSr96/buLIUHaSGVKdtprdNzV5fzb+BUPO+QtSrYyqtAAAA
 A==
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797180646; l=2897;
 i=venkat.yadlapati@yahoo.com; s=20261023; h=from:subject:message-id;
 bh=Rex2QYGvkD3/H/wsglFDm2KCm9Ihj8F3gouZbmnVxCI=;
 b=zfnVyl53/dM7c9+fZoXWCSH2n6PrIvjDvvMCZlUm+FrSv3oysXnzCkiPYDmm/VRN5/6NheNvL
 Sy+1XsuVDWrBHbngg88AxprddqzWuTHUSvvIEB7NvscEPpXDvFeaAI3
X-Developer-Key: i=venkat.yadlapati@yahoo.com; a=ed25519;
 pk=e8KStCtEMvUP1Se/riB/KVnDAQFEVR2Dw2PcuA8/eME=
X-Endpoint-Received: by B4 Relay for venkat.yadlapati@yahoo.com/20261023 with auth_id=1303
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

USB for the MediaTek MT6983 (Dimensity 9000) on the OnePlus Pad: xHCI
and MTU3 controllers, and the XS-PHY.

On the OnePlus Pad, VBUS is only sensed by the MT6375 Type-C port
controller and ID isn't wired, so the session signals of the USB2 port
have to come from the PHY. As Roman suggested for v1, the XS-PHY now
forces them from its mode on ports marked mediatek,force-vbus, and MTU3
sets the PHY mode with each role, OTG without a role, which the device
MAC sees as the end of the session.

Tested on the OnePlus Pad: gadget mode on a PC, unplug and replug, OTG
host with a USB stick, and a wall charger (no gadget session).

I used an LLM-based coding assistant to help write and split these
patches. I reviewed every change and tested them on the OnePlus Pad.

Signed-off-by: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
---
Changes in v2:
- Rework after Roman's review: the session comes from the PHY instead
  of MTU3. Dropped "usb: gadget: udc: Add a synchronous VBUS handler"
  and "usb: mtu3: Support VBUS sensed outside the controller", and the
  mediatek,force-vbus property of mtu3.
- New: mediatek,force-vbus on the XS-PHY USB2 port (3/5), the XS-PHY
  forces the session signals from its mode (4/5), and MTU3 sets the PHY
  mode with each role on MT6983 (5/5).
- mediatek,force-vbus is a DT property of the port rather than a per-SoC
  flag (Roman): the MT6983 still has VBUSVALID (GPIO77, VBUSVALID_1P on
  GPIO76) and IDDIG (GPIO10, 20, 21, 79, 172, 187, 224) pin functions,
  but the OnePlus Pad muxes none of them, and only the MT6375 sees VBUS.
  So whether the port needs it depends on the board.
- Moved "phy: mediatek: xsphy: Add a BC1.2 detection submode" to the
  MT6375 series, whose Type-C driver uses it (Sashiko).
- Link to v1: https://patch.msgid.link/20261213-aries-usb-v1-0-6760cea7bdb0@yahoo.com

---
Venkat Yadlapati (5):
      dt-bindings: usb: mediatek: Add MT6983 xHCI and MTU3
      dt-bindings: phy: mediatek,xsphy: Add MT6983
      dt-bindings: phy: mediatek,xsphy: Add mediatek,force-vbus
      phy: mediatek: xsphy: Force the session on ports without VBUS and ID
      usb: mtu3: Set the USB2 PHY mode with the role on MT6983

 .../devicetree/bindings/phy/mediatek,xsphy.yaml    |   8 ++
 .../devicetree/bindings/usb/mediatek,mtk-xhci.yaml |   1 +
 .../devicetree/bindings/usb/mediatek,mtu3.yaml     |   1 +
 drivers/phy/mediatek/phy-mtk-xsphy.c               | 102 +++++++++++++++------
 drivers/usb/mtu3/mtu3.h                            |   5 +
 drivers/usb/mtu3/mtu3_dr.c                         |  19 +++-
 drivers/usb/mtu3/mtu3_plat.c                       |  25 +++++
 7 files changed, 129 insertions(+), 32 deletions(-)
---
base-commit: b9e6e52465c9671bf006314041a9f8fd5277f9b1
change-id: 20261213-aries-usb-1306f9abcd4c

Best regards,
--  
Venkat Yadlapati <venkat.yadlapati@yahoo.com>

