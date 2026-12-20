From: Miao Tianzhong <3514767322@qq.com>
Subject: [PATCH v4 0/3] iio: adc: add NXP PCF8591 driver
Date: Sun, 20 Dec 2026 16:30:44 +0800
Message-Id: <20261220-iio-pcf8591-v1-v4-0-5be1c0a301c9@qq.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/33NTQrCMBAF4KuUrI1kpmnauvIe4qJJpzaC/UstS
 undTSqIIgqzefC+NzNzNFhybBfNbKDJOts2PshNxExdNCfitvSZoUAFCMCtbXlnqizJgU/AQWO
 WS5NikRDzqBuosrd18HB8ZnfVZzJjWAmN2rqxHe7rxwlC7+e4P8FzUKVJY1KQi33fb017YWF5w
 v8Wvc1ELBWmKHVafNj43eKXjb2lAgyQUkJK/bLLsjwAwiTArjMBAAA=
X-Change-ID: 20261211-iio-pcf8591-v1-1b2894c72a5e
To: Jonathan Cameron <jic23@kernel.org>
Cc: linux-iio@vger.kernel.org, devicetree@vger.kernel.org, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor.dooley@microchip.com>, 
 Guenter Roeck <linux@roeck-us.net>, Aurelien Jarno <aurelien@aurel32.net>, 
 Maxwell Doose <maxwell@maxwelld.cc>, Joshua Crofts <crofts@kernel.org>, 
 Krzysztof Kozlowski <krzysztof.kozlowski@oss.qualcomm.com>, 
 Miao Tianzhong <3514767322@qq.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797755447; l=3092;
 i=3514767322@qq.com; s=default; h=from:subject:message-id;
 bh=8n65iLfaIgtKRJVHEUgSSWmhjYmZSr22s+Ua40jG6QE=;
 b=CoCEBwrdGNYLIlVTWThVE2ovW2pq5gvoQ9t3DVmBrcIbbVp8kDEX9WjJQ/hkOejc8o1H/AgFz
 16DifXynRd0BWTHsclRS1xUjvdsr93uNG31GHYQkof5n5A0V0dJVGcV
X-Developer-Key: i=3514767322@qq.com; a=ed25519;
 pk=VaXiL+9MRiErF9XrJB+1t1IDrfFIVne11twJP7ImNgY=
X-Endpoint-Received: by B4 Relay for 3514767322@qq.com/default with auth_id=1791
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The NXP PCF8591 is an 8-bit A/D and D/A converter with four analog inputs
(single-ended or differential), one analog output, VDD and VREF supplies,
and an optional external clock input. It is currently supported by the
hwmon driver; since it is primarily an A/D converter with a single D/A
output, this series adds an IIO driver and devicetree binding and marks
the hwmon driver as deprecated.

The chip is still used on embedded boards for simple analog sensors
(thermistors, light sensors, potentiometers); its DAC output is useful
for setpoints and control signals.

Patch 1 adds the binding, patch 2 the driver, and patch 3 deprecates the
hwmon driver and makes it depend on PCF8591_ADC = n.

I tested the driver on an Orange Pi Zero 2 (Allwinner H616) with a
PCF8591 on i2c3, including sysfs reads, DAC writes and a basic loopback
check. Thanks to Aurelien Jarno for confirming the direction.

Changes in v4:
- The hwmon driver depends on PCF8591_ADC = n, so SENSORS_PCF8591 is also
  excluded when the IIO driver is built as a module.
- The binding documents the one-cell channel mapping used by the driver:
  channels 0-3 single-ended, 4-7 differential, 8 output.
- The optional external clock input is enabled by the driver.
- The driver requires vdd-supply and falls back to raw values when
  vref-supply is not available (e.g. for manually instantiated devices);
  the binding requires both supplies for devicetree.
- Link to v3: https://patch.msgid.link/20261212-iio-pcf8591-v1-v3-0-ea1c1e66044b@qq.com

Changes in v3:
- The binding uses the #io-channel-cells property name and documents the
  channel mapping through it.
- Guenter's Acked-by is on the hwmon deprecation patch.
- The header keeps only the copyright reference to the original driver.
- Link to v2: https://patch.msgid.link/20261211-iio-pcf8591-v1-v2-0-803462724b7a@qq.com

Changes in v2:
- The binding describes the supplies, the optional clock and the channel
  cells.
- The hwmon deprecation patch was added with the Kconfig dependency.
- The driver drops unneeded includes, adds a guard() scope, returns
  -ERANGE for out-of-range DAC values, and keeps only the copyright
  reference to the original driver.
- Link to v1: https://patch.msgid.link/20261211-iio-pcf8591-v1-v1-0-916dc73e6190@qq.com

---
Miao Tianzhong (3):
      dt-bindings: iio: adc: add NXP PCF8591
      iio: adc: add NXP PCF8591 driver
      hwmon: (pcf8591) deprecate the driver

 .../devicetree/bindings/iio/adc/nxp,pcf8591.yaml   |  63 ++++
 Documentation/hwmon/pcf8591.rst                    |   6 +
 drivers/hwmon/Kconfig                              |   8 +-
 drivers/iio/adc/Kconfig                            |  10 +
 drivers/iio/adc/Makefile                           |   1 +
 drivers/iio/adc/pcf8591-adc.c                      | 367 +++++++++++++++++++++
 6 files changed, 453 insertions(+), 2 deletions(-)
---
base-commit: 36727e33dc6a7655d52370afb22696a0b418d70c
change-id: 20261211-iio-pcf8591-v1-1b2894c72a5e

Best regards,
--  
Miao Tianzhong <3514767322@qq.com>

