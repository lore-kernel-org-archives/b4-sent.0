From: Miao Tianzhong <3514767322@qq.com>
Subject: [PATCH v2 0/3] hwmon: (ds1621) convert to hwmon info API and add
 DT support
Date: Wed, 16 Dec 2026 16:00:59 +0800
Message-Id: <20261216-ds1621-v1-v2-0-1d1a96cfb392@qq.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/22NQQrCMBBFr1JmbSQzNEVceQ/pok2mNoKNzdSil
 NzdpG6Fv3nweH8D4ehZ4FxtEHn14sOUgQ4V2LGbbqy8ywykqUFCo5xgQ6hWVGjQugad5rqG7D8
 jD/69t67tj+XV39kuJVCM0csS4mc/W7F4/7p5WjEPTDV1ZuhPl3k+2vCANqX0BWRC9SSxAAAA
X-Change-ID: 20261215-ds1621-v1-151cd61d0e44
To: Guenter Roeck <linux@roeck-us.net>
Cc: linux-hwmon@vger.kernel.org, devicetree@vger.kernel.org, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Miao Tianzhong <3514767322@qq.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797408062; l=1473;
 i=3514767322@qq.com; s=default; h=from:subject:message-id;
 bh=YE30Bl1kMu9DKKvgG1kfqDv+nWEfmMfvB4tWJdb6ZPk=;
 b=YCVGtOJg/omrGFfaybPwG3EiZwhkSSNAPsua5s8hlpTX6kKKCmYfMGgq2vbJJdbvBthfzv9Pz
 zKMOWQZmquSBnOnxm4dvxzsJ3YsqH0vPsJGav2UA/TEynrqehUGUpje
X-Developer-Key: i=3514767322@qq.com; a=ed25519;
 pk=VaXiL+9MRiErF9XrJB+1t1IDrfFIVne11twJP7ImNgY=
X-Endpoint-Received: by B4 Relay for 3514767322@qq.com/default with auth_id=1791
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The DS1621 is a digital thermometer and thermostat with a thermal alarm
output and nonvolatile TH/TL thresholds; the DS1625, DS1631, DS1721 and
DS1731 are compatible variants.

The driver now uses the hwmon info API and regmap, exposes alarms and
update_interval as standard hwmon chip attributes, and can be instantiated
from devicetree. The conversion also fixes alarm reporting, I2C error
handling and EEPROM write timing.

I tested the driver on an Orange Pi Zero 2 (Allwinner H616) with a DS1621
on i2c3, including the thermostat output on a GPIO input.

Changes in v2:
- Register access uses regmap; the local cache and private mutex are
  gone, and alarms/update_interval are standard hwmon chip attributes.
- Alarm reporting, I2C error handling and EEPROM write timing are fixed.
- Devicetree support is in a separate patch.

---
Miao Tianzhong (3):
      dt-bindings: hwmon: add DS1621 family to trivial-devices
      hwmon: (ds1621) convert to hwmon info API and regmap
      hwmon: (ds1621) add device tree support

 .../devicetree/bindings/trivial-devices.yaml       |   8 +
 Documentation/hwmon/ds1621.rst                     |   7 +-
 drivers/hwmon/ds1621.c                             | 551 ++++++++++++++-------
 3 files changed, 381 insertions(+), 185 deletions(-)
---
base-commit: 36727e33dc6a7655d52370afb22696a0b418d70c
change-id: 20261215-ds1621-v1-151cd61d0e44

Best regards,
--  
Miao Tianzhong <3514767322@qq.com>

