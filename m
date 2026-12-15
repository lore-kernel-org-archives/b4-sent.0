From: Miao Tianzhong <3514767322@qq.com>
Subject: [PATCH 0/2] hwmon: (ds1621) convert to hwmon info API and add DT
 support
Date: Tue, 15 Dec 2026 13:31:27 +0800
Message-Id: <20261215-ds1621-v1-v1-0-eefe242a5fb8@qq.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQqDMBBG4avIrBvIH0wWXqW4aJNpHRdaMjYIw
 bsb2+UHj1dJOQsrDV2lzEVU1qUBt47i9FjebCQ1k7MuwMGbpAgOpsDAI6aAZLnvqfWfzC/Zf6/
 7+Ld+nzPH7RrQcZyUj9v+bQAAAA==
X-Change-ID: 20261215-ds1621-v1-151cd61d0e44
To: Guenter Roeck <linux@roeck-us.net>
Cc: linux-hwmon@vger.kernel.org, devicetree@vger.kernel.org, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Miao Tianzhong <3514767322@qq.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797312689; l=1785;
 i=3514767322@qq.com; s=default; h=from:subject:message-id;
 bh=/YHiz7YHpmAoU1tZf0FfkdD6zPdPkaRMSs6PmCkphxw=;
 b=WxVRgBY3XrGt2it7j49Bi436X+wdzMjOixH9Mnd2V0yYjEKnasQbw6Z4rNpIRQjBiJzKvu3aB
 wVNB/bvuuTVCMwUWhUAz3ow/QeQVjiWDehRxgiyiGVWw6D+sAAgTyCM
X-Developer-Key: i=3514767322@qq.com; a=ed25519;
 pk=VaXiL+9MRiErF9XrJB+1t1IDrfFIVne11twJP7ImNgY=
X-Endpoint-Received: by B4 Relay for 3514767322@qq.com/default with auth_id=1791
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The ds1621 driver still registers with the old hwmon API and creates its
attributes by hand. I converted it to
devm_hwmon_device_register_with_info(), so the hwmon core now creates the
temperature attributes. The custom alarms and update_interval attributes
are still exposed through an extra attribute group; update_interval
remains hidden on the DS1621 and DS1625.

The driver had no devicetree support, so I added an of_match_table for the
DS1621, DS1625, DS1631, DS1721 and DS1731, and the compatible strings that
were missing from trivial-devices.yaml (DS1631 is already there). The
hwmon name is now derived from the chip type, which gives DT users the
same name as the other instantiation methods.

While working on this I also fixed a few smaller things. Alarm bits were
still reported after being cleared in the configuration register, and
I2C errors during probe and in the read/write paths were ignored. Writing
TH and TL in quick succession could also lose the second value while the
chip was still busy with the EEPROM write; the driver now waits for that
write cycle to finish.

I tested the driver on an Orange Pi Zero 2 (Allwinner H616) with a DS1621
on i2c3, and checked the thermostat output by wiring TOUT to a GPIO input.

---
Miao Tianzhong (2):
      dt-bindings: hwmon: add DS1621 family to trivial-devices
      hwmon: (ds1621) convert to hwmon info API and add DT support

 .../devicetree/bindings/trivial-devices.yaml       |   8 +
 drivers/hwmon/ds1621.c                             | 259 +++++++++++++++------
 2 files changed, 199 insertions(+), 68 deletions(-)
---
base-commit: 36727e33dc6a7655d52370afb22696a0b418d70c
change-id: 20261215-ds1621-v1-151cd61d0e44

Best regards,
--  
Miao Tianzhong <3514767322@qq.com>

