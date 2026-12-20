From: Miao Tianzhong <3514767322@qq.com>
Subject: [PATCH v5 0/6] hwmon: (ds1621) convert to hwmon info API and add
 DT support
Date: Sun, 20 Dec 2026 14:05:27 +0800
Message-Id: <20261220-ds1621-v1-v5-0-fedbd9ed7771@qq.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/23OQQrCMBAF0KtI1kY602TauvIe4qJNJhpBq40WR
 Xp3EwVJQcjmw39/8hKBB89BrBcvMfDog+/PMejlQphDe96z9DZmgQUSIGhpAxCCHEGCBmMJbMF
 Kidi/DOz847O13X1zuHdHNrc0kBoHH2798PwcGyH1/u3GV0hmx6iw1a6rN9fryvQnkUZHzBnlD
 CMDC21DxnVlgzNW5qzKWRmZ0+So1hYrp2ZM5azJmUqfrDXXRdkQOftj0zS9AWt+4J9WAQAA
X-Change-ID: 20261215-ds1621-v1-151cd61d0e44
To: Guenter Roeck <linux@roeck-us.net>
Cc: linux-hwmon@vger.kernel.org, devicetree@vger.kernel.org, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Krzysztof Kozlowski <krzysztof.kozlowski@oss.qualcomm.com>, 
 Miao Tianzhong <3514767322@qq.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797746730; l=2487;
 i=3514767322@qq.com; s=default; h=from:subject:message-id;
 bh=5tthGASZc8EppN4Iv+pm2TjsMz8kJnSUEE1d0ri3vwg=;
 b=2MGnVD1NS05wb82hdkZ6Wb3YLZOqc0hPxz7L5Ff/bGsRlMAZS39k6yenrdtX3cIBIOdWw/Nku
 absbkM6NrfSALdPKnSWUG/y71aY78iTpkf9y1KtwzajBIZ6WjmgMOWd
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

Changes in v5:
- Keep the reported alarm when the NVB wait after clearing it fails: the
  flag is already cleared in hardware, so returning an error would make
  the next read report 0 and lose the transient alarm. The NVB wait before
  the write is still checked.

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
 drivers/hwmon/ds1621.c                             | 586 ++++++++++++++-------
 4 files changed, 418 insertions(+), 184 deletions(-)
---
base-commit: 36727e33dc6a7655d52370afb22696a0b418d70c
change-id: 20261215-ds1621-v1-151cd61d0e44

Best regards,
--  
Miao Tianzhong <3514767322@qq.com>

