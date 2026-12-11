From: Joseph Telaak <joseph@telaak.dev>
Subject: [PATCH v7 0/6] clk: Add the Siflower SF19A2890 clock manager and
 peripheral clock and reset managers
Date: Thu, 10 Dec 2026 22:53:29 -0500
Message-Id: <20261210-sf19a2890-sysm-v7-0-5a360dda8091@telaak.dev>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIALlzG2sC/2XQ3U4DIRAF4FdpuBbDDLBQr3wP4wU/g0Vtq8uW2
 DT77rJV4yqXh8x3hsyFFRozFXa3ubCRai75eGjB3GxY2LnDE/EcW2YocAAQyEuCrUO7Fbycy56
 7AMkHjxCjZg29jZTyx7Xw4fErl5N/pjAtLd8TI72f2qbpd2yXy3Qcz9dvVFhefzaq/xsrcMGdS
 i4IE5NFeT/Rq3Mvt5EqW7oqrjxA57H5iCl4g5JUgs7LtR86L5v3wvhgrJTOms6rlcfuYlUt3ie
 CoLaakDqv1152XjevvFPKiejBxM4Pa687PzQPFqzRAcRg8Y+f5/kTpdq/0hQCAAA=
X-Change-ID: 20261102-sf19a2890-sysm-ac1fbcb21dd5
To: Stephen Boyd <sboyd@kernel.org>, Brian Masney <bmasney+clk@redhat.com>, 
 Jerome Brunet <jbrunet+clk@baylibre.com>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Philipp Zabel <p.zabel@pengutronix.de>
Cc: Thomas Bogendoerfer <tsbogend@alpha.franken.de>, 
 Chuanhong Guo <gch981213@gmail.com>, Yao Zi <me@ziyao.cc>, 
 =?utf-8?q?Uwe_Kleine-K=C3=B6nig?= <u.kleine-koenig@baylibre.com>, 
 linux-mips@vger.kernel.org, linux-clk@vger.kernel.org, 
 devicetree@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Brian Masney <masneyb@kernel.org>, Joseph Telaak <joseph@telaak.dev>, 
 Conor Dooley <conor.dooley@microchip.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796961213; l=11672;
 i=joseph@telaak.dev; s=20261104; h=from:subject:message-id;
 bh=9Ft32zq9G7ooPPfMsgXYlMJRcBXDRIPbeT7/U0UYFqU=;
 b=FsWFs/wOtt+Zm7jKglvfYlBmiriTqRH9n+pMpop5YmcRcdS80Gn19uRnI60xiwYZUc257EW6o
 0AsxZYsH0nWBb1gCAVs8WA+LRaUxPvVli4eMITf4zxTx6dp9GdfZQ06
X-Developer-Key: i=joseph@telaak.dev; a=ed25519;
 pk=oQI+UfddlZ0wK2ac4WKOGNjUl1ZEN8j9ZVFSqEDoNP0=
X-Endpoint-Received: by B4 Relay for joseph@telaak.dev/20261104 with auth_id=1404
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The Siflower SF19A2890, a MIPS SoC for home routers, has a clock manager
with its PLLs and the muxes and dividers that feed the CPU, the buses
and the peripherals, and for each peripheral block a small clock and
reset manager with its gates, its resets and a bus output enable. This
series adds bindings and drivers for both. The peripheral managers'
resets have a reset driver of their own, which binds to an auxiliary
device that their clock driver creates.

The drivers are based on Chuanhong Guo's, from his SF19A2890 branch [1].
The peripheral managers' binding is rewritten: Chuanhong's described
every block with one compatible and its bit layout in properties
(siflower,valid-gates, siflower,reset-masks and so on); here each block
has its own compatible and the layouts are tables in the drivers. Clock
N of a block is its input clock N, gated.

Following Conor's review of Chuanhong's SF21 clock binding, the header
has no count at its end.

The GIC timer runs from the CPU clock and probes before the platform
bus, so the clock manager registers that clock and its PLLs from
CLK_OF_DECLARE_DRIVER and the other clocks from a platform driver.

Patch 1 is Brian's clk core change for that split, carried as he posted
it: a consumer that finds a clk_hw before its registration has finished
now gets -EPROBE_DEFER instead of a NULL clk_core, and
of_clk_hw_onecell_get() reads the table with READ_ONCE(), which patch 3
pairs with WRITE_ONCE().

The drivers depend on MACH_SIFLOWER_MIPS, which the MIPS series adds
[2]. I've suggested it go through the MIPS tree with that series [3].
Until it lands the drivers build with COMPILE_TEST; if both series are
ready in the same cycle, an immutable branch with that patch could bring
it into the clk tree.

