From: Miao Tianzhong <3514767322@qq.com>
Subject: [PATCH v2 0/3] iio: adc: add NXP PCF8591 driver
Date: Fri, 11 Dec 2026 23:21:55 +0800
Message-Id: <20261211-iio-pcf8591-v1-v2-0-803462724b7a@qq.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/3WNwQ6CMBBEf4Xs2Rq2SqGe/A/DAcoiayKFFhsN6
 b9b8Gwyl5fMvFnBk2PycMlWcBTYsx0TyEMGZmjGOwnuEoPMpUKJKJitmExfFRpFQIGtrPTZlLI
 pCNJoctTzexfe6h/7V/sgs2yWrTGwX6z77I8Bt95feUouNKrOlCdSqPPrPB+NfUIdY/wCAeRLg
 7sAAAA=
X-Change-ID: 20261211-iio-pcf8591-v1-1b2894c72a5e
To: Jonathan Cameron <jic23@kernel.org>
Cc: linux-iio@vger.kernel.org, devicetree@vger.kernel.org, 
 Guenter Roeck <linux@roeck-us.net>, Aurelien Jarno <aurelien@aurel32.net>, 
 Maxwell Doose <maxwell@maxwelld.cc>, Joshua Crofts <crofts@kernel.org>, 
 Miao Tianzhong <3514767322@qq.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797002519; l=2276;
 i=3514767322@qq.com; s=default; h=from:subject:message-id;
 bh=inAyu+lzKw8LYYxE4u/izxW9n111T8/sDieF31YbgZM=;
 b=gDDuhJOnwLcFpp6wqXhL6l1CrYlaznce6wU+ItDghni/xWLELb32UW4a742NU/4aFT4xiZ8Cz
 Hl9yryfQcS9CAHj6CTZyBGIQTMy82p6hgHEmS+dYdQGBxARSTUjdECa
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
check.

Changes in v2:
- Keep the reference to the original hwmon driver and its copyright in
  the header, and drop the MODULE_AUTHOR() entry for the original
  author; the patches are not his work, so no Co-developed-by is added.
- Add a patch which makes SENSORS_PCF8591 depend on !PCF8591_ADC and
  documents the deprecation, as suggested by Guenter.
- Address review comments: remove unneeded includes, add a scope for
  guard() in pcf8591_read_raw(), return -ERANGE for out-of-range DAC
  values and add the missing blank lines.
- Describe the supplies as required in the binding, and add the optional
  clock and the IIO channel cells.

---
Miao Tianzhong (3):
      dt-bindings: iio: adc: add NXP PCF8591
      iio: adc: add NXP PCF8591 driver
      hwmon: (pcf8591) deprecate the driver

 .../devicetree/bindings/iio/adc/nxp,pcf8591.yaml   |  59 ++++
 Documentation/hwmon/pcf8591.rst                    |   6 +
 drivers/hwmon/Kconfig                              |   8 +-
 drivers/iio/adc/Kconfig                            |  10 +
 drivers/iio/adc/Makefile                           |   1 +
 drivers/iio/adc/pcf8591-adc.c                      | 358 +++++++++++++++++++++
 6 files changed, 440 insertions(+), 2 deletions(-)
---
base-commit: 36727e33dc6a7655d52370afb22696a0b418d70c
change-id: 20261211-iio-pcf8591-v1-1b2894c72a5e

Best regards,
--  
Miao Tianzhong <3514767322@qq.com>

