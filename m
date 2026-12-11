From: Miao Tianzhong <3514767322@qq.com>
Subject: [PATCH 0/2] iio: adc: add NXP PCF8591 driver
Date: Fri, 11 Dec 2026 13:54:26 +0800
Message-Id: <20261211-iio-pcf8591-v1-v1-0-916dc73e6190@qq.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMTQ5AQAxA4atI15po4/8qYsEoaoHMIBJxd4Plt
 3jvAidWxUEZXGDlUKfL7EFhAGZs5kFQO2/giFNiIlRdcDV9nhSEByG1nBexybhJBHy0Wun1/IZ
 V/dvt7SRmey9w3w/h3LrkcgAAAA==
X-Change-ID: 20261211-iio-pcf8591-v1-1b2894c72a5e
To: Jonathan Cameron <jic23@kernel.org>
Cc: linux-iio@vger.kernel.org, devicetree@vger.kernel.org, 
 Guenter Roeck <linux@roeck-us.net>, Aurelien Jarno <aurelien@aurel32.net>, 
 Maxwell Doose <maxwell@maxwelld.cc>, Miao Tianzhong <3514767322@qq.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796968485; l=1757;
 i=3514767322@qq.com; s=default; h=from:subject:message-id;
 bh=LEhZL5EfPPUz1wrqrkIsTrNEaEcYDG2LkRBDFqfdHnQ=;
 b=kxbd7tK8WWrIJtQjTIrXtQmX8wH4/j1Y8S80tggToAXX9xriV5xaUK9kJWB8Veego7XFxOAh/
 8/xIJgeIYKzBOm7Ji0F3S/S4toRFHPhHc1rGTfOaXvfXy7pQnI4g0Ln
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

Patch 1 adds the binding, documenting the optional vdd-supply and
vref-supply regulators.

Patch 2 adds the driver. It exposes the four single-ended inputs and the
four differential input pairs as voltage channels, together with the DAC
output, so the input mode does not need to be configured from
devicetree. The scale is reported when a vref-supply is provided.

I tested the driver on an Orange Pi Zero 2 (Allwinner H616) with a
PCF8591 on i2c3, including sysfs reads, DAC writes and a basic loopback
check.

The existing hwmon driver should be marked as deprecated and removed; I
can send that separately once this driver is accepted.

---
Miao Tianzhong (2):
      dt-bindings: iio: adc: add NXP PCF8591
      iio: adc: add NXP PCF8591 driver

 .../devicetree/bindings/iio/adc/nxp,pcf8591.yaml   |  52 +++
 drivers/iio/adc/Kconfig                            |  10 +
 drivers/iio/adc/Makefile                           |   1 +
 drivers/iio/adc/pcf8591-adc.c                      | 357 +++++++++++++++++++++
 4 files changed, 420 insertions(+)
---
base-commit: 36727e33dc6a7655d52370afb22696a0b418d70c
change-id: 20261211-iio-pcf8591-v1-1b2894c72a5e

Best regards,
--  
Miao Tianzhong <3514767322@qq.com>

