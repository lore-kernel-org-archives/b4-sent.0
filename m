From: Mayank Raut <msingh2127@gmail.com>
Subject: [PATCH 0/2] pinctrl: meson: Add Amlogic SC2 pin controller
Date: Sun, 20 Dec 2026 13:16:46 +0000
Message-Id: <20261220-sc2-pinctrl-v1-0-f736299d0cbe@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAD7VJ2sC/yWN2wrCMBBEf6XsswtJ0Hj5FelDLhu7IrFkoxRK/
 93EPp5h5swKQoVJ4DasUOjLwu/cQB8GCJPLD0KOjcEoY7UxCiUYnDmHWl6Y1NVaRzFe0gnaYi6
 UePnb7uPO8vFPCrUresM7IfTF5TD1qMv8ETMtFfcHfYZt+wFnWe2dlgAAAA==
X-Change-ID: 20261220-sc2-pinctrl-f0966aedd8f5
To: Linus Walleij <linusw@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: Neil Armstrong <neil.armstrong@linaro.org>, 
 Kevin Hilman <khilman@baylibre.com>, Jerome Brunet <jbrunet@baylibre.com>, 
 Martin Blumenstingl <martin.blumenstingl@googlemail.com>, 
 Bartosz Golaszewski <brgl@kernel.org>, linux-gpio@vger.kernel.org, 
 devicetree@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-amlogic@lists.infradead.org, linux-kernel@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797772608; l=1692;
 i=msingh2127@gmail.com; s=20261216; h=from:subject:message-id;
 bh=2axhaz2Vv8peyMlI37tLAGTiqyY0UUwbdd20HdXlPjM=;
 b=/z98SUuFEGHJfr5Zv2INZVI+3wS6vLg7WNGN4totxiFsoUME4DkgOsL0B43m0nsXZbResSP1p
 n7lz7JT5y24DzvTxEZ0WjXGuOLBiSXPvbkDmtrzlgl54v+zl23X1H0t
X-Developer-Key: i=msingh2127@gmail.com; a=ed25519;
 pk=ovdfAebwOSneWpC4XMCc7d3WfD6+yQ/WxX4HXjHzoWc=
X-Endpoint-Received: by B4 Relay for msingh2127@gmail.com/20261216 with auth_id=1898
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The Amlogic SC2 (S905X4) is a sibling of the S4 (S905Y4/S805X2) with the
same peripheral register map for most blocks. Mainline has no SC2
support yet; this is part of a set of small series adding it, ending
with the SC2 SoC and Jio JMSC200A board device trees.

Add the 87-pin SC2 peripheral controller using the AXG pinmux
driver. The tables are adapted from Amlogic's 5.4 kernel, with
the bank D interrupt range and group names corrected.

The SC2 device tree will need the GPIO IDs in patch 1. Please
make the binding patch available on an immutable branch if needed.

Testing: Built on next-20261217 with the combined SC2 series.
The revised device tree has not yet been booted on the board.
With the earlier compatible spelling on a Jio JMSC200A, eMMC
root and SDR104 SDIO worked. The individual mux functions were
not all tested electrically.

Tool use: Claude (Anthropic) and GPT (OpenAI) assisted with porting,
builds, hardware tests and drafting these notes.

---
Mayank Raut (2):
      dt-bindings: pinctrl: amlogic: Add SC2 peripherals pin controller
      pinctrl: meson: Add Amlogic SC2 pin controller

 .../bindings/pinctrl/amlogic,meson-pinctrl-a1.yaml |    3 +-
 drivers/pinctrl/meson/Kconfig                      |   12 +
 drivers/pinctrl/meson/Makefile                     |    1 +
 drivers/pinctrl/meson/pinctrl-meson-sc2.c          | 1364 ++++++++++++++++++++
 .../dt-bindings/gpio/amlogic,sc2-periphs-pinctrl.h |  105 ++
 5 files changed, 1484 insertions(+), 1 deletion(-)
---
base-commit: 4ec6bc80cce1534fe02ad10f031a47952b7affa7
change-id: 20261220-sc2-pinctrl-f0966aedd8f5

Best regards,
--  
Mayank Raut <msingh2127@gmail.com>

