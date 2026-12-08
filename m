From: Fil Dunsky <filipp.dunsky@gmail.com>
Subject: [PATCH v12 0/4] Add Cortina Systems CS7542 NAND controller support
Date: Tue, 08 Dec 2026 09:24:59 +0300
Message-Id: <20261208-b4-cs7542-nand-v12-0-b28d2a8032e0@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/4XSS07DMBCA4atUWWM049fYrLgHYhHb4zaIpigpE
 ajq3XHKgsgWsLTl77f8uHQzTwPP3cPu0k28DPNwGssA5d2ui4d+3LMYUpnoJEiLKJUIWsSZjJZ
 i7MckHHlPrACAfFfQ28R5+LgVn56/x/N7eOF4XivrisMwn0/T523LBdd1v8YXFCAoMpKPgMjyc
 X/sh9f7eDp2a3yRf3NZuE8+g7PgjNI1V1tuGq4Kh2ATaowIkmuut9w2XBeuHGvnss0uYM3NllP
 DTeHaBOy9DAlVqrn94RKw4bZwtgESlXjp1Jy2XDacCneYFCdVTk9Uc7fluuGu8BDAOqt1Jsw19
 1veXp1fOflybk0ucKw5wta3d4fl4UTMyBzAIIFrAvhP4PbzjLPWZlIy9tvA9Xr9Akzy5C45AwA
 A
X-Change-ID: 20261123-b4-cs7542-nand-87997e300079
To: Miquel Raynal <miquel.raynal@bootlin.com>, 
 Richard Weinberger <richard@nod.at>, Vignesh Raghavendra <vigneshr@ti.com>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Philipp Zabel <p.zabel@pengutronix.de>
Cc: linux-mtd@lists.infradead.org, Markus Elfring <Markus.Elfring@web.de>, 
 devicetree@vger.kernel.org, linux-kernel@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796711099; l=8854;
 i=filipp.dunsky@gmail.com; s=20260930; h=from:subject:message-id;
 bh=aCWRDEfhU+zc2SM7F7auR2mDO85lHtVO3V3LH3skNGM=;
 b=0h5KuVBYCrLEQAPdIjvQkt8MgisL7HcZQu0hMZXjryz+yHQOqTkbaHumLCBes0+5Us0AHNxU1
 kiYU6av1t7hA/qgTLc12Ztn4cURvBuVkHuXNVNEHQ99sf+mTsMehNag
X-Developer-Key: i=filipp.dunsky@gmail.com; a=ed25519;
 pk=JAYP8e2rJ54DHOmhNtXud8rl1igAaAXoOHxtJmVXI1g=
X-Endpoint-Received: by B4 Relay for filipp.dunsky@gmail.com/20260930 with auth_id=1085
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add a programmed-I/O driver for the Cortina CS7542 NAND controller.
The controller accepts complete command, address and data phases. Use
the NAND core operation parser to validate and issue those phases.

The binding describes both chip selects, both bus widths and the
Hamming and BCH engines. The driver supports one 8-bit target,
on-host Hamming with the existing Almond+ layout, software ECC and
raw data. It initializes the reset and NAND timing at probe.

On Almond+, the reviewed driver identified the 512 MiB Spansion
S34ML04G1 and read matching U-Boot and kernel samples from RAM. It
returned to the installed OpenWrt with all partitions read-only.

I tested the v9 driver from a Linux 6.18 RAM kernel on Almond+ with
one isolated spare eraseblock writable per run. Hardware Hamming,
software Hamming in SmartMedia order, and ECC_NONE each passed page
writes and reads, erase verification, auto OOB and raw data/OOB. Both
Hamming modes corrected a single changed bit. ECC_NONE returned the
changed byte without correction.

Each test restored the original erase-counter header and verified that
the remaining pages were erased. The hardware Hamming run returned
to the installed OpenWrt. The software Hamming and ECC_NONE runs
returned automatically to the original USB Debian, where the full
raw eraseblock hashes, including OOB, matched the pre-test reads.

