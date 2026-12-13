From: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
Subject: [PATCH v2 0/3] pinctrl: mediatek: Add MT6983
Date: Sun, 13 Dec 2026 22:20:38 +0530
Message-Id: <20261213-aries-pinctrl-v2-0-73445c27e3f6@yahoo.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/3WNQQ6CMBBFr0JmbU2nmJq68h6ERS2DjFFK2tpIC
 HeX4trlS95/f4FIgSnCpVogUObIftxAHSpwgx3vJLjbGJRUGhXWwhZdTDy6FJ7CdPZEZJw0nYN
 tMwXq+bP3mvbH8X17kEslUoyBY/Jh3g8zFu9fO6OQAnur7Rlr1MZcZzt4f3T+Be26rl9ECsb5v
 AAAAA==
X-Change-ID: 20261213-aries-pinctrl-9da4ee9c09dc
To: Linus Walleij <linusw@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 Alexander Letuchiy <asalde.le1@gmail.com>, Sean Wang <sean.wang@kernel.org>
Cc: linux-gpio@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-mediatek@lists.infradead.org, phone-devel@vger.kernel.org, 
 Venkat Yadlapati <venkat.yadlapati@yahoo.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797180638; l=2050;
 i=venkat.yadlapati@yahoo.com; s=20261023; h=from:subject:message-id;
 bh=Z+6rJuMfUM6D3Y8hEzT19F7vpgLuZqasDONXqvc7brk=;
 b=NFHRDjYYEgaA1X9AOtIg43N81kqdtjV0eh8hAm9JSkMo50GTZj7GPrC45YT8Itb5XYAnvbTJU
 mf2O2rstbJ2Cjb2AGzrV54ktR7jSjEhKaE/xnDLtjpKR/0om+PZ9P4W
X-Developer-Key: i=venkat.yadlapati@yahoo.com; a=ed25519;
 pk=e8KStCtEMvUP1Se/riB/KVnDAQFEVR2Dw2PcuA8/eME=
X-Endpoint-Received: by B4 Relay for venkat.yadlapati@yahoo.com/20261023 with auth_id=1303
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add the pin controller of the MediaTek MT6983 (Dimensity 9000), as found
on the OnePlus Pad. Its EINT instances aren't numbered contiguously, so
the EINT tables are first sized by the highest instance index instead of
their count, and indexes without a pin are masked if they ever fire.

I used an LLM-based coding assistant to help write and split these
patches. I reviewed every change and tested them on the OnePlus Pad.

Signed-off-by: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
---
Changes in v2:
- 3/3: one PIN_FIELD per register range for mode, dir, di and do, and
  range initializers for the pull types, like mt6895/mt6878; the tables
  shrink from 1590 to about 900 lines. Generated from the vendor tables
  and checked to be equivalent pin by pin (Roman).
- 3/3: size the pull type table by the pin count, so that pins 234 to
  244 don't read past it (Sashiko).
- 2/3: pin_list entries without a pin get a sentinel, and the handler
  masks and acks such indexes instead of handing them to EINT 0
  (Sashiko).
- 1/3: document the 245 gpio-line-names of MT6983.
- Link to v1: https://patch.msgid.link/20261213-aries-pinctrl-v1-0-1fa6a7131699@yahoo.com

---
Venkat Yadlapati (3):
      dt-bindings: pinctrl: mediatek,mt6895-pinctrl: Add MT6983
      pinctrl: mediatek: eint: Size the instance tables by the highest index
      pinctrl: mediatek: Add MT6983 pin controller driver

 .../bindings/pinctrl/mediatek,mt6895-pinctrl.yaml  |   21 +-
 drivers/pinctrl/mediatek/Kconfig                   |   12 +
 drivers/pinctrl/mediatek/Makefile                  |    1 +
 drivers/pinctrl/mediatek/mtk-eint.c                |   35 +-
 drivers/pinctrl/mediatek/pinctrl-mt6983.c          |  910 ++++++
 drivers/pinctrl/mediatek/pinctrl-mtk-mt6983.h      | 2921 ++++++++++++++++++++
 6 files changed, 3892 insertions(+), 8 deletions(-)
---
base-commit: b9e6e52465c9671bf006314041a9f8fd5277f9b1
change-id: 20261213-aries-pinctrl-9da4ee9c09dc

Best regards,
--  
Venkat Yadlapati <venkat.yadlapati@yahoo.com>