Tested on a GL.iNet GL-SFT1200: the rates in clk_summary match the
vendor firmware's (CMN PLL 1.5 GHz, buses 300, 300 and 375 MHz, PBUS
100 MHz, UART 125 MHz, GMAC reference 125 MHz, USB PHY reference
50 MHz), and the CPU clock reads 800 MHz, the rate the GIC timer was
checked at against a reference clock with the MIPS series; the console,
DDR and buses survive the unused clock sweep; the UART, SPI NAND, I2C,
GPIO, GMAC, USB and watchdog drivers probe with these clocks and resets;
and the I2C controller works again after an unbind and bind, which
cycles its reset. v4 was booted again on the same board: the GIC timer
runs from the early CPU clock (0.02 s off the host over 292 s), the
other clocks come from the platform driver at the same rates, with no
orphans or deferred devices, and the same drivers probe.
v5 was booted on the same board too: each of the twelve peripheral
clock and reset managers binds and gets a reset device of its own, which
the new reset driver serves, at the same rates and with no orphans or
deferred devices, and an I2C unbind and bind asserts and releases its
reset bit.
v7 was booted on the same board with the other SF19A2890 series: no
orphans or deferred devices, and the GMAC, the switch, the USB
controller with a device enumerated and the USB PHY probe and come out
of reset through the shared regmap. None of the 18 muxdivs has
MUXDIV_USE_NCO set. Gating usb_axim while the USB device re-enumerates
stalls the CPUs and hangs the SoC, which is why it stays critical.

[1] https://github.com/981213/linux/commits/siflower-7.1
[2] https://patch.msgid.link/20261126-sf19a2890-mips-v3-1-1f808d38ab37@telaak.dev
[3] https://lore.kernel.org/all/CAPY4CJ6wCWTVUdPeGuWGddjAQW_R9U7uXtpCcpUA6RHAQ+hkDw@mail.gmail.com/

---
Changes in v7:
- Drop v6's patch 1, MACH_SIFLOWER_MIPS, so that only the MIPS series
  carries it (Thomas).
- Patch 1 (new): Brian's "clk: Allow handing out a clk_hw before
  registration is complete", tested on the board with this series and
  carried as he posted it, except that it no longer sets clk->dev, which
  clk-next has since removed.
- Patch 3: put the clocks registered at probe in the provider data and
  take them out again with WRITE_ONCE(), paired with patch 1's
  READ_ONCE() (Brian).
- Patch 3: say why the bus and DDR PHY clocks are critical, that a rate
  request keeps a muxdiv's parent and only picks a divider, and why
  set_parent leaves MUXDIV_USE_NCO alone: no muxdiv of the board uses
  it, and the driver supports only the ratio divider (Brian).
- Patch 3: drop CLK_SET_RATE_NO_REPARENT from the CPU clock, which had
  no effect (Brian).
- Patch 3: keep the muxdivs' own ops rather than
  clk_hw_register_composite_pdata(). A composite clock is allocated and
  registered in one call, so it cannot be put in the provider data
  before it registers, which its orphans in the peripheral managers need
  (Brian).
- Patch 5: say why usb_axim is critical, measured on the board, and that
  it can stop being critical once the dwc2 binding takes the clock
  (Brian).
- Patch 5: keep the mask of the block's gates and test it when the bus
  output goes off, instead of clearing other bits at probe (Brian).
- Patches 5 and 6: the clock driver creates an MMIO regmap, and the
  reset driver gets it with dev_get_regmap() instead of the mapped
  registers as platform data (Brian). Philipp's Reviewed-by on v6's
  reset driver is not added, since the driver changed.
- Link to v6: https://patch.msgid.link/20261125-sf19a2890-sysm-v6-0-181875c10682@telaak.dev

Changes in v6:
- Patch 1: move the kmalloc.h override to the MIPS series, as a patch of
  its own, and say in the help what the kernel leaves out (Brian).
- Patch 3: put each clock registered at probe in the provider data
  before registering it, so that its orphans find it as it registers
  (Brian, Sashiko).
- Patches 3, 5 and 6: add blank lines before returns (Brian).
- Patch 5: prefix the gate names with gate_, so that names like gpio and
  wdt cannot collide with another provider's clocks (Brian).
- Patch 5: order the declarations in probe longest first, put each gate
  in the provider data before registering it, and suppress the bind
  attributes, as patch 3 does (Brian).
- Patches 5 and 6: allocate with devm_kzalloc_flex(), devm_kzalloc_objs()
  and devm_kzalloc_obj() (Philipp).
- Patch 6: move the comment on the reset masks that cover several bits
  to the masks field (Philipp).
- Patch 6: depend on OF, since the driver only matches by its parent's
  OF node (Sashiko, kernel test robot).
- Link to v5: https://patch.msgid.link/20261123-sf19a2890-sysm-v5-0-4ba44a0db17d@telaak.dev

Changes in v5:
- Patches 2 to 5 were patches 1 to 4 in v4.
- Patch 1 (new): add MACH_SIFLOWER_MIPS, patch 2 of the MIPS series
  without its MAINTAINERS line, for an immutable branch between the clk
  and MIPS trees (Brian, Sashiko).
- Patches 3 and 5: make myself the author, with Chuanhong's
  Co-developed-by and Signed-off-by and a Link to his commit, in place of
  the lists of my changes (Brian).
- Patch 3: hand out each clock registered at probe as soon as it is
  registered, and leave the orphans to the clock framework (Brian,
  Sashiko).
- Patch 5: describe the driver at a higher level in the commit message
  (Brian).
