From: Yuugo Yoneda <yogo.0917.sabu@gmail.com>
Subject: [PATCH RFC v4 00/13] SiRF AT550 / YPL514si initial RAM-boot
 platform support
Date: Sun, 20 Dec 2026 16:02:30 +0900
Message-Id: <20261220-at550-rfc-v1-v4-0-15a6f2a10d4e@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/22NQQ6CMBBFr0K6tqYzWGldmZh4ALfGRVsK1AiYF
 omGcHcLbggxmc2f/Pf+QIL1zgZySAbibe+Ca5sYdpuEmEo1paUuj5kgwz0AZFR1nDPqC0N7oMg
 lgOAKCytIRJ7eFu49667kcj6R2+8ZXvpuTTeJplrlQtf6zzzaw1z+74/HKBeZ5FlqtEB+LGvlH
 lvT1rO6xwWMsIIxwpqlTOYsE1LjGk6X8Ho5jXCBiMCYkIB6CY/j+AWQbVXVOQEAAA==
X-Change-ID: 20261117-at550-rfc-v1-2591185a2fe8
To: linux-arm-kernel@lists.infradead.org, devicetree@vger.kernel.org
Cc: Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Thomas Gleixner <tglx@kernel.org>, 
 Radu Rendec <radu@rendec.net>, Daniel Lezcano <daniel.lezcano@kernel.org>, 
 Dmitry Torokhov <dmitry.torokhov@gmail.com>, Ulf Hansson <ulfh@kernel.org>, 
 Adrian Hunter <adrian.hunter@intel.com>, Jonathan Corbet <corbet@lwn.net>, 
 Shuah Khan <skhan@linuxfoundation.org>, 
 Randy Dunlap <rdunlap@infradead.org>, Russell King <linux@armlinux.org.uk>, 
 Arnd Bergmann <arnd@arndb.de>, 
 Alexandre Belloni <alexandre.belloni@bootlin.com>, 
 Linus Walleij <linusw@kernel.org>, Drew Fustini <fustini@kernel.org>, 
 =?utf-8?q?Uwe_Kleine-K=C3=B6nig?= <u.kleine-koenig@baylibre.com>, 
 linux-kernel@vger.kernel.org, linux-input@vger.kernel.org, 
 linux-mmc@vger.kernel.org, linux-doc@vger.kernel.org, soc@lists.linux.dev, 
 Yuugo Yoneda <yogo.0917.sabu@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797750156; l=9051;
 i=yogo.0917.sabu@gmail.com; s=ypl514-20261117; h=from:subject:message-id;
 bh=IeAWKpbI+DA63VVYq0OfAscsu232kwPqctK4gIKm8us=;
 b=66YOAABdwtbDBgnEnw+YS6bbZXH1nMEofJAdfHkPUnmylKgamyPGVtoi8QmQmItIBRz6qzNaQ
 4gexyV+cj/wBwyMF5D3XP7IMZPpNJ7GPrzmRK/piPBv4jo6GgbywLG4
X-Developer-Key: i=yogo.0917.sabu@gmail.com; a=ed25519;
 pk=TIQ8Tk4xQrxyn8rmk3GI2f5qg/kO6g2KZm7YOOyBHeg=
X-Endpoint-Received: by B4 Relay for yogo.0917.sabu@gmail.com/ypl514-20261117 with auth_id=1550
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This RFC adds initial platform support for the SiRF AT550 SoC
(ARM1136 r1p5, MIDR 0x4117b365) and the Yupiteru YPL514si portable
navigation device on top of 7.4-rc3.

The platform boots from RAM via a Windows CE bootloader trampoline using
standard IRQCHIP_DECLARE, TIMER_OF_DECLARE, common clock, polled input,
SDHCI PIO, and simplefb paths. Firmware initializes SDRAM, peripheral
clocks, pin multiplexing, and the LCD before handoff. The bootloader
supplies the Linux-owned RAM range in memory@c0000000 and the
post-divider counter rate in clock-counter, reserves the framebuffer
via a no-map reserved-memory node, and enables only handed-over
peripherals.

Validation status:
- Hardware: I booted v1, v2 and v4 on the YPL514si. v4 reached
  userspace and ran normally; after several minutes idle, uptime and
  date kept advancing as expected. The CE handoff logs of two v4 boots
  show the same 32 MiB Linux allocation at 0xc1e00000 (8192 PFNs) as
  v2, measured counter clocks of 124700660 and 124757370 Hz, and all
  three gated peripherals enabled.
