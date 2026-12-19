From: Bruce Tsao <bruce.tsao@analog.com>
Subject: [PATCH v2 0/4] iio: dac: add support for AD5413
Date: Sun, 20 Dec 2026 01:20:04 +0800
Message-Id: <20261220-ad5413-upstream-v2-0-d4ec64d1431c@analog.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/3WNwQ7CIBAFf6XZsxhAio2n/ofpAWG3JbGlgUo0D
 f8u9u5xJnnzdkgYPSa4NTtEzD75sFSQpwbsZJYRmXeVQXKpBRdXZlyrxIW91rRFNDOjTmtFRIr
 cA+pqjUj+fRTvQ+XJpy3Ez3GQxc/+b2XBONOCFLcdIcm2N4t5hvFswwxDKeULHvflh68AAAA=
X-Change-ID: 20261017-ad5413-upstream-f8664fff4fdb
To: Jonathan Cameron <jic23@kernel.org>, 
 Michael Hennerich <Michael.Hennerich@analog.com>, 
 Philipp Zabel <p.zabel@pengutronix.de>
Cc: linux-iio@vger.kernel.org, David Lechner <dlechner@baylibre.com>, 
 =?utf-8?q?Nuno_S=C3=A1?= <nuno.sa@analog.com>, 
 Andy Shevchenko <andy@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux@analog.com, 
 Bruce Tsao <bruce.tsao@analog.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797700872; l=6357;
 i=bruce.tsao@analog.com; s=20261017; h=from:subject:message-id;
 bh=Sb8SbenEc0aZjJNimila3vpr8LDsw7viTNYiY5O0rko=;
 b=V/JNjw7HjHITksz3HnN6fz7MTg40YYI8nXdvmEtA8dHUowZrwMuWFQKoZZmzK0diyu7iwnvbF
 JnBtbBE36QZBc+y2TlrEBW/jQ5so79b98SUBawX6obhUzVxqkEYyIvj
X-Developer-Key: i=bruce.tsao@analog.com; a=ed25519;
 pk=dT7qI1i91oYvnYmY2ljmdZ0ZQoCZIzrQ8hnsyjuBedg=
X-Endpoint-Received: by B4 Relay for bruce.tsao@analog.com/20261017 with auth_id=1215
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This series adds support for the Analog Devices AD5413 to the ad5758
driver and binding. The AD5413 is a single-channel, 14-bit DAC with a
voltage output (+/-10.5 V) and a current output (0 mA to 24 mA).

v1 added the AD5413 as a driver and a binding of its own. As suggested
in the review of v1, it is now added to ad5758 instead: both devices
share the register map and the SPI protocol. The AD5413 differs in
having 14 bits, no dc-to-dc converter, one range per output function
and the SPI CRC enabled after reset.

Patch 1 extends the binding. Patches 2 and 3 prepare the driver
without changing what the AD5758 does: patch 2 moves the device
constants into a chip_info structure, patch 3 builds the SPI frames in
a byte buffer (its commit message describes one difference for a
debugfs read with an out-of-range address). Patch 4 adds the AD5413.

Notes on the review of v1:

- Output function: adi,ch-func at the top level, as preferred by
  Jonathan; see the commit message of patch 1 for the devicetree
  maintainers.

- CRC: handled per device, as suggested by Nuno. The AD5758 keeps the
  CRC disabled as before, the AD5413 keeps it enabled, so there is no
  behaviour change for the AD5758.

- Register access keeps the existing SPI helpers; there is no
  conversion to regmap.

- The comments on the v1 driver were applied to the code this series
  adds or changes: the SPI frames (patch 3), the datasheet references
  on the reset delays, "if (ret)", and no single-element range arrays.
  They were not applied to AD5758 code that the series does not
  otherwise touch, to keep the AD5758 unchanged and the diff small:
  writing only the write-1-to-clear bits of DIGITAL_DIAG_RESULTS, the
  mutex comment, the comments above the waits, the channel template
  arrays, the loop variable scope, the order of the declarations, the
  obvious comments and the indentation of the field defines.

Testing:

The host is an NXP i.MX93 FRDM board running the NXP 6.6.36 kernel, so
the driver of this series was built as an out-of-tree module for that
kernel, with two small compatibility headers (devm_mutex_init() and
linux/unaligned.h). On iio/togreg the series was build-tested (arm64,
W=1) and checked with dt_binding_check and checkpatch --strict. The
outputs were measured with a multimeter.

