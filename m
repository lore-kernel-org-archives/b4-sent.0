From: Jian Hu <jian.hu@amlogic.com>
Subject: [PATCH RFT v4 00/14] clk: meson: Refactor PLL pre-divider as a
 divider clock
Date: Thu, 10 Dec 2026 19:25:35 +0800
Message-Id: <20261210-meson_refactor_n-v4-0-c9c808b4a7ad@amlogic.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAC+MGmsC/2WNTQrCMBCFr1JmbSRJ01hcufIA4k5KCemkHTCJJ
 FKU0rsbsnX5/r63QcZEmOHcbJBwpUwxFKEODdjFhBkZTUWD5FILITXzmGMYEzpj3zGNgTnNT9q
 iEKZrocxeJaNPRT7gdr3DUMyFcml/683a1qgSJRf/xLVlnLm+M0pp7qaeX4x/xpns0UYPw77vP
 6lRuX23AAAA
X-Change-ID: 20261126-meson_refactor_n-f6076ce11a53
To: Stephen Boyd <sboyd@kernel.org>, Brian Masney <bmasney+clk@redhat.com>, 
 Jerome Brunet <jbrunet+clk@baylibre.com>, 
 Neil Armstrong <neil.armstrong@linaro.org>, 
 Jerome Brunet <jbrunet@baylibre.com>, Kevin Hilman <khilman@baylibre.com>, 
 Martin Blumenstingl <martin.blumenstingl@googlemail.com>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Michael Turquette <mturquette@baylibre.com>
Cc: Carlo Caione <ccaione@baylibre.com>, linux-clk@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-amlogic@lists.infradead.org, 
 linux-arm-kernel@lists.infradead.org, devicetree@vger.kernel.org, 
 Jian Hu <jian.hu@amlogic.com>, Sashiko <sashiko-bot@kernel.org>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796901972; l=7588;
 i=jian.hu@amlogic.com; s=20260415; h=from:subject:message-id;
 bh=UnuX1wTEADmjFbNrKYw2cIiixSuJI5+DSW+d9F17zKQ=;
 b=0jEeVCcOgmnDbx5Vhjg/56MHhHQSYqk154qoKe7C4zqoe7yknnsv6TeAv4PkRKHHIarcAJRYM
 yfXVGUI54/lBB6PpYnZY5xGlyKJJYe91tVVUYeycUXJcOGlsCH9e94H
X-Developer-Key: i=jian.hu@amlogic.com; a=ed25519;
 pk=zHUE+rNtH9z+Sb8au1/elWknjFQmy5QDVkBoxleuOIA=
X-Endpoint-Received: by B4 Relay for jian.hu@amlogic.com/20260415 with auth_id=735
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This series refactors the Meson PLL driver to remove the dedicated
PLL pre-divider (N) parameter from the PLL implementation and model it
as a separate divider clock.

Currently, the Meson PLL driver models the PLL pre-divider using a
dedicated n field in struct meson_clk_pll_data. This makes the
pre-divider part of the PLL-specific implementation, although the
Common Clock Framework already provides a generic divider clock.

The pre-divider is not intended to be dynamically adjusted. Each PLL
has a fixed N value as part of its configuration. Most PLLs use N = 1,
while a few special cases use N = 3 to satisfy their PLL input frequency
constraints. Modeling the pre-divider as a separate divider clock
removes PLL-specific handling and simplifies the PLL driver.

The series updates the Amlogic SoC clock drivers to use standalone
pre-divider clocks, with the PLL DCO taking the pre-divider clock as
its parent instead of the input clock directly. It also adds the
required clock IDs.

Some Amlogic PLL pre-dividers read as zero after reset, which
does not produce a usable clock. The existing divider implementation
reports the parent rate for a zero divisor, potentially hiding this
invalid state. In addition, when the requested pre-divider rate equals
the parent rate, the divider must be configured with a divisor of 1.
The zero value read from the register after reset must not prevent the
divider from being configured correctly.

To address these issues, the series introduces
CLK_DIVIDER_INVALID_ZERO, allowing dividers with an invalid zero
value to report a rate of zero instead of incorrectly reporting the
parent rate.

The series is organized as follows:

 Patch 1 fixes a division by zero in divider_ro_determine_rate(), reported
 by sashiko-bot: the register value decoded by _get_div() can be zero when
 the divider table does not describe it, or when CLK_DIVIDER_ONE_BASED is
 used. The function then either asks the parent to round a rate of zero
 (with CLK_SET_RATE_PARENT) or divides by zero. A zero divisor is now
 treated as a bypass when CLK_DIVIDER_ALLOW_ZERO is set, and as a divisor
 of one with a warning otherwise.

 Patch 2 adds CLK_DIVIDER_INVALID_ZERO, so a divider whose zero value is
 not usable reports 0 Hz instead of the parent rate.

 Patch 3 widens the clk-regmap divider flags to 16 bits, to make room for
 the new flag.

 Patch 4 adds the clock IDs of the PLL pre-divider clocks.

 Patches 5-13 Model the PLL pre-divider as a divider clock for each SoC.

 Patch 14 removes the dedicated n parameter and turns the PLL tables into
 plain multiplier arrays, as the multipliers are the only thing left in
 them.

Tested on: T7, C3, S4, S7, AXG, GXL, SM1 and A1.

Signed-off-by: Jian Hu <jian.hu@amlogic.com>
---
Changes in v4:
- Rebase to clk-amlogic.
- Drop RFC and keep RFT.
- Add a fix for the division by zero in divider_ro_determine_rate()
  reported by sashiko-bot, and handle CLK_DIVIDER_ALLOW_ZERO in _get_div().