- Local builds/checks for v4: at550_defconfig Image, DTB and modules
  build (W=1), and multiplatform CONFIG_SMP=y + CONFIG_ARCH_AT550=y
  object builds of the changed drivers (W=1). Bindings, DTS and the
  touchscreen driver are unchanged from v3.

Tool use:
- v1-v3 were largely generated with an LLM coding assistant. The v4
  changes to irq-at550.c, timer-at550.c and sdhci-at550.c and their
  changelogs were drafted with an AI coding assistant (Claude Code)
  from the review comments on v1-v3.
- I checked the diff from v3 and verified on real hardware that,
  after booting and leaving the system running for a few minutes,
  uptime and date continue to advance as expected.

Scope of this RFC:
- I have deliberately kept this series to the RAM-boot platform
  bring-up and the firmware/DT handoff contract, and have not
  extended testing beyond that scope.
- Peripheral clock tree control, pinctrl, cold boot, SDHCI DMA
  translation, and suspend/resume are not implemented in this
  series.
- The board DTS restricts SD to 25 MHz PIO, 3.3 V only, no MMC,
  and no SDIO. SD writes and card removal were intentionally
  not exercised.
- Register layouts were cross-checked against a third-party
  AT551 draft datasheet and observed CE mappings, which is not
  a complete AT550 hardware specification.

I would appreciate early feedback on the overall platform split and the
firmware/DT handoff contract before extending clock, pinctrl, or DMA
support.

Signed-off-by: Yuugo Yoneda <yogo.0917.sabu@gmail.com>
---
Changes in v4:
- irq-at550.c: describe the hardware in the changelog instead of the
  bring-up history, sort the Kconfig and Makefile entries, use tabular
  struct initializers, declare loop variables in the scope where they
  are used, replace the chip ID and "no IRQ" magic numbers with
  defines, and add blank lines to structure the code (Thomas Gleixner).
- timer-at550.c: drop the counter re-check after programming MATCH0;
  the minimum delta (at least 100 us) already covers the register
  writes. Define the STATUS, ENABLE and DIVIDER bits with BIT() and
  GENMASK() (Linus Walleij). Apply the same changelog and coding style
  changes as for irq-at550.c.
- sdhci-at550.c: fix the comment that wrongly mentioned PCI, and drop
  SDHCI_QUIRK2_NO_1_8_V, as 1.8 V support is a board property already
  described by "no-1-8-v" in the board DTS (Adrian Hunter).
- Link to v3: https://patch.msgid.link/20261127-at550-rfc-v1-v3-0-f2221008912b@gmail.com

Changes in v3:
- Drop redundant <linux/mod_devicetable.h> includes from at550-ts.c and
  sdhci-at550.c, as <linux/platform_device.h> already provides struct
  of_device_id (Uwe Kleine-König).
- List clocks before interrupts in sirf,at550-timer.yaml (properties,
  required, and example), sirf,at550-ts.yaml, and
  sirf,at550-sdhci.yaml to follow canonical DT schema property order.
- Link to v2: https://patch.msgid.link/20261121-at550-rfc-v1-v2-0-b0309d0789b2@gmail.com

Changes in v2:
- Use my real name (Yuugo Yoneda) in author headers, MAINTAINERS, DT
  binding maintainers, and Signed-off-by trailers.
- Split the monolithic bindings and platform patches into 13 commits
  following subsystem and SoC conventions, and rewrite commit logs and
  cover letter directly.
- Select CPU_ARM1136R1 instead of CPU_V6 in arch/arm/mach-at550/Kconfig
  (also avoiding !SMP conflicts in multiplatform builds), and disable
  CONFIG_ARCH_MULTI_V7 in at550_defconfig.
- Replace /memreserve/ with a /reserved-memory node using no-map in
  at550-ypl514si.dts so simplefb ioremap_wc() does not alias the ARM
  linear mapping.
- Update DT schemas to describe hardware instead of driver/firmware
  limits (allow optional interrupts/clocks in sirf,at550-ts.yaml and
  optional clocks in sirf,at550-sdhci.yaml, drop no-1-8-v from required
  in sirf,at550-sdhci.yaml, allow 1..6 match interrupts and maxItems: 1
  clock in sirf,at550-timer.yaml, and revise schema descriptions).