- Patch 5: move the resets to a reset driver, patch 6, which binds to an
  auxiliary device that the clock driver creates; drop Philipp's
  Reviewed-by, since the reset code moved (Brian).
- Link to v4: https://patch.msgid.link/20261122-sf19a2890-sysm-v4-0-bbfe1c495e2e@telaak.dev

Changes in v4:
- Patch 2: register only the CPU clock and the PLLs it may run from
  early, from CLK_OF_DECLARE_DRIVER, and the other clocks from a
  platform driver (Brian).
- Patch 2: compute the PLL rate with div_u64() on the parent rate,
  without first dividing it by refdiv (Brian).
- Patch 2: map the mux values with a table and clk_mux_val_to_index()
  and clk_mux_index_to_val(); a value outside the table now leaves the
  clock an orphan instead of reading as the 40 MHz oscillator (Brian).
- Patch 2: change only the source field when setting a mux parent,
  keeping MUXDIV_USE_NCO (Brian).
- Patch 2: drop CLK_SET_RATE_PARENT from the CPU clock, which had no
  effect: the PLLs cannot change rate (Brian).
- Patch 2: join lines that fit and add blank lines (Brian).
- Link to v3: https://patch.msgid.link/20261116-sf19a2890-sysm-v3-0-b07bc7833a87@telaak.dev

Changes in v3:
- Patches 1 and 2: name the NPU clock CLK_MUXDIV_NPU_PE, without the _CLK
  suffix that no other clock has (Brian).
- Patch 3: add Conor's Ack.
- Patch 4: take the spinlock with guard(spinlock_irqsave) (Philipp).
- Patch 4: explain each multi-bit reset group in the commit message, not
  just the GMAC's (Philipp).
- Patch 4: add Philipp's Reviewed-by.
- Link to v2: https://patch.msgid.link/20261111-sf19a2890-sysm-v2-0-d2fcb723e4f1@telaak.dev

Changes in v2:
- Write my notes on Chuanhong's patches as lists, with Co-developed-by.
- Use GPL-2.0-only, not the deprecated GPL-2.0 identifier, in the clock
  header's SPDX line.
- Add a MAINTAINERS entry for the drivers, their bindings and the
  headers, with an F: line per driver, since drivers/clk/siflower/ will
  also hold the SF21 drivers.
- Include <linux/device-id/of.h> instead of <linux/mod_devicetable.h>
  (Uwe).
- Word the error messages the same way, and use the current SPDX
  identifiers in the new files.
- Explain in the commit message why some resets cover more than one bit
  (Philipp, Chuanhong).
- Patch 1: add Conor's Ack.
- Patch 2: with the PLL's fractional modulator on, scale the fraction by
  the reference rate, not by the integer VCO rate; and reject a rate of 0
  in the mux dividers instead of dividing by it.
- Patch 3: add include/dt-bindings/clock/siflower,sf19a2890-periph-crm.h,
  naming the clocks and resets of each manager, instead of listing the
  resets in the description; patch 4 indexes its tables by it (Conor).
- Patch 4: no comma after the match table's sentinel (Uwe).
- Link to v1: https://patch.msgid.link/20261104-sf19a2890-sysm-v1-0-a4fac07df823@telaak.dev

---
Brian Masney (1):
      clk: Allow handing out a clk_hw before registration is complete

Joseph Telaak (5):
      dt-bindings: clock: Add Siflower SF19A2890 clock manager
      clk: siflower: Add SF19A2890 clock manager driver
      dt-bindings: clock: Add Siflower SF19A2890 peripheral clock/reset managers
      clk: siflower: Add SF19A2890 peripheral clock driver
      reset: Add Siflower SF19A2890 peripheral reset driver

 .../bindings/clock/siflower,sf19a2890-clk.yaml     |  57 +++
 .../clock/siflower,sf19a2890-periph-crm.yaml       | 166 +++++++
 MAINTAINERS                                        |  12 +
 drivers/clk/Kconfig                                |   1 +
 drivers/clk/Makefile                               |   1 +
 drivers/clk/clk.c                                  |  27 +-
 drivers/clk/siflower/Kconfig                       |  24 +
 drivers/clk/siflower/Makefile                      |   3 +
 drivers/clk/siflower/clk-sf19a2890-periphcrm.c     | 321 +++++++++++++
 drivers/clk/siflower/clk-sf19a2890.c               | 514 +++++++++++++++++++++
 drivers/reset/Kconfig                              |  13 +
 drivers/reset/Makefile                             |   1 +
 drivers/reset/reset-sf19a2890-periphcrm.c          | 191 ++++++++
 include/dt-bindings/clock/siflower,sf19a2890-clk.h |  27 ++
 .../clock/siflower,sf19a2890-periph-crm.h          |  87 ++++
 15 files changed, 1441 insertions(+), 4 deletions(-)
---
base-commit: c3c3f8335c27dbba9bdd330ff30250380f67fac1
change-id: 20261102-sf19a2890-sysm-ac1fbcb21dd5

Best regards,
--  
Joseph Telaak <joseph@telaak.dev>

