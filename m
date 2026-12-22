From: Mayank Raut <msingh2127@gmail.com>
Subject: [PATCH v2 0/2] pinctrl: meson: Add Amlogic SC2 pin controller
Date: Tue, 22 Dec 2026 09:08:19 +0000
Message-Id: <20261222-sc2-pinctrl-v2-0-1c5966113162@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAM+KmsC/22Oyw6CMBBFf4V07Zi2ahFX/odh0ccUaqCQthIM4
 d+lsHV5JveeuQuJGBxG8igWEnBy0Q1+A34qiG6lbxCc2ZhwygXjnELUHEbndQodWFoJIdGYu72
 RrTEGtG7eba/64PhRb9QpK3JCyYiggvS6zacsU1fwOCc4PrAyx1oX0xC++6qJZd3/ARMDCra8C
 F5VhmqFz6aXrjvroSf1uq4/v7+wEd8AAAA=
X-Change-ID: 20261220-sc2-pinctrl-f0966aedd8f5
In-Reply-To: <20261220-sc2-pinctrl-v1-0-f736299d0cbe@gmail.com>
References: <20261220-sc2-pinctrl-v1-0-f736299d0cbe@gmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797930500; l=2852;
 i=msingh2127@gmail.com; s=20261216; h=from:subject:message-id;
 bh=plDWLR3kPkH8hnqSO/bONx/szOE2x44FbEZsAa+lB0M=;
 b=7stL7o/jFBPHBbtnPVril54pMwPyJunB0VVOIZ6ihlRUi+WNrY5eP71l7FeISSK1tOvZeCOUo
 0nYe/t/FRLCA5s3WMcfLy6u6FKoWE4+Fd8EPy35ulpWXnIoZ754IKtf
X-Developer-Key: i=msingh2127@gmail.com; a=ed25519;
 pk=ovdfAebwOSneWpC4XMCc7d3WfD6+yQ/WxX4HXjHzoWc=
X-Endpoint-Received: by B4 Relay for msingh2127@gmail.com/20261216 with auth_id=1898
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add the 87-pin SC2 peripheral controller using the AXG pinmux
driver. The tables are adapted from Amlogic's 5.4 kernel, with
the bank D interrupt range and group names corrected.

The SC2 device tree will need the GPIO IDs in patch 1. Please
make the binding patch available on an immutable branch if needed.

The GPIO header and the driver tables are adapted from Amlogic's
dual-licensed Linux 5.4 sources [1][2], keeping their copyright notices.

Testing: Booted the combined SC2 series on next-20261217 on a Jio
JMSC200A. Unused clock and power domain shutdown were disabled.
The board booted from eMMC and SDIO enumerated at SDR104. GPIOA_14
and GPIOA_15 were unclaimed; I did not measure drive strength.

[1] https://nest-open-source.googlesource.com/manifest_repos/kernel/+/3826944a9160b6e9b8cc883d9696bc516f4cf019/include/dt-bindings/gpio/meson-sc2-gpio.h
[2] https://nest-open-source.googlesource.com/manifest_repos/kernel/+/3826944a9160b6e9b8cc883d9696bc516f4cf019/drivers/pinctrl/meson/pinctrl-meson-sc2.c

Tool use: Claude (Anthropic) and GPT (OpenAI) assisted with porting,
review, builds, hardware tests and drafting the submission.

---
Changes in v2:
- Set the bank A drive-strength offset to 14. The core doubles it
  to bit 28 of register 0x77.
- Clarify the original source license and use Dual MIT/GPL for the
  driver module. The GPIO binding header is unchanged.
- Move the source references from the commit messages to this letter.
- Link to v1: https://lore.kernel.org/r/20261220-sc2-pinctrl-v1-0-f736299d0cbe@gmail.com

To: Linus Walleij <linusw@kernel.org>
To: Rob Herring <robh@kernel.org>
To: Krzysztof Kozlowski <krzk+dt@kernel.org>
To: Conor Dooley <conor+dt@kernel.org>
To: Neil Armstrong <neil.armstrong@linaro.org>
To: Kevin Hilman <khilman@baylibre.com>
To: Jerome Brunet <jbrunet@baylibre.com>
To: Martin Blumenstingl <martin.blumenstingl@googlemail.com>
To: Bartosz Golaszewski <brgl@kernel.org>
Cc: linux-gpio@vger.kernel.org
Cc: devicetree@vger.kernel.org
Cc: linux-arm-kernel@lists.infradead.org
Cc: linux-amlogic@lists.infradead.org
Cc: linux-kernel@vger.kernel.org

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