- Set IRQ_LEVEL on mapped level interrupts in irq-at550.c.
- Enable the timer clock before MMIO reads, disable the timer before
  reading/updating MATCH0, clear STATUS after writing MATCH0, and
  implement set_state_oneshot_stopped in timer-at550.c.
- Explicitly stop acquisition in at550_ts_close(), clear interrupts
  after mode changes, include mod_devicetable.h and bits.h (dropping
  unused bitfield.h), follow Input error-handling conventions, and fix
  coding style in at550-ts.c.
- Drop redundant ops/remove wrappers and premature caps/version checks,
  and include mod_devicetable.h in sdhci-at550.c.
- Sort subdir-y += sirf alphabetically with a trailing newline in
  arch/arm/boot/dts/Makefile, and fix strict dt-check-style node/property
  ordering and blank lines in at550.dtsi and at550-ypl514si.dts.
- Link to v1: https://patch.msgid.link/20261117-at550-rfc-v1-v1-0-5879573cb825@gmail.com

---
Yuugo Yoneda (13):
      dt-bindings: vendor-prefixes: add Yupiteru
      dt-bindings: arm: add SiRF AT550 and Yupiteru YPL514si
      dt-bindings: interrupt-controller: add SiRF AT550 interrupt controller
      irqchip/at550: Add SiRF AT550 interrupt controller driver
      dt-bindings: timer: add SiRF AT550 system timer
      clocksource/drivers/timer-at550: Add SiRF AT550 system timer driver
      dt-bindings: input: touchscreen: add SiRF AT550 touchscreen
      Input: add polled SiRF AT550 resistive touchscreen driver
      dt-bindings: mmc: add SiRF AT550 SDHCI host controller
      mmc: sdhci-at550: add SiRF AT550 programmed-I/O host driver
      ARM: at550: add SiRF AT550 platform support
      ARM: dts: sirf: add SiRF AT550 SoC and Yupiteru YPL514si board
      ARM: configs: add at550_defconfig

 Documentation/arch/arm/at550.rst                   |  56 +++++++
 Documentation/arch/arm/index.rst                   |   1 +
 .../devicetree/bindings/arm/sirf,at550.yaml        |  22 +++
 .../bindings/input/touchscreen/sirf,at550-ts.yaml  |  40 +++++
 .../interrupt-controller/sirf,at550-intc.yaml      |  46 ++++++
 .../devicetree/bindings/mmc/sirf,at550-sdhci.yaml  |  50 ++++++
 .../bindings/timer/sirf,at550-timer.yaml           |  51 ++++++
 .../devicetree/bindings/vendor-prefixes.yaml       |   2 +
 MAINTAINERS                                        |  17 ++
 arch/arm/Kconfig                                   |   1 +
 arch/arm/Makefile                                  |   1 +
 arch/arm/boot/dts/Makefile                         |   1 +
 arch/arm/boot/dts/sirf/Makefile                    |   2 +
 arch/arm/boot/dts/sirf/at550-ypl514si.dts          |  63 ++++++++
 arch/arm/boot/dts/sirf/at550.dtsi                  |  69 ++++++++
 arch/arm/configs/at550_defconfig                   |  35 +++++
 arch/arm/mach-at550/Kconfig                        |  13 ++
 arch/arm/mach-at550/Makefile                       |   2 +
 arch/arm/mach-at550/at550.c                        |  11 ++
 drivers/clocksource/Kconfig                        |   6 +
 drivers/clocksource/Makefile                       |   1 +
 drivers/clocksource/timer-at550.c                  | 174 +++++++++++++++++++++
 drivers/input/touchscreen/Kconfig                  |  10 ++
 drivers/input/touchscreen/Makefile                 |   2 +
 drivers/input/touchscreen/at550-ts.c               | 123 +++++++++++++++
 drivers/irqchip/Kconfig                            |   5 +
 drivers/irqchip/Makefile                           |   1 +
 drivers/irqchip/irq-at550.c                        | 153 ++++++++++++++++++
 drivers/mmc/host/Kconfig                           |  10 ++
 drivers/mmc/host/Makefile                          |   2 +
 drivers/mmc/host/sdhci-at550.c                     |  54 +++++++
 31 files changed, 1024 insertions(+)
---
base-commit: 666539eecdf4db623f5e3c3e55cf9f2dfad24aa4
change-id: 20261117-at550-rfc-v1-2591185a2fe8

Best regards,
--  
Yuugo Yoneda <yogo.0917.sabu@gmail.com>