AD5413 (EVAL-AD5413SDZ):
- Voltage output: 0.000 V after probe; five codes from zero to full
  scale read -10.55, -5.279, 0.000, +5.277 and +10.55 V; powerdown
  gives 0 V and the output returns afterwards.
- Current output: 0 mA after probe; 5.99, 11.98, 17.98 and 23.98 mA
  from one quarter to full scale.
- Three cold boots in each mode. The diagnostic result registers read
  0 after probe and after the writes.

AD5758 (EVAL-AD5758SDZ): a module built from this series was compared
with a module built from the unmodified driver in iio/togreg, in the
+/-10 V range and in the 0 mA to 24 mA range: five codes from zero to
full scale, powerdown and re-enable. The meter readings (-10.05,
-5.026, 0.000, +5.025, +10.04 V and 0.00, 5.99, 11.98, 17.98,
23.98 mA) and the registers read back through debugfs are the same
for both modules at every step.

One observation on the AD5758 that does not come from this series:
with both modules the output is -10.69 V (code 0, nominal -10 V) or
24.32 mA (code 0, nominal 0 mA) between probe and the first write to
out_voltage_raw or out_current_raw, and takes the nominal value after
that write, even when the same code is written. This is the effect
that the write of the DAC input register in patch 4 avoids for the
AD5413. The series leaves the AD5758 sequence as it is.

Not tested:
- The supplies. The test device trees have none, so dummy regulators
  were used. The supplies were renamed to the pin names after the
  hardware tests; that change is build-tested only.
- The reset of the AD5413 through reset-gpios. On the vendor kernel
  the reset control came from a "resets" phandle to that kernel's GPIO
  reset driver. The software reset fallback was not exercised either.
- The slew rate control, on both devices.
- Powerdown of the AD5413 in current mode.

Use of tools: an AI coding assistant (GitHub Copilot with Claude
models) was used throughout this series. Under my direction it wrote
most of the driver and binding changes, the commit messages and this
cover letter, ran the build and schema checks and ran the test
commands on the board. I chose the design following the review of v1,
took the measurements above myself and reviewed the patches.

Signed-off-by: Bruce Tsao <bruce.tsao@analog.com>
---
Changes in v2:
- Add the AD5413 to the ad5758 driver and binding instead of adding a
  new driver and binding (Andy, Nuno, Jonathan).
- Binding: select the output function with adi,ch-func instead of
  adi,chan-current-mode (Jonathan).
- Binding: describe the FAULT, LDAC and REFIN pins (Jonathan).
- Binding: the supplies are named after the pins (avdd1, avdd2, avss,
  vlogic); required for the AD5413 and optional for the AD5758.
- Binding: the v1 items reported by the Sashiko review (reg, spi-cpol,
  maintainers format) are gone with the separate binding.
- Driver: build the SPI frames in a u8 buffer with
  put_unaligned_be16() (Jonathan).
- Driver: reject out-of-range raw values and drop the unused supplies
  array (Sashiko review).
- Driver: refer to the datasheet for the reset delays (Jonathan).
- Driver: write the DAC input register before the output is enabled
  (AD5413 only; found while testing this revision).
- Link to v1: https://lore.kernel.org/r/20261017-ad5413-upstream-v1-0-61f40c8fef25@analog.com

---
Bruce Tsao (4):
      dt-bindings: iio: dac: adi,ad5758: add AD5413
      iio: dac: ad5758: add chip_info
      iio: dac: ad5758: build SPI frames in a byte buffer
      iio: dac: ad5758: add support for AD5413

 .../devicetree/bindings/iio/dac/adi,ad5758.yaml    | 104 ++++++-
 drivers/iio/dac/Kconfig                            |   7 +-
 drivers/iio/dac/ad5758.c                           | 344 +++++++++++++++++----
 3 files changed, 387 insertions(+), 68 deletions(-)
---
base-commit: d0ac0ed03397698072d7b3b146b75cef734b70f9
change-id: 20261017-ad5413-upstream-f8664fff4fdb

Best regards,
-- 
Bruce Tsao <bruce.tsao@analog.com>