I repeated the software Hamming and ECC_NONE cases with the v10
driver in a native Linux 7.4-rc5 RAM kernel on Almond+. Page reads and
writes, erase and raw data/OOB passed. Both runs restored the original
raw eraseblock bytes and returned automatically to the original USB
Debian. ONFI/JEDEC fallback was checked with the actual NAND parser
on the host.

---
Changes in v12:
- Describe parallel NOR and serial flash as interfaces of the shared
  controller. Validate each example and a combined NAND/serial layout.
- Skip the NAND probe silently when the shared node has no enabled NAND
  interface. The Almond+ NAND operations are unchanged.
- Use the standard memory-controller node name for the shared flash
  controller and its example.
- Link to v11: https://patch.msgid.link/20261207-b4-cs7542-nand-v11-0-758666f732ca@gmail.com

Changes in v11:
- Describe the shared flash registers, data aperture, clock, interrupt
  and reset at the controller node. Describe NAND under the controller.
- Allow the NAND child to describe the receive and transmit sides of
  SSP DMA queue 5. The driver continues to use programmed I/O.
- Document why on-host Hamming requires whole-page writes. The page
  callback emits ECC for every step and partial writes would program ECC
  bytes for steps that must remain erased.
- Validate the binding and test the new controller hierarchy on Almond+.
  With one prechecked spare eraseblock writable per run, page reads and
  writes, erasing and OOB passed with hardware Hamming, software Hamming
  and ECC_NONE. Raw data and OOB matched before and after each run.
  All three runs returned automatically to installed USB Debian.
- Link to v10: https://patch.msgid.link/20261207-b4-cs7542-nand-v10-0-cf1eeb051708@gmail.com

Changes in v10:
- Acquire the scoped device-node reference after checking the child
  count, as suggested by Markus Elfring.
- Stop advertising commandless data transfers. The full raw page and
  OOB operations stay monolithic and the NAND core can use Change Read
  Column for later ONFI or JEDEC parameter-page copies.
- Require the register bank and data aperture in the NAND binding.
  Describe the NAND configuration of the shared flash block.
- Exercise the actual operation parser for the parameter-page fallback
  and raw I/O. Verify the binding example and the Almond+ DTB, including
  rejection of a DTB that omits the aperture.
- Link to v9: https://patch.msgid.link/20261206-b4-cs7542-nand-v9-0-b79bd1478bec@gmail.com

Changes in v9:
- Keep the shared flash interface out of reset without pulsing it.
  Validate the chip-select child first and reset the local NAND FSM.
- Reset the local FSM on controller and Hamming timeouts. Avoid
  advertising panic writes, relax sleepable poll intervals and keep
  both bounded PIO deadlines.
- Handle target-less checks without advertising unsupported cache reads.
- Restrict NAND children to the two chip selects and omit the
  deprecated ECC-mode property from the binding example.
- Link to v8: https://patch.msgid.link/20261204-b4-cs7542-nand-v8-0-bb068644f71f@gmail.com

Changes in v8:
- Use the NAND operation parser and transfer data directly to and from
  the caller's buffers.
- Reject unsupported transfers before programming the controller.
- Reset the controller and program its default asynchronous timing.
- Keep controller-supplied raw page callbacks in the NAND core for
  ECC_NONE. Disable on-host ECC for software ECC and NONE. Keep the geometry
  checks and the full-page write constraint local to on-host Hamming.
- Use the standard MTD name and remove informational probe messages.
- Link to v7: https://patch.msgid.link/20261202-b4-cs7542-nand-v7-0-81d3ed341c77@gmail.com

Changes in v7:
- Keep the 100 ms PIO transfer budget independent of NAND WAITRDY.
- Use time-based tight polling for generic PIO completion.
- Reproduce the v6 regression and check full parameter and page reads,
  readiness errors and a stuck request in mocked MMIO; compile the
  affected ARM object for Linux and OpenWrt.
