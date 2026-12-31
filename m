From: Bruce Tsao <bruce.tsao@analog.com>
Subject: [PATCH v3 0/9] iio: dac: add support for AD5413
Date: Thu, 31 Dec 2026 22:45:36 +0800
Message-Id: <20261231-ad5413-upstream-v3-0-cdb880ce3280@analog.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/3WNwQ7CIBAFf6XZsxigFBtP/ofpAWG3JbGlgUo0D
 f8u9u5xJnnzdkgYPSa4NjtEzD75sFRoTw3YySwjMu8qg+RSCy4uzLhOiZa91rRFNDOjXmtFRIr
 cA+pqjUj+fRTvQ+XJpy3Ez3GQxc/+b2XBONOCFLc9IcnuZhbzDOPZhhmGUsoXEdctHq8AAAA=
X-Change-ID: 20261017-ad5413-upstream-f8664fff4fdb
To: =?utf-8?q?Nuno_S=C3=A1?= <nuno.sa@analog.com>, 
 Michael Hennerich <Michael.Hennerich@analog.com>, 
 Jonathan Cameron <jic23@kernel.org>, David Lechner <dlechner@baylibre.com>, 
 Andy Shevchenko <andy@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Philipp Zabel <p.zabel@pengutronix.de>
Cc: linux@analog.com, linux-iio@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Bruce Tsao <bruce.tsao@analog.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798728353; l=10700;
 i=bruce.tsao@analog.com; s=20261017; h=from:subject:message-id;
 bh=YSsZoRj6oHPXtbpb3IUQfG2ft74Ms+XIYlSWpWnbGo0=;
 b=VespYj1AK7sPXlUYz2mwfatZ/bJBeAWWEOYJlTbxAW78M2NUBZOGGuUXFxT9PsDp9bWvJCCjl
 HbVgKY4zjEyAHhhxSUeLT/MioHxSCteKPErTiokAap3Gw/2w1Vu2BcA
X-Developer-Key: i=bruce.tsao@analog.com; a=ed25519;
 pk=dT7qI1i91oYvnYmY2ljmdZ0ZQoCZIzrQ8hnsyjuBedg=
X-Endpoint-Received: by B4 Relay for bruce.tsao@analog.com/20261017 with auth_id=1215
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This series adds support for the Analog Devices AD5413 to the ad5758
driver and binding. The AD5413 is a single-channel, 14-bit DAC with a
voltage output (+/-10.5 V) and a current output (0 mA to 24 mA). It
shares the register map and the SPI protocol of the AD5758 and differs
in having 14 bits, no dc-to-dc converter, one range per output function
and the SPI CRC enabled after reset.

v3 follows the review of v2. The series grew from four to nine patches
because the preparation is now split into one patch per change:

- Patches 1 and 2 are the binding: the supplies of the AD5758, which
  the binding did not describe, and then the AD5413.
- Patches 3 to 8 prepare the driver: chip_info, the SPI frames in a
  byte buffer, the two feature flags, the supplies, the CRC and the
  spelling of the full scale constant.
- Patch 9 adds the AD5413.

What changes for the AD5758:

- The driver now enables the supplies (patch 6). A device tree without
  them gets dummy regulators and a warning, and dtbs_check warns
  (patch 1). I found no users in the tree.
- adi,slew-time-us that is present but cannot be read now fails the
  probe instead of silently disabling the slew rate control (patch 9).
- A debugfs register read with an address above 0xFFFF no longer ORs
  the excess bits into the command byte (patch 4).

Everything else is meant to leave the AD5758 as it is, including its
reset GPIO handling and its power-up sequence.

Reset (Jonathan, Andy, Krzysztof): the AD5413 uses the reset controller
framework with the software reset as fallback. The AD5758 keeps its
GPIO handling: its driver and binding example use the flag as the line
level, so moving it to the framework would leave a device tree written
for the current driver in reset. This was discussed in
https://lore.kernel.org/all/20261228-rich-opalescent-yak-bad6e8@quoll/
and
https://lore.kernel.org/all/20261230191853.53efeff2@jic23-hlaptop/

Two points from the Sashiko review of v2 were checked on hardware:

