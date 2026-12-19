From: Mayank Raut <msingh2127@gmail.com>
Subject: [PATCH 0/2] clk: meson: Add Amlogic SC2 support
Date: Sat, 19 Dec 2026 11:02:04 +0000
Message-Id: <20261219-sc2-clk-v1-0-89127d2e7feb@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIACxkJmsC/y2MQQrCMBBFr1Jm7YCJJUGvIi6S6cSOSpRMlULp3
 U2qy/d5/y2gXIQVTt0ChT+i8swVzK4DGkO+MspQGezeOmPNEZUs0uOOdCDjhuScTx6q/SqcZN5
 K58uP9R1vTFO7NyMGZYwlZBrb1EKxx8zzhP+6h3X9AkoKiqCSAAAA
X-Change-ID: 20261219-sc2-clk-c3c16df667f7
To: Neil Armstrong <neil.armstrong@linaro.org>, 
 Jerome Brunet <jbrunet@baylibre.com>, Stephen Boyd <sboyd@kernel.org>, 
 Brian Masney <bmasney+clk@redhat.com>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: Kevin Hilman <khilman@baylibre.com>, 
 Martin Blumenstingl <martin.blumenstingl@googlemail.com>, 
 Yu Tu <yu.tu@amlogic.com>, linux-amlogic@lists.infradead.org, 
 linux-clk@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, linux-kernel@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797678126; l=1478;
 i=msingh2127@gmail.com; s=20261216; h=from:subject:message-id;
 bh=qDgUqLZY63hRiMpBXr86Z/oxTveOFFjsTi/E48sxVl4=;
 b=AM1mKR8IQJmDoa0s8SaNiaJZRM8N2llSTekEDLnpKqQ2x/6SNJCFX1GK6EnrABXNt1pWOGOSE
 sWN3ZzVb+jkC5EC5ywnkoN8rv14YRm8OtNOneyxcCm5waV6ltDY+htp
X-Developer-Key: i=msingh2127@gmail.com; a=ed25519;
 pk=ovdfAebwOSneWpC4XMCc7d3WfD6+yQ/WxX4HXjHzoWc=
X-Endpoint-Received: by B4 Relay for msingh2127@gmail.com/20261216 with auth_id=1898
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The Amlogic SC2 (S905X4) shares the S4 clock register layout, but the
Amlogic 5.4 vendor register map for SC2 lacks CLKCTRL_DEMOD_CLK_CTRL
(0x200). Both the demodulator core and the external ADC clock use
this register on S4.

Reuse the S4 PLL provider and clock IDs. A separate SC2 peripheral
clock table omits both clock paths and the demodulator bus gate while
preserving the IDs of the remaining clocks.

These two patches apply independently of the other SC2 series.

Testing: Booted next-20261217 with the combined SC2 and thermal patches
on a Jio JMSC200A (S905X4) into Debian 13.
eMMC ran at 50 MHz and SDIO enumerated in SDR104 mode. The clock
list contained neither demodulator nor ADC external clocks.

Tool use: Claude (Anthropic) and GPT (OpenAI) assisted with porting,
builds, hardware tests and drafting these notes.

---
Mayank Raut (2):
      dt-bindings: clock: amlogic: Add SC2 PLL and peripherals clock controllers
      clk: meson: s4: Add SC2 support

 .../clock/amlogic,s4-peripherals-clkc.yaml         |   4 +-
 .../bindings/clock/amlogic,s4-pll-clkc.yaml        |   4 +-
 drivers/clk/meson/s4-peripherals.c                 | 243 +++++++++++++++++++++
 drivers/clk/meson/s4-pll.c                         |   4 +
 4 files changed, 253 insertions(+), 2 deletions(-)
---
base-commit: 4ec6bc80cce1534fe02ad10f031a47952b7affa7
change-id: 20261219-sc2-clk-c3c16df667f7

Best regards,
--  
Mayank Raut <msingh2127@gmail.com>

