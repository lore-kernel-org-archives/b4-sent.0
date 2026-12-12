From: Miao Tianzhong <3514767322@qq.com>
Subject: [PATCH v3 0/3] iio: adc: add NXP PCF8591 driver
Date: Sat, 12 Dec 2026 23:24:42 +0800
Message-Id: <20261212-iio-pcf8591-v1-v3-0-ea1c1e66044b@qq.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/32NzQ6CMBAGX4X0bE13+Sn15HsYD1CqrIkUWmw0h
 He3xcSbJnuZ5JvZhXnjyHh2yBbmTCBPdoiQ7zKm+2a4Gk5dZIYCK0AATmT5qC91qYAH4NBirQo
 tsSkNi9LozIWeW/B0/rB/tDej51RJi578bN1r+xgg7X7G4wmuoOq0zE0FShynaa/tnaVywP8uR
 rcWeVGhxKKVzddd1/UNyT0dyPcAAAA=
X-Change-ID: 20261211-iio-pcf8591-v1-1b2894c72a5e
To: Jonathan Cameron <jic23@kernel.org>
Cc: linux-iio@vger.kernel.org, devicetree@vger.kernel.org, 
 Guenter Roeck <linux@roeck-us.net>, Aurelien Jarno <aurelien@aurel32.net>, 
 Maxwell Doose <maxwell@maxwelld.cc>, Joshua Crofts <crofts@kernel.org>, 
 Miao Tianzhong <3514767322@qq.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797089085; l=2260;
 i=3514767322@qq.com; s=default; h=from:subject:message-id;
 bh=8+AyRwiw/Rjpm+tshOhmYVWWdnkO/eSoh7uNfCbb800=;
 b=OA0HlskKz+RkHumi9dppYjCzhiu68JJNa7skYbn6KcMToo5wZqyp84Af23xMxPfYo4tiKsPDA
 sQXCZrWFFJnBqsKSTnp21mRyarWOQPOm0vQUw85RPiqq06I6EoA6Ri/
X-Developer-Key: i=3514767322@qq.com; a=ed25519;
 pk=VaXiL+9MRiErF9XrJB+1t1IDrfFIVne11twJP7ImNgY=
X-Endpoint-Received: by B4 Relay for 3514767322@qq.com/default with auth_id=1791
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The NXP PCF8591 is an 8-bit A/D and D/A converter that has so far only
been supported by the hwmon subsystem. As Guenter pointed out, it is a
pure A/D converter with a single D/A output and belongs in IIO, so this
series adds an IIO driver and a devicetree binding for it. It replaces
the earlier hwmon conversion series.

The chip is still used on embedded boards to read simple analog sensors
(thermistors, light sensors, potentiometers), and its DAC output is
useful for setpoints and control signals.

Patch 1 adds the binding, patch 2 the driver. Patch 3 marks the hwmon
driver as deprecated and makes it depend on !PCF8591_ADC, so that both
drivers cannot be built for the same device.

I tested the driver on an Orange Pi Zero 2 (Allwinner H616) with a
PCF8591 on i2c3, including sysfs reads, DAC writes and a basic loopback
check. Thanks to Aurelien Jarno for confirming that moving the driver to
IIO is the right direction.

Changes in v3:
- Use the #io-channel-cells property name in the binding commit message
  instead of referring to IIO channel cells.
- Drop the | from the binding description and document the channel
  mapping through the #io-channel-cells property.
- Add Guenter's Acked-by to the hwmon deprecation patch.
- Keep only the copyright reference to the original hwmon driver and do
  not carry over an authorship entry for it.
- No functional changes in the driver; it was rebuilt and re-tested on
  the board for this revision.

---
Miao Tianzhong (3):
      dt-bindings: iio: adc: add NXP PCF8591
      iio: adc: add NXP PCF8591 driver
      hwmon: (pcf8591) deprecate the driver

 .../devicetree/bindings/iio/adc/nxp,pcf8591.yaml   |  62 ++++
 Documentation/hwmon/pcf8591.rst                    |   6 +
 drivers/hwmon/Kconfig                              |   8 +-
 drivers/iio/adc/Kconfig                            |  10 +
 drivers/iio/adc/Makefile                           |   1 +
 drivers/iio/adc/pcf8591-adc.c                      | 358 +++++++++++++++++++++
 6 files changed, 443 insertions(+), 2 deletions(-)
---
base-commit: 36727e33dc6a7655d52370afb22696a0b418d70c
change-id: 20261211-iio-pcf8591-v1-1b2894c72a5e

Best regards,
--  
Miao Tianzhong <3514767322@qq.com>

