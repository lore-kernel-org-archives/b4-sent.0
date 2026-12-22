From: Mayank Raut <msingh2127@gmail.com>
Subject: [PATCH v2 0/4] clk: meson: Add Amlogic SC2 clock controllers
Date: Tue, 22 Dec 2026 09:07:52 +0000
Message-Id: <20261222-sc2-clk-v2-0-028b71d9e1a6@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAOg9KmsC/2WOQQ6CMBBFr0K6dgytphVX3MOwaIcpVKGYFgmGc
 HcpunP5Jn/e/wuLFBxFds0WFmhy0Q1+A3HIGLbaNwSu3piJXEgueAERBWD3ADwhl7WVUlnFtvQ
 zkHXzbrpVX44vcycc03tKGB0JTNAe23RKInMGT/MIP/sual0ch/DeF0086f7LJw45XAouVC1IW
 TJl02vXHXHoWbWu6wemR/6r1wAAAA==
X-Change-ID: 20261219-sc2-clk-c3c16df667f7
In-Reply-To: <20261219-sc2-clk-v1-0-89127d2e7feb@gmail.com>
References: <20261219-sc2-clk-v1-0-89127d2e7feb@gmail.com>
To: Neil Armstrong <neil.armstrong@linaro.org>, 
 Jerome Brunet <jbrunet@baylibre.com>, Stephen Boyd <sboyd@kernel.org>, 
 Brian Masney <bmasney+clk@redhat.com>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: Kevin Hilman <khilman@baylibre.com>, 
 Martin Blumenstingl <martin.blumenstingl@googlemail.com>, 
 Yu Tu <yu.tu@amlogic.com>, linux-amlogic@lists.infradead.org, 
 linux-clk@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, linux-kernel@vger.kernel.org, 
 Jian Hu <jian.hu@amlogic.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797930473; l=3692;
 i=msingh2127@gmail.com; s=20261216; h=from:subject:message-id;
 bh=vBbOo8Z6vJkqRNL5d6zAG/2wN9c2DAAhyswrlbUS5wA=;
 b=wVplOaq6jL/f+lON/MsLkQT/RL9C5Dljmyi67J/DfndSP3MXFzCNQxp9OCQhSNRcqqNulIrye
 bh8o2b5smooBhz/8DjCE6dkcVoWV8uDvR9zOxL9ysYZqa7KFbM66ZHp
X-Developer-Key: i=msingh2127@gmail.com; a=ed25519;
 pk=ovdfAebwOSneWpC4XMCc7d3WfD6+yQ/WxX4HXjHzoWc=
X-Endpoint-Received: by B4 Relay for msingh2127@gmail.com/20261216 with auth_id=1898
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

SC2 and S4 need separate clock data while sharing the common code [1].
The SC2 HiFi PLL uses a binary fractional base of 2^17 instead of
100000, and SC2 lacks the demodulator clock control register, which
on S4 also drives the external ADC clock. SC2 has the same HDCP22
gate and HDCP22 ESM and SKP clocks as S4 [2].

Keep the common clock IDs and definitions. An optional second table
fills holes in the common table for each SoC. The same lookup handles
registration and device tree requests.

This series covers the clocks needed for initial SC2 board support.
It does not add the SC2-only PCIe PLL, DSU or additional peripheral
clocks.

Testing: Checked both binding schemas on next-20261217. Host-side
checks compared the S4 and SC2 clock tables against the original S4
table and exercised the HiFi fractional rate calculations for both
SoCs.

Booted the combined SC2 series on a Jio JMSC200A. Both providers
bound. The clock summary listed the HDCP22 gate and the HDCP22 ESM
and SKP clocks, and no demodulator or external ADC clocks. It
reported 3612671998 Hz for the HiFi DCO and 1806335999 Hz for its
output. eMMC ran at 50 MHz, SDIO at SDR104 and Ethernet at 100 Mb/s.
Unused clock and power-domain shutdown were disabled. I did not
change PLL rates, enable the HDCP22 clocks or test on S4 hardware.

[1] https://lore.kernel.org/r/e6eac847-05cb-4488-af21-0c9c62e297bf@amlogic.com
[2] https://lore.kernel.org/r/25249fa0-cb0c-4102-be2c-9e37f225ef1b@amlogic.com

Tool use: Claude (Anthropic) and GPT (OpenAI) assisted with porting,
review, builds, hardware tests and drafting the submission.

---
Changes in v2:
- Add separate SC2 match data for both controllers instead of reusing
  the S4 data.
- Use a HiFi PLL fractional base of 2^17 on SC2.
- Omit the demodulator gate and the demodulator and external ADC clock
  paths on SC2. Keep the HDCP22 clocks, which SC2 shares with S4.
- Share the clock tables through an optional per-SoC table instead of
  duplicating them for SC2.
- Split the common helper, PLL and peripheral changes.
- Update the titles of both binding schemas to include SC2.
- Link to v1: https://lore.kernel.org/r/20261219-sc2-clk-v1-0-89127d2e7feb@gmail.com

To: Neil Armstrong <neil.armstrong@linaro.org>
To: Jerome Brunet <jbrunet@baylibre.com>
To: Stephen Boyd <sboyd@kernel.org>
To: Brian Masney <bmasney+clk@redhat.com>
To: Rob Herring <robh@kernel.org>
To: Krzysztof Kozlowski <krzk+dt@kernel.org>
To: Conor Dooley <conor+dt@kernel.org>
To: Yu Tu <yu.tu@amlogic.com>
To: Kevin Hilman <khilman@baylibre.com>
To: Martin Blumenstingl <martin.blumenstingl@googlemail.com>
Cc: linux-amlogic@lists.infradead.org
Cc: linux-clk@vger.kernel.org
Cc: devicetree@vger.kernel.org
Cc: linux-arm-kernel@lists.infradead.org

---
Mayank Raut (4):
      dt-bindings: clock: amlogic: Add SC2 PLL and peripheral controllers
      clk: meson: Allow SoC-specific entries in a shared clock table
      clk: meson: s4: Add SC2 PLL controller data
      clk: meson: s4: Add SC2 peripheral controller data

 .../clock/amlogic,s4-peripherals-clkc.yaml         |   6 +-
 .../bindings/clock/amlogic,s4-pll-clkc.yaml        |   6 +-
 drivers/clk/meson/meson-clkc-utils.c               |  13 ++-
 drivers/clk/meson/meson-clkc-utils.h               |   2 +
 drivers/clk/meson/s4-peripherals.c                 |  23 +++-
 drivers/clk/meson/s4-pll.c                         | 129 ++++++++++-----------
 6 files changed, 104 insertions(+), 75 deletions(-)
---
base-commit: 4ec6bc80cce1534fe02ad10f031a47952b7affa7
change-id: 20261219-sc2-clk-c3c16df667f7

Best regards,
--  
Mayank Raut <msingh2127@gmail.com>

