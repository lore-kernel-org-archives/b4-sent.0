From: Haipeng Lin <jimmie.lin@gmail.com>
Subject: [PATCH 0/3] pinctrl: mediatek: add MT6835 pin controller
Date: Thu, 17 Dec 2026 00:20:19 -0500
Message-Id: <20261217-mt6835-pinctrl-v1-0-d20dbbb65f03@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/x3MQQqAIBBA0avIrBtQM4muEi3CxhooE5UIorsnL
 d/i/wcyJaYMg3gg0cWZz1ChGgFum8NKyEs1aKmt0sriUWzfdhg5uJJ2lGR8p8i3xjioUUzk+f6
 H4/S+H10GwTdgAAAA
X-Change-ID: 20261216-mt6835-pinctrl-0e4f51ef344c
To: Linus Walleij <linusw@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 Sean Wang <sean.wang@kernel.org>
Cc: linux-gpio@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-mediatek@lists.infradead.org, Haipeng Lin <jimmie.lin@gmail.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797484962; l=2793;
 i=jimmie.lin@gmail.com; s=20261011; h=from:subject:message-id;
 bh=qC9yvxSna3b4rvfvWto9uKn311TSWxa1HN7zuD6TVuw=;
 b=MBmTjzVtk2LWJZ7jS1fr5rNCR/tA1smYbvRuGA4ZQGQeYA2CR4rbv1bGpl+GaJoxBNDFj460h
 xBBwjYyzmNqA3QW9sdVR67UdwGGeKEshEmPxJoK44Wf1ZRB57StwdNL
X-Developer-Key: i=jimmie.lin@gmail.com; a=ed25519;
 pk=3KDRF1RQ/9A7ZUVTdRVEZnVrGltdmq1bRocsOYeXezI=
X-Endpoint-Received: by B4 Relay for jimmie.lin@gmail.com/20261011 with auth_id=1164
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Hi,

This series adds pin controller support for the MediaTek MT6835
(Dimensity 6300): devicetree binding, paris-based driver with EINT
support, and the DTS pinmux macro header.

The minimal MT6835 SoC and Motorola Moto Pad (2026) board series will
be sent separately and has no build or merge dependency with this one.
Once both series land the pio node will be added to mt6835.dtsi.

The register field tables, pin descriptions, pinmux macros, and EINT
mapping are converted from MediaTek's downstream MT6835 driver and
devicetree in Motorola's kernel-mtk tree [1] using a script [2] and
reviewed against the vendor sources. Differences from the vendor driver
are noted in patch 2. As on MT6878, the 20 internal EINTs without
physical pins (193-212, including EINT 209 for SPMI PMIC interrupts)
are modeled as virtual GPIOs.

Patch 3 places mt6835-pinfunc.h next to the MediaTek DTS files,
following MT6858 and MT6878.

Feature tested on Motorola Moto Pad (2026) (XT2575):
- On top of a minimal MT6835 series with a pio node: driver
  probes with 213 GPIOs, debugfs pin state matches the bring-up tree
  on all GPIO and board-ID pins, and software-triggering EINT 15
  delivers an interrupt to gpio-keys (hall sensor).
- In a downstream mainlining tree [3]: used for I2C (charger, fuel
  gauge, amplifiers, accelerometer), keypad, audio, microSD, and 
  GPIO/PMIC interrupts including EINT 209. RSEL fields on the I2C
  pins read back the bootloader-configured values.

An LLM assisted with writing the conversion script and running device
tests. The generated tables and code were reviewed against the vendor
sources and verified on hardware.

[1] https://github.com/MotorolaMobilityLLC/kernel-mtk/tree/MMI-W1WEOS36.48-22-3-3-4-9
[2] https://github.com/jimmielin/xt2575-mainline-linux/blob/main/tools/gen-mt6835-pinctrl.py
[3] https://github.com/jimmielin/linux/tree/xt2575-mainline

Signed-off-by: Haipeng Lin <jimmie.lin@gmail.com>
---
Haipeng Lin (3):
      dt-bindings: pinctrl: add MediaTek MT6835 pin controller
      pinctrl: mediatek: add MT6835 pinctrl driver
      arm64: dts: mediatek: add MT6835 pinmux macro header

 .../bindings/pinctrl/mediatek,mt6835-pinctrl.yaml  |  199 ++
 arch/arm64/boot/dts/mediatek/mt6835-pinfunc.h      | 1236 +++++++++++
 drivers/pinctrl/mediatek/Kconfig                   |   12 +
 drivers/pinctrl/mediatek/Makefile                  |    1 +
 drivers/pinctrl/mediatek/pinctrl-mt6835.c          |  943 +++++++++
 drivers/pinctrl/mediatek/pinctrl-mtk-mt6835.h      | 2135 ++++++++++++++++++++
 6 files changed, 4526 insertions(+)
---
base-commit: 6628e7d4c6b25c8d18f1345e3a20d21829aae7e4
change-id: 20261216-mt6835-pinctrl-0e4f51ef344c

Best regards,
-- 
Haipeng Lin <jimmie.lin@gmail.com>

