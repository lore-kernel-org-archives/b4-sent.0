From: Miao Tianzhong <3514767322@qq.com>
Subject: [PATCH v4 0/6] hwmon: (ds1621) convert to hwmon info API and add
 DT support
Date: Sat, 19 Dec 2026 01:11:36 +0800
Message-Id: <20261219-ds1621-v1-v4-0-e85e803966fd@qq.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/23N0QqCMBQG4FeRXbfwHLepXfUe0YVuZ7kgzc2kE
 N+9aRAGwbn54f/+M7FA3lFgh2RinkYXXNfGIHYJ003VXog7EzPDFBUgSG4CKAQ+AgcJ2igwKQn
 BYv/uybrnunU6f3J41FfSwzKwNBoXhs6/1mcjLL1/u/FSTmQJBVbS1sWx7/e6u7FldMQtU1uGk
 YGBqlTa1lmJPyzbsnzLssisVFYV0mBuxZfN8/wGLyK2gx8BAAA=
X-Change-ID: 20261215-ds1621-v1-151cd61d0e44
To: Guenter Roeck <linux@roeck-us.net>
Cc: linux-hwmon@vger.kernel.org, devicetree@vger.kernel.org, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Krzysztof Kozlowski <krzysztof.kozlowski@oss.qualcomm.com>, 
 Miao Tianzhong <3514767322@qq.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797613900; l=2215;
 i=3514767322@qq.com; s=default; h=from:subject:message-id;
 bh=HiMTIzNzFftgkpkGEPbJz03e27/dwwNhzjNOKznToWM=;
 b=hdcX/ziTwbC8K0K5kJK004r5eIEPn6A7t0CfjIsDKgW/yELkAMdPoINmacaGdtTHOapx1tOEJ
 D9AwWRn21vDCelbfCqOWm2Kkmo7bw0mC6qv+Ze38q9lokzDh79OO0oW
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

Changes in v4:
- Wait for NVB before nonvolatile writes as well, not only after them.
- Invalidate the cached threshold on a failed write, so later reads do not
  return an unwritten value.
- Propagate errors from clearing alarm flags and keep the chip and
  temperature attribute namespaces separate.
- Drop the inaccurate temp_store() locking claim from the patch 3 commit
  message.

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
 drivers/hwmon/ds1621.c                             | 581 ++++++++++++++-------
 4 files changed, 413 insertions(+), 184 deletions(-)
---
base-commit: 36727e33dc6a7655d52370afb22696a0b418d70c
change-id: 20261215-ds1621-v1-151cd61d0e44

Best regards,
--  
Miao Tianzhong <3514767322@qq.com>

