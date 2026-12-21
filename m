From: Rodrigo Alencar <rodrigo.alencar@analog.com>
Subject: [PATCH v2 00/11] iio: frequency: add support for the ADMV1355
 upconverter
Date: Mon, 21 Dec 2026 10:15:55 +0000
Message-Id: <20261221-admv1355-driver-v2-0-c8e081967204@analog.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAFz8KGsC/2WNyw6CMBBFf4XM2pp2pEJc+R+GRZkOUCOUtNhoC
 P8uj6XLk5x77gyRg+MIt2yGwMlF54cV8JQBdWZoWTi7MqDEq1KYC2P7pC5aCxtc4iCMoYIU6aY
 sS1hXY+DGffbiozo4vusn07RlNqNzcfLhu18mtXlHHWXxV09KSJFbibrWskBNdzOYl2/P5Huol
 mX5AWiDZO7BAAAA
X-Change-ID: 20261124-admv1355-driver-aac7c1c5f888
To: George Mois <george.mois@analog.com>, linux-iio@vger.kernel.org, 
 linux@analog.com, devicetree@vger.kernel.org, linux-kernel@vger.kernel.org, 
 linux-doc@vger.kernel.org
Cc: =?utf-8?q?Nuno_S=C3=A1?= <nuno.sa@analog.com>, 
 Michael Hennerich <Michael.Hennerich@analog.com>, 
 Jonathan Cameron <jic23@kernel.org>, David Lechner <dlechner@baylibre.com>, 
 Andy Shevchenko <andy@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Jonathan Corbet <corbet@lwn.net>, 
 Shuah Khan <skhan@linuxfoundation.org>, 
 Randy Dunlap <rdunlap@infradead.org>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797848167; l=6295;
 i=rodrigo.alencar@analog.com; s=default; h=from:subject:message-id;
 bh=PYeGhl4tiNgJ0Pu3EF0FN/lyVTfUWUh//3y+Bt2g/YY=;
 b=4fy5iTdhVWqD3oDBrWlXBreh2x/45aSP5Q1IcdeH/6ok5cFTm8oArMMQ4bHJwU9S9+eNudlgS
 g6ifCMi4wNKAtDh1pUcKy/VEG2HK/eL9vI65bSMnIRtPAsJ+2tnCvbY
X-Developer-Key: i=rodrigo.alencar@analog.com; a=ed25519;
 pk=ULeHbgU/OYh/PG/4anHDfLgldFItQHAhOktYRVLMFRo=
X-Endpoint-Received: by B4 Relay for rodrigo.alencar@analog.com/default with auth_id=561
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The ADMV1355 is a 17.7 GHz to 55 GHz wideband microwave upconverter,
with baseband I/Q, complex IF and IF hybrid mixer inputs, an LO chain
with tunable filters and I/Q phase/offset trims, low and high band RF
chains with filters and attenuators, a temperature sensor, and two
lookup tables (LUTs) for fast switching of its settings.

It is a brand new driver, as the ADMV1355 shares nothing with the
existing ADMV1013 upconverter driver, besides being a microwave
upconverter:
- SPI interface: the ADMV1013 uses 24-bit frames with a 6-bit address
  and 16-bit data, while the ADMV1355 uses the standard ADI SPI
  interface, with 16-bit addresses and 8-bit registers.
- Register map: the ADMV1013 has about 10 registers, while the ADMV1355
  has a different map, with NVM, LUTs, an ADC and temperature sensor,
  automatic LO nulling, dual RF chains and RF filters.

The channels follow the signal chain: the RF output (out_altvoltage0),
the LO input (in_altvoltage0) with I/Q children for the phase trims and
nulling offsets, the temperature sensor (in_temp0), and the complex IF
input (in_altvoltage1) with I/Q children for the IF attenuators. The
input is selected by the adi,input-mode property, and the IF channels
are left out with the baseband input. Existing ABI is used where it
fits: hardwaregain for the attenuators, calibphase and calibbias for
the LO trims, and filter_type, extended with "narrowband", for the LO
filters.

What is left custom, documented in generic terms in
sysfs-bus-iio-frequency-admv1355:

- band (low/high), on the RF output and the complex IF input: the
  chains overlap in frequency, so the selection cannot be derived from
  a frequency attribute.
- sideband (lower/upper), on the LO input: it depends on the IF
  frequency plan, unknown to the driver.