- Slew rate of the AD5413: the report was right. v2 computed the slew
  time with a full scale of 16383 codes, but the slew rate step counts
  LSBs of the 16-bit register as on the AD5758. With
  adi,slew-time-us = <16000000> half the range took 32 s instead of
  8 s. v3 uses the same full scale for both devices; half the range
  now takes 8 s.

  While measuring this I found that with the slew rate control enabled
  the output went to -10.4 V at probe and ramped to 0 V, because the
  write of the DAC input register before the output is enabled was
  slewed as well. The data sheet lists the slew rate before that write
  in its power-up sequence. Patch 9 enables the slew rate control after
  the write for the AD5413; the output then stays at 0 V at probe.

- Powerdown of the AD5413 in current mode: not reproduced. After
  powerdown and power-up without a new write the output returns to the
  value it had (0.00 mA after probe, 11.92 mA at mid scale), so the
  code is unchanged.

Open point: adi,range-microamp. Its negative ranges do not pass the
schema check, because -microamp is typed as an unsigned array. The
property is unchanged from the original binding and this series does
not touch it; the avss-supply rule of patch 1 only tests whether the
lower limit is 0 or 4000, so it does not depend on the sign. I asked
about this in the v2 thread and am happy to fix it in a separate patch
if that is the preferred way.

Testing:

The host is an NXP i.MX93 FRDM board running the NXP 6.6.36 kernel, so
the driver of this series was built as an out-of-tree module for that
kernel, with two small compatibility headers (devm_mutex_init() and
linux/unaligned.h). On iio/togreg each patch was build-tested (arm64,
W=1), and the series was checked with dt_binding_check and
checkpatch --strict. The outputs were measured with a multimeter. The
measurements from 2026-12-28 through 12-30 used the office PSU and
meter; the 2026-12-31 final check used a different PSU and meter at
home, so I do not claim calibration between the two sets.

AD5413 (EVAL-AD5413SDZ):
- Voltage output, final check on 2026-12-31: 0.000 V after probe;
  -10.56 V at raw 0, +10.55 V at raw 16383 and 0.000 V at raw 8192.
  At raw 0, powerdown makes the measured output 0.000 V;
  power-up restores the programmed -10.56 V DAC value without rewriting
  the DAC.
- Current output, 2026-12-30: 0.001 mA after an explicit raw 0 write;
  5.96, 11.92, 17.89 and 23.86 mA from one quarter to full scale. Both
  S3 cases passed: with raw 0 and with a programmed mid-scale code,
  powerdown and power-up return the expected output without a new raw
  write.
- Slew rate, voltage output, adi,slew-time-us = <16000000>: 0 V after
  probe, half the range in 32 s with v2's 16383-code full scale and in
  8 s with the fix in this series, in both directions. DAC_OUTPUT
  stepped at about 4100 codes per second after the fix.
- The digital and analog diagnostic result registers read 0 after
  probe and after the writes, except for the noted sticky flags on the
  AD5758 current run below.

AD5758 (EVAL-AD5758SDZ), final check on 2026-12-31:
- Voltage output: after probe the existing raw-0 behaviour gives
  -10.70 V. Raw 16384 gives -5.029 V and raw 32768 gives 0.000 V.
  At mid scale, powerdown gives 0.002 V and power-up returns to
  0.000 V without rewriting the DAC.
- Current output: after probe raw 0 still gives 24.33 mA (the existing
  behaviour); an explicit raw 0 write gives 0.001 mA, then raw 16384,
  32768 and 65535 give 5.99, 12.00 and 23.99 mA. At mid scale,
  powerdown gives 0.01 mA and power-up returns to 12.00 mA without a
  new raw write.
- During the current run the sticky ANALOG_DIAG_RESULTS bits
  DCDC_P_PWR_ERR and IOUT_OC_ERR were set (0x15 = 0x280). The live
  status register 0x16 remained 0 and every current point, including
  power-up after powerdown, was correct. A reboot for the slew test
  cleared the bits. The 24 V supply read 24.00 V, 0.004 A during the
  measurement, and the observed output did not show an active fault.
- Slew rate, voltage output, adi,slew-time-us = <16000000>: raw 0 to
  mid scale took 8.13 s by stopwatch and ended at 0.000 V. DAC_OUTPUT
  moved at about 4070 codes per second and SLEW_BUSY cleared between
  7.78 s and 8.30 s.
