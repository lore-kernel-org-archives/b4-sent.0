From: Ben Grisdale <bengris32@protonmail.ch>
Subject: [PATCH 0/4] pinctrl: mediatek: Add pin configuration and EINT
 support for MT6797
Date: Wed, 02 Dec 2026 16:46:58 +0000
Message-Id: <20261202-mt6797-pinctrl-improvements-v1-0-86e87235fcb8@protonmail.ch>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQrCMBBG4auUWRtoamnQq4iLJv3VEZOGmViE0
 rub6ubBt3krKYShdG5WEiysPKcKe2goPMZ0h+Gpmrq2G2yNiWVwJ2cyp1DkZThmmRdEpKKmdb4
 fcfTWoqd6yIIbf373y/VvffsnQtmXtG1fWA8P6n8AAAA=
X-Change-ID: 20261202-mt6797-pinctrl-improvements-07b4ae3b11e4
To: Sean Wang <sean.wang@kernel.org>, 
 Yassine Oudjana <y.oudjana@protonmail.com>, 
 Linus Walleij <linusw@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 Andy Teng <andy.teng@mediatek.com>
Cc: linux-mediatek@lists.infradead.org, linux-gpio@vger.kernel.org, 
 devicetree@vger.kernel.org, linux-kernel@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, 
 Ben Grisdale <bengris32@protonmail.ch>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796230032; l=1753;
 i=bengris32@protonmail.ch; s=20261018; h=from:subject:message-id;
 bh=5BhntKdIZjOxCvT1NGkUwhTi/7BUkUQJ//l0Aynwe1Y=;
 b=YXsmxslL9VzZyTwK/H1+qILmASL72B5bsiAv/oQD9MvpyGyzVi6tdQ7mIqwr+E3l6z2zlFpL9
 KNg+h7uMe1eBHGxuD0zmOLhzPP4QZiouOjEokJXBMUxepScyhmVib9M
X-Developer-Key: i=bengris32@protonmail.ch; a=ed25519;
 pk=4ewFRC2yNph/tXokHVzIDlgOA9Hxecf1AlBuD4eOnaU=
X-Endpoint-Received: by B4 Relay for bengris32@protonmail.ch/20261018 with auth_id=1233
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This patch series completes the original MT6797 pinctrl driver submitted
back in 2018 from Linaro [1] by adding full support for pin configuration:
pull, drive strength, input enable, Schmitt trigger and slew rate, along
with External Interrupt (EINT) support.

Existing DTs that do not provide the "eint" register base and interrupts
are handled by Lee Jones' recently applied Paris fixes [2] [3].

The associated device tree updates (adding EINT registers and interrupt)
will be submitted in a later series that includes many fixups for the
existing MT6797 device tree.

This series has been tested on a 96boards Helio X20 development board.

Link: https://lore.kernel.org/linux-mediatek/20181107174844.5381-1-manivannan.sadhasivam@linaro.org [1]
Link: https://lore.kernel.org/linux-mediatek/20261119204748.2558209-6-lee@kernel.org [2]
Link: https://lore.kernel.org/linux-mediatek/20261119204748.2558209-5-lee@kernel.org [3]
Signed-off-by: Ben Grisdale <bengris32@protonmail.ch>
---
Ben Grisdale (4):
      dt-bindings: pinctrl: mediatek,mt6779-pinctrl: Fix MT6797 drive strengths
      pinctrl: mediatek: mt6797: Add pin configuration support
      dt-bindings: pinctrl: mediatek,mt6779-pinctrl: Add EINT registers
      pinctrl: mediatek: mt6797: Add EINT support

 .../bindings/pinctrl/mediatek,mt6779-pinctrl.yaml  |   6 +-
 drivers/pinctrl/mediatek/pinctrl-mt6797.c          | 708 +++++++++++++++
 drivers/pinctrl/mediatek/pinctrl-mtk-mt6797.h      | 951 +++++++++++----------
 3 files changed, 1230 insertions(+), 435 deletions(-)
---
base-commit: d138596e9f822033490b2e577ec2ea64f2aa246c
change-id: 20261202-mt6797-pinctrl-improvements-07b4ae3b11e4

Best regards,
--  
Ben Grisdale <bengris32@protonmail.ch>