- calibbias_calibration, on the LO input: runs the automatic LO
  nulling. The temperature sensor shares its ADC, so the nulling runs
  again after a temperature read.
- filter_low_pass_raw and filter_high_pass_raw, on the RF output: the
  datasheet gives no cutoff frequencies for the RF filters.
- filter_preset and hardwaregain_preset, for the LUT entries.

The LUT contents and configuration are loaded through the firmware
upload framework, as iio:deviceX:filter_lut and
iio:deviceX:hardwaregain_lut. Each LUT entry is a preset: writing
filter_preset (0 to 63) or hardwaregain_preset (0 to 66) applies it and
enables the LUT, and writing -1 disables it. While a LUT is enabled,
the settings it controls read back the applied values, and writing them
returns -EBUSY, except for the RF filters, whose bypass overrides the
LUT until the next filter preset.

The LO input clock is optional, as the LO source is not always a clock
provider. Without it, userspace writes the LO frequency, used to set the
LO filters. On 32-bit platforms, the LO rate does not fit an unsigned
long clock rate, so the LO frequency has to be written there.

Documentation/iio/admv1355.rst describes all the attributes and the LUT
blob format. Feedback on the ABI is welcome, as I am not entirely happy
with it!

This patch series was created with AI assistance, using Claude Code with
the Claude Opus 5.5 model.

Signed-off-by: Rodrigo Alencar <rodrigo.alencar@analog.com>
---
Changes in v2:
- dt-bindings: allow spi-3wire, drop the generic clock rate
  guidance and name the clock-less LO sources in the clocks description,
- drop the L: entry in MAINTAINERS.
- Update the LO filters from a work item queued by the clock notifier,
  instead of doing SPI transfers with the clock prepare lock held, and
  pick up a rate change from before the notifier registration.
- Define the register fields under their register.
- Rely on <linux/spi/spi.h> for the device ID tables, use a named
  initializer for the SPI device ID, a loop scoped iterator, and a bulk
  read of the product ID.
- Keep the RF_HS block powered down during temperature reads.
- Restore the chip enable if suspend fails.
- Keep the previous LO nulling offsets selected if the loop fails to
  start, and run the LO nulling again after a failed temperature
  conversion, and after disabling the filter LUT.
- Clear GAIN_LUT_EN when disabling the gain LUT.
- Return -EBUSY for the LO frequency while the filter LUT is enabled.
- Only use the 3 bits of the LUT low band LPF setting.
- ABI: document -ENODATA and -EBUSY for the presets, the LUT page
  selection with a hardware pointer source, and the I/Q and temperature
  label and parent attributes.
- docs: fix the upload error name, the failed upload behavior and the
  Parent column, and wait for the upload in the examples.
- Link to v1: https://patch.msgid.link/20261207-admv1355-driver-v1-0-4d025b50725c@analog.com

---
Rodrigo Alencar (11):
      dt-bindings: iio: frequency: add adi,admv1355
      iio: frequency: admv1355: add driver
      iio: frequency: admv1355: add temperature sensor support
      iio: frequency: admv1355: support low baseband common-mode voltages
      iio: frequency: admv1355: add suspend and resume support
      iio: frequency: admv1355: add automatic LO nulling
      iio: frequency: admv1355: add filter and gain LUT support
      iio: frequency: admv1355: add wideband LO filter settings
      iio: frequency: admv1355: add RF filter control
      iio: ABI: add docs for admv1355 sysfs entries
      docs: iio: add documentation for the admv1355 driver

 Documentation/ABI/testing/sysfs-bus-iio            |   37 +-
 .../ABI/testing/sysfs-bus-iio-frequency-admv1355   |  105 +
 .../bindings/iio/frequency/adi,admv1355.yaml       |  162 ++
 Documentation/iio/admv1355.rst                     |  556 ++++
 Documentation/iio/index.rst                        |    1 +
 MAINTAINERS                                        |    9 +
 drivers/iio/frequency/Kconfig                      |   18 +
 drivers/iio/frequency/Makefile                     |    1 +
 drivers/iio/frequency/admv1355.c                   | 2863 ++++++++++++++++++++
 9 files changed, 3749 insertions(+), 3 deletions(-)
---
base-commit: 0531f18b3cf9074eba0455214951a50fda55ea2a
change-id: 20261124-admv1355-driver-aac7c1c5f888

Best regards,
--  
Rodrigo Alencar <rodrigo.alencar@analog.com>