- CHIP_ID reads 0x0202 in all modes. The diagnostic registers in the
  voltage and slew runs read 0.

The observation reported with v2 still holds for the AD5758 and does
not come from this series: between probe and the first write the
output is at the negative limit of a bipolar voltage range, or about
24 mA in the 0 mA to 24 mA range.

Not tested:
- The supplies. The test device trees have none, so dummy regulators
  were used.
- The reset of the AD5413 through reset-gpios. On the vendor kernel
  the reset control came from a "resets" phandle to that kernel's GPIO
  reset driver. The software reset fallback was not exercised either.
- The slew rate control in current mode, and slew times other than
  the one above.

Use of tools: an AI coding assistant (GitHub Copilot with Claude
models) was used throughout this series. Under my direction it wrote
most of the driver and binding changes, the commit messages and this
cover letter, ran the build and schema checks and ran the test
commands on the board. I chose the design following the reviews of v1
and v2, took the measurements above myself and reviewed the patches.

Signed-off-by: Bruce Tsao <bruce.tsao@analog.com>
---
Changes in v3:
- Binding: describe the supplies of the AD5758 in a precursor patch;
  avdd1, avdd2 and vlogic are required, avss is required for the
  voltage output and for the current ranges with a lower limit other
  than 0 or 4000 uA (Jonathan).
- Binding: document the polarity expected for reset-gpios for each
  device (Sashiko review, Krzysztof).
- Driver: split the preparation into one patch per change; has_dcdc
  and the CRC flag are added in a patch of their own (Andy).
- Driver: name the CRC flag has_crc (Andy).
- Driver: start the kernel-doc of chip_info in the patch that adds the
  structure; use BIT() and BIT_ULL(); return -ENODATA when there is no
  match data (Andy).
- Driver: take the 16-bit value as u16 in the frame helper and give
  the CRC byte of the CRC disable frame as a separate byte (Andy).
- Driver: enable the supplies for both devices; avss is optional
  (Jonathan).
- Driver: fill the CRC table only once and give the polynomial at the
  call (Jonathan, Sashiko review).
- Driver: write the full scale constant with MICRO (Jonathan).
- Driver: use device_property_present() for adi,slew-time-us and
  adi,ch-func and report a property that cannot be read (Jonathan).
- Driver: request the reset control before the supplies are enabled
  and report a failing init with dev_err_probe() (Sashiko review).
- Driver: sort the match tables, list the devices in Kconfig and use
  "AD5758 and similar" in the Kconfig entry, the file header and the
  module description (Jonathan, Andy).
- Driver: use temporaries with their own names in the zero code
  calculation and a local struct device pointer in the new functions
  (Andy).
- Driver: use the full scale of the 16-bit register for the slew time
  of the AD5413 (Sashiko review) and enable the slew rate control
  after the DAC input register is written (found while testing).
- Driver: drop the "if (ret < 0)" to "if (ret)" changes in existing
  code that v2 carried along (Jonathan, Andy).
- Link to v2: https://lore.kernel.org/r/20261220-ad5413-upstream-v2-0-d4ec64d1431c@analog.com

Changes in v2:
  (unchanged from the v2 cover letter)

---
Bruce Tsao (9):
      dt-bindings: iio: dac: adi,ad5758: add the supplies
      dt-bindings: iio: dac: adi,ad5758: add AD5413
      iio: dac: ad5758: add chip_info
      iio: dac: ad5758: build SPI frames in a byte buffer
      iio: dac: ad5758: add has_dcdc and has_crc to chip_info
      iio: dac: ad5758: enable the supplies
      iio: dac: ad5758: add CRC support for the SPI frames
      iio: dac: ad5758: use MICRO for the full scale constant
      iio: dac: ad5758: add support for AD5413

 .../devicetree/bindings/iio/dac/adi,ad5758.yaml    | 144 ++++++++-
 drivers/iio/dac/Kconfig                            |  10 +-
 drivers/iio/dac/ad5758.c                           | 351 +++++++++++++++++----
 3 files changed, 433 insertions(+), 72 deletions(-)
---
base-commit: d0ac0ed03397698072d7b3b146b75cef734b70f9
change-id: 20261017-ad5413-upstream-f8664fff4fdb

Best regards,
-- 
Bruce Tsao <bruce.tsao@analog.com>