- Share the 100 ms transfer budget across Hamming page data and OOB.
  Keep separate ECC and ready/busy waits, and the per-word stall limit.
- Treat a cleared request bit on the final word as completion. Cover
  expiry at the boundary, a delayed observation of completion and a
  final request still pending at the deadline in the MMIO model.
- Before the final-word change, the driver in an OpenWrt RAM kernel
  on Almond+   matched ECC data and raw/generic OOB for 128 pages across all four
  banks, with all MTD partitions read-only. The watchdog returned to
  OpenWrt. The Hamming write and timeout faults were tested in MMIO
  mocks with GCC and Clang.
- Link to v6: https://patch.msgid.link/20261201-b4-cs7542-nand-v6-0-e6b0d712745b@gmail.com

Changes in v6:
- Bound each PIO transfer with one deadline and preserve the cached
  read position when rejecting a change-column request.
- Link to v5: https://patch.msgid.link/20261127-b4-cs7542-nand-v5-0-45b1a92bd13d@gmail.com

Changes in v5:
- Select the available NAND child, including CS1 when CS0 is disabled.
- Reject ECC_NONE; retain software ECC and monolithic raw transfers.
- Check the changed attach and probe paths with actual-source tests.
- Link to v4: https://patch.msgid.link/20261126-b4-cs7542-nand-v4-0-38e488f6f8b1@gmail.com

Changes in v4:
- Address Miquel Raynal's binding and driver review on v2.
- Describe controller capabilities rather than only the initial driver.
- Add the AXI clock, flash IRQ, optional reset and data aperture binding.
- Separate supports_op() and remove the NAND opcode whitelist.
- Use core page helpers for hardware ECC; allow software ECC/raw transfers.
- Support either chip select and reject multiple connected targets explicitly.
- Preserve bus timing through clock rate exclusivity; do not pulse flash reset.
- Clarify the vendor EXTADDR convention; retain the existing Hamming layout.
- Link to v3: https://patch.msgid.link/20261125-b4-cs7542-nand-v3-0-0b6d141c102e@gmail.com

To: Miquel Raynal <miquel.raynal@bootlin.com>
To: Richard Weinberger <richard@nod.at>
To: Vignesh Raghavendra <vigneshr@ti.com>
To: Rob Herring <robh@kernel.org>
To: Krzysztof Kozlowski <krzk+dt@kernel.org>
To: Conor Dooley <conor+dt@kernel.org>
To: Fil Dunsky <filipp.dunsky@gmail.com>
To: Philipp Zabel <p.zabel@pengutronix.de>
Cc: linux-mtd@lists.infradead.org
Cc: devicetree@vger.kernel.org
Cc: linux-kernel@vger.kernel.org

---
Fil Dunsky (4):
      mtd: rawnand: Honor controller raw page callbacks in ECC_NONE
      dt-bindings: mtd: Describe the Cortina CS7542 flash controller
      mtd: rawnand: Add Cortina CS7542 controller support
      MAINTAINERS: Add Cortina CS7542 NAND controller entry

 .../bindings/mtd/cortina,cs7542-flash.yaml         | 218 ++++++
 MAINTAINERS                                        |   7 +
 drivers/mtd/nand/raw/Kconfig                       |  11 +
 drivers/mtd/nand/raw/Makefile                      |   1 +
 drivers/mtd/nand/raw/cs752x_nand.c                 | 773 +++++++++++++++++++++
 drivers/mtd/nand/raw/nand_base.c                   |  10 +-
 6 files changed, 1016 insertions(+), 4 deletions(-)
---
base-commit: b6a9fa34ce4187cb69d3c588a4bbffc31ce5db8f
change-id: 20261123-b4-cs7542-nand-87997e300079

Best regards,
--  
Fil Dunsky <filipp.dunsky@gmail.com>

