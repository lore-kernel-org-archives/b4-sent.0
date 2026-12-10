From: Miao Tianzhong <3514767322@qq.com>
Subject: [PATCH 0/2] hwmon: (pcf8591) convert to hwmon info API and add DT
 support
Date: Thu, 10 Dec 2026 20:24:20 +0800
Message-Id: <20261210-hwmon-pcf8591-v1-v1-0-c68a0f3b769b@qq.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMSQ6DMAxA0asgr2sJm6HDVSoWIZjiSg0oKYOEu
 DsBlm/x/wpBvEqAV7KCl0mD9i6CbgnYzriPoDbRwCmXxJRiN/96h4NtH8WTcCK8WzGci8lKbiB
 mg5dWl3P5ri6Hsf6K/R8f2LYddsW3m3QAAAA=
X-Change-ID: 20261210-hwmon-pcf8591-v1-7cea24ea362d
To: Guenter Roeck <linux@roeck-us.net>
Cc: Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Aurelien Jarno <aurelien@aurel32.net>, 
 linux-hwmon@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Miao Tianzhong <3514767322@qq.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796905610; l=1649;
 i=3514767322@qq.com; s=default; h=from:subject:message-id;
 bh=M+S5U/RaMl5Dcm30hkK3VlJu2fh5D0bJT1SbtgQ45Wo=;
 b=TMUmJtrgGnHZhEDCAPpl3wzAzUsdcTeAbc/6AzoRPwZogmbe6lJg7PWo/M36HLEw1oU9CZ5BN
 BhzWbdKCkRVBtqoUm/u5UD2BxdakPfcpcoeQJ7kfkTp9lcY8bZotDtP
X-Developer-Key: i=3514767322@qq.com; a=ed25519;
 pk=VaXiL+9MRiErF9XrJB+1t1IDrfFIVne11twJP7ImNgY=
X-Endpoint-Received: by B4 Relay for 3514767322@qq.com/default with auth_id=1791
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Hi Guenter,

this is a conversion of the pcf8591 driver to the current hwmon API, plus
a devicetree binding for the chip.

The driver still uses hwmon_device_register() and creates its attributes
by hand on the i2c client, so in*_input does not end up under
/sys/class/hwmon. Patch 1 moves it to
devm_hwmon_device_register_with_info(), so the hwmon core creates the
attributes. The input_mode parameter is still supported and decides
which channels are visible, and out0_enable/out0_output stay as an extra
attribute group. While I was there I also stopped ignoring the errors
from the initial control byte write, so a chip that does not answer now
fails the probe instead of being registered anyway.

Patch 2 adds the binding.

I tested this on an Orange Pi Zero 2 (Allwinner H616) with a PCF8591 on
i2c3: the driver probes, all four inputs read correctly, a 1 Hz triangle
wave on AIN0 is sampled with a 1.00 s period, and the DAC output works.

This is my first series for hwmon, so I would be glad to get any feedback
on the approach. I'm happy to rework anything that does not follow the
usual conventions. :)

---
Miao Tianzhong (2):
      hwmon: (pcf8591) convert to hwmon_device_register_with_info()
      dt-bindings: hwmon: add NXP PCF8591

 .../devicetree/bindings/hwmon/nxp,pcf8591.yaml     |  39 +++
 drivers/hwmon/pcf8591.c                            | 335 +++++++++++----------
 2 files changed, 221 insertions(+), 153 deletions(-)
---
base-commit: 36727e33dc6a7655d52370afb22696a0b418d70c
change-id: 20261210-hwmon-pcf8591-v1-7cea24ea362d

Best regards,
--  
Miao Tianzhong <3514767322@qq.com>