- Update comments for CLK_DIVIDER_ONE_BASED.
- Drop comments for CLK_DIVIDER_INVALID_ZERO.
- Drop CLK_GET_RATE_NOCACHE for pcie pre-divider.
- Restore gxbb_cts_encp_sel shift.
- Change the PLL table n to 1 for AXG and Meson8b, so the pre-divider is not
  applied twice.
- Clamp to the min/max multiplier and return 0 instead of -ENODATA in
  meson_clk_get_pll_range.
- Make the upper clamp effective again in determine_rate(): the final multiplier
  check now only rejects a multiplier below the minimum, so a request above the
  range is clamped to the highest multiplier. This brings back the S7 GP0 VCO
  behaviour where a 4 GHz VCO request returns 3.19 GHz instead of -EINVAL. (Carlo)
- Link to v3: https://lore.kernel.org/r/20261201-meson_refactor_n-v3-0-f85a4460fd80@amlogic.com

Changes in v3:
- Rebase to clk-amlogic.
- return -EINVAL when divisor equals 0 in divider_ro_determine_rate().
- Separate patch for widen the divider flags.
- Split the SoC changes for prediv clock.
- Add CLK_DIVIDER_ONE_BASED for RO prediv.
- Drop CLK_SET_RATE_PARENT for hdmi clock.
- Update the comment for prediv table.
- Add CLK_GET_RATE_NOCACHE for pcie prediv clock.
- Rework meson_clk_pll_determine_rate().
- Described with a pll_mult_range for contiguous table.
- Convert the table to a const unsigned int array.
- Link to v2: https://lore.kernel.org/r/20261029-meson_refactor_n-v2-0-ff4ac74e527b@amlogic.com

Changes in v2:
- Add CLK_DIVIDER_INVALID_ZERO.
- Add all SoCs prediv clock index.
- Support table for pll m.
- Fix the `determine` logic: when `best_parent_rate` equals 0,
recalculate a new `parent_rate`.
- Add all SoCs pll prediv clocks.
- Link to v1: https://lore.kernel.org/r/20260923-meson_refactor_n-v1-0-3a8ce27121a2@amlogic.com

---
Jian Hu (14):
      clk: divider: Fix a division by zero in divider_ro_determine_rate()
      clk: divider: Add CLK_DIVIDER_INVALID_ZERO flag
      clk: meson: clk-regmap: Widen the divider flags to 16 bits
      dt-bindings: clock: amlogic: Add PLL pre-divider clock IDs
      clk: meson: axg: Model the PLL pre-divider as a divider clock
      clk: meson: a1: Model the PLL pre-divider as a divider clock
      clk: meson: c3: Model the PLL pre-divider as a divider clock
      clk: meson: gxbb: Model the PLL pre-divider as a divider clock
      clk: meson: g12a: Model the PLL pre-divider as a divider clock
      clk: meson: meson8: Model the PLL pre-divider as a divider clock
      clk: meson: s4: Model the PLL pre-divider as a divider clock
      clk: meson: s7: Model the PLL pre-divider as a divider clock
      clk: meson: t7: Model the PLL pre-divider as a divider clock
      clk: meson: pll: Remove the dedicated n parameter

 drivers/clk/clk-divider.c                       |  45 ++--
 drivers/clk/meson/a1-pll.c                      |  63 ++++--
 drivers/clk/meson/axg.c                         | 201 +++++++++++-------
 drivers/clk/meson/c3-pll.c                      |  93 +++++++--
 drivers/clk/meson/clk-pll.c                     | 232 +++++++++++----------
 drivers/clk/meson/clk-pll.h                     |  14 +-
 drivers/clk/meson/clk-regmap.h                  |   2 +-
 drivers/clk/meson/g12a.c                        | 263 ++++++++++++++++++------
 drivers/clk/meson/gxbb.c                        | 259 ++++++++++++++---------
 drivers/clk/meson/meson8-ddr.c                  |  28 ++-
 drivers/clk/meson/meson8b.c                     | 209 +++++++++++--------
 drivers/clk/meson/s4-pll.c                      | 121 ++++++++---
 drivers/clk/meson/s7-pll.c                      |  31 ++-
 drivers/clk/meson/t7-pll.c                      | 180 ++++++++++++----
 include/dt-bindings/clock/amlogic,a1-pll-clkc.h |   3 +
 include/dt-bindings/clock/amlogic,c3-pll-clkc.h |   3 +
 include/dt-bindings/clock/amlogic,s4-pll-clkc.h |   4 +
 include/dt-bindings/clock/amlogic,s7-pll-clkc.h |   1 +
 include/dt-bindings/clock/amlogic,t7-pll-clkc.h |   6 +
 include/dt-bindings/clock/axg-clkc.h            |   5 +
 include/dt-bindings/clock/g12a-clkc.h           |   8 +
 include/dt-bindings/clock/gxbb-clkc.h           |   4 +
 include/dt-bindings/clock/meson8-ddr-clkc.h     |   1 +
 include/dt-bindings/clock/meson8b-clkc.h        |   4 +
 include/linux/clk-provider.h                    |   3 +
 25 files changed, 1213 insertions(+), 570 deletions(-)
---
base-commit: a4b9f7723cd96be08908ebf3928efe5c3a835884
change-id: 20261126-meson_refactor_n-f6076ce11a53

Best regards,
-- 
Jian Hu <jian.hu@amlogic.com>

