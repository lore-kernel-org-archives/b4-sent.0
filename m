From: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
Subject: [PATCH 0/3] pinctrl: mediatek: Add MT6983
Date: Sun, 13 Dec 2026 14:03:31 +0530
Message-Id: <20261213-aries-pinctrl-v1-0-1fa6a7131699@yahoo.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXM0QpAMBTG8VfRubaykZpXkYs5OzjSaENqeXfD5
 a++7x8hkGcK0GQRPJ0ceHUJMs8AJ+NGEmyTQRWqlkqWwrxzsbHD3S9CW1MRaSy0RUifzdPA19d
 ru9/h6GfC/Y3AfT/Fnn9KcQAAAA==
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797150811; l=1306;
 i=venkat.yadlapati@yahoo.com; s=20261023; h=from:subject:message-id;
 bh=MQbEHdkks4e5hjOkze7CWdBjjhbuKduoYb3YuJY0zSk=;
 b=YIxGDevaaO9Ew/rQuHtr82zFR3ZlmEaaaUeyEzBqkChkQZ5Pwml6jt/mBA5C561H0BubccB+J
 tdun/Sh7dziDYICXCInvPP+9O4c7YxVTOEefqV3aiixXgJFfseAYRqU
X-Developer-Key: i=venkat.yadlapati@yahoo.com; a=ed25519;
 pk=e8KStCtEMvUP1Se/riB/KVnDAQFEVR2Dw2PcuA8/eME=
X-Endpoint-Received: by B4 Relay for venkat.yadlapati@yahoo.com/20261023 with auth_id=1303
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add the pin controller of the MediaTek MT6983 (Dimensity 9000), as found
on the OnePlus Pad. Its EINT instances aren't numbered contiguously, so
the EINT tables are first sized by the highest instance index instead of
their count.

I used an LLM-based coding assistant to help write and split these
patches. I reviewed every change and tested them on the OnePlus Pad.

Signed-off-by: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
---
Venkat Yadlapati (3):
      dt-bindings: pinctrl: mediatek,mt6895-pinctrl: Add MT6983
      pinctrl: mediatek: eint: Size the instance tables by the highest index
      pinctrl: mediatek: Add MT6983 pin controller driver

 .../bindings/pinctrl/mediatek,mt6895-pinctrl.yaml  |   11 +-
 drivers/pinctrl/mediatek/Kconfig                   |   12 +
 drivers/pinctrl/mediatek/Makefile                  |    1 +
 drivers/pinctrl/mediatek/mtk-eint.c                |    8 +-
 drivers/pinctrl/mediatek/pinctrl-mt6983.c          | 1590 +++++++++++
 drivers/pinctrl/mediatek/pinctrl-mtk-mt6983.h      | 2921 ++++++++++++++++++++
 6 files changed, 4538 insertions(+), 5 deletions(-)
---
base-commit: b9e6e52465c9671bf006314041a9f8fd5277f9b1
change-id: 20261213-aries-pinctrl-9da4ee9c09dc

Best regards,
--  
Venkat Yadlapati <venkat.yadlapati@yahoo.com>

