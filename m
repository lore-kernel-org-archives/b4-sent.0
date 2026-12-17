From: Miao Tianzhong <3514767322@qq.com>
Subject: [PATCH v3 0/6] hwmon: (ds1621) convert to hwmon info API and add
 DT support
Date: Thu, 17 Dec 2026 23:11:10 +0800
Message-Id: <20261217-ds1621-v1-v3-0-f56f685d27f4@qq.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/22NQQ6CMBBFr0JmbQ0zQCOuvIdxAe1UaiJIi42Gc
 HdbTAwLk9m85L83M3h2lj0csxkcB+vt0EcodhmorumvLKyODJSTRMJKaI+SUAQUWKHSEnXOZQl
 x/3Bs7GttnS9f9s/2xmpKgbTorJ8G916fBUy7f914uWA2TCU1lWkPp3Hcq+EOKRpoq8mtRlFDj
 U0tlWmLmn7asiwf6jycKOgAAAA=
X-Change-ID: 20261215-ds1621-v1-151cd61d0e44
To: Guenter Roeck <linux@roeck-us.net>
Cc: linux-hwmon@vger.kernel.org, devicetree@vger.kernel.org, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Krzysztof Kozlowski <krzysztof.kozlowski@oss.qualcomm.com>, 
 Miao Tianzhong <3514767322@qq.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797520272; l=1819;
 i=3514767322@qq.com; s=default; h=from:subject:message-id;
 bh=APIWmHJIC0muewvQ4uvvvPsJUOdWO3M1911wlfNVmHw=;
 b=xkAMO3PQRBVISZQu592swxELDemoJ6P8mZaZYgsTXveoTTZO9HN0e6Gg5r7HKKG6O06thTFux
 VoXEo53seEoAg9xYtVozWjCT83eo7Ee0HjGkIjmrywlv3RS6kGsiEh1
X-Developer-Key: i=3514767322@qq.com; a=ed25519;
 pk=VaXiL+9MRiErF9XrJB+1t1IDrfFIVne11twJP7ImNgY=
X-Endpoint-Received: by B4 Relay for 3514767322@qq.com/default with auth_id=1791
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The DS1621 is a digital thermometer and thermostat with a thermal alarm
output and nonvolatile TH/TL thresholds; the DS1625, DS1631, DS1721 and
DS1731 are compatible variants.

The first patch adds the compatible strings. The next three fix alarm
flag handling, I2C error handling and the wait for nonvolatile writes on
the existing driver. The last two convert the driver to the hwmon info
API and regmap, and add devicetree support.

I tested the driver on an Orange Pi Zero 2 (Allwinner H616) with a DS1621
on i2c3, including the thermostat output on a GPIO input.

Changes in v3:
- Move the alarm, I2C error and EEPROM write fixes into separate patches
  before the conversion.
- Select REGMAP in Kconfig, clear only the changed alarm bits and check
  the match data in the conversion.
- Add Krzysztof's Acked-by to the binding patch.

Changes in v2:
- Convert the driver to regmap and standard hwmon chip attributes.
- Add devicetree support in a separate patch.

---
Miao Tianzhong (6):
      dt-bindings: hwmon: add DS1621 family to trivial-devices
      hwmon: (ds1621) fix alarm flag handling
      hwmon: (ds1621) check I2C access errors
      hwmon: (ds1621) wait for nonvolatile writes
      hwmon: (ds1621) convert to hwmon info API and regmap
      hwmon: (ds1621) add device tree support

 .../devicetree/bindings/trivial-devices.yaml       |   8 +
 Documentation/hwmon/ds1621.rst                     |   7 +-
 drivers/hwmon/Kconfig                              |   1 +
 drivers/hwmon/ds1621.c                             | 557 ++++++++++++++-------
 4 files changed, 387 insertions(+), 186 deletions(-)
---
base-commit: 36727e33dc6a7655d52370afb22696a0b418d70c
change-id: 20261215-ds1621-v1-151cd61d0e44

Best regards,
--  
Miao Tianzhong <3514767322@qq.com>

