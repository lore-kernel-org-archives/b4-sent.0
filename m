From: Peter LaDow <pladow@gmail.com>
Subject: [PATCH v6 0/4] leds: rgb: lp5860: Add I2C support
Date: Fri, 04 Dec 2026 07:15:09 -0800
Message-Id: <20261204-add-i2c-support-for-lp5860-v6-0-08ab1f8f4039@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAP3YEmsC/43Ny2rDMBCF4VcJWneK7na66nuULjyjUaKSxEZyT
 Evwu1dOFw1eBC9/OHznJgrnxEW87W4i85RK6i81/MtO0LG7HBhSqC201F4pLaELAZImKNdh6PM
 Isc9wGlzrJeybaFrUjKxIVGDIHNP3Hf/4/OtyxS+mcRGXxTGVsc8/9/dJLbtNR5MCBUYi7ZtAG
 Jv2/XDu0umV+rNYjia9ndKVQkJNLGXXRLemzD+lpXlKmUoxWu9DNKZqa8pupyxICKG1e6+N8aj
 WlHuk7FPKVcoSdq6NbMjhIzXP8y9yeWq9AgIAAA==
X-Change-ID: 20261120-add-i2c-support-for-lp5860-97f38b2ebe1c
To: Lee Jones <lee@kernel.org>, Pavel Machek <pavel@kernel.org>, 
 Griffin Kroah-Hartman <griffin@kroah.com>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Steffen Trumtrar <kernel@pengutronix.de>, Nam Tran <trannamatk@gmail.com>, 
 Steffen Trumtrar <s.trumtrar@pengutronix.de>
Cc: Peter LaDow <pladow@gmail.com>, linux-leds@vger.kernel.org, 
 devicetree@vger.kernel.org, linux-kernel@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796397313; l=3579;
 i=pladow@gmail.com; s=20261120; h=from:subject:message-id;
 bh=0mJco9jF7cyTqMyKyYCzlRcMNfxm+X4eWp7BOcRdJRY=;
 b=DU/ZwHds2ZqBUx4MCJdAdWoTml5WC8tApJoGTHtYBIVcXkxwhwtjOHHdU2KA3urhJFqg3Yowz
 dh828HN6F6AD6iKkuyO9DWLYMQmdJeGYT9iTSN0CYID98Wk/Ccwcbpr
X-Developer-Key: i=pladow@gmail.com; a=ed25519;
 pk=GEdL9uXOAV0PnykeFpXX87oqKs0/Ac0qAUc4Oow7WN4=
X-Endpoint-Received: by B4 Relay for pladow@gmail.com/20261120 with auth_id=1585
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This series adds I2C bus support for the Texas Instruments LP5860 RGB
LED matrix driver, documents the I2C Device Tree binding, and
consolidates common bus initialization logic into the core driver.

Signed-off-by: Peter LaDow <pladow@gmail.com>
---
Changes in v6:
- Call dev_err_probe() before fwnode_handle_put(led_node) in
  lp5860_iterate_subleds() to avoid a use-after-put when formatting
  %pfwP (1/4).
- Revert SPI example in leds-lp5860.yaml.
- Link to v5: https://patch.msgid.link/20261204-add-i2c-support-for-lp5860-v5-0-4cba58fe3c5b@gmail.com

Changes in v5:
- Split out off-by-one LED channel and dot bounds-check fixes into a
  standalone patch (1/4), and return -EINVAL instead of 0 when 'reg'
  exceeds LP5860_MAX_LED in lp5860_iterate_subleds().
- Remove redundant spi_setup() call in lp5860_probe() in the SPI probe
  consolidation patch (3/4).
- Link to v4: https://patch.msgid.link/20261203-add-i2c-support-for-lp5860-v4-0-dd84962336b1@gmail.com

Changes in v4:
- Add a dt-bindings patch documenting the LP5860 I2C 7-bit page-zero
  base address convention (0x40, 0x44, 0x48, or 0x4c) and adding an
  I2C example node to leds-lp5860.yaml.
- Consolidate common child-node validation, struct lp5860 allocation,
  mutex setup, and driver data assignment into lp5860_device_init().
- Simplify leds-lp5860-i2c to delegate common device initialization to
  lp5860_device_init(dev, regmap).

Changes in v3:
- Replace magic numbers with named defines for page shift, masks, and counts
- Drop struct lp5860_i2c wrapper and allocate struct i2c_client array directly
- Guard page index bounds explicitly in reg_read and reg_write callbacks
- Remove raw hex slave addresses from the probe error message
- Declare loop variable inline and document dummy client page addressing
- Link to v2: https://lore.kernel.org/r/20261120-add-i2c-support-for-lp5860-v2-1-bcb2ce00a7f5@gmail.com

Changes in v2:
- Use designated initializer (.name = "lp5860") in i2c_device_id table
- Link to v1: https://patch.msgid.link/20261120-add-i2c-support-for-lp5860-v1-1-30bc97dcbf78@gmail.com

To: Lee Jones <lee@kernel.org>
To: Pavel Machek <pavel@kernel.org>
To: Griffin Kroah-Hartman <griffin@kroah.com>
To: Rob Herring <robh@kernel.org>
To: Krzysztof Kozlowski <krzk+dt@kernel.org>
To: Conor Dooley <conor+dt@kernel.org>
To: Steffen Trumtrar <kernel@pengutronix.de>
To: Nam Tran <trannamatk@gmail.com>
To: Steffen Trumtrar <s.trumtrar@pengutronix.de>
Cc: linux-leds@vger.kernel.org
Cc: devicetree@vger.kernel.org
Cc: linux-kernel@vger.kernel.org

---
Peter LaDow (4):
      leds: rgb: lp5860: Fix off-by-one bounds checks for LED channels
      dt-bindings: leds: ti,lp5860: Document I2C interface
      leds: rgb: lp5860: Consolidate common probe setup in lp5860_device_init()
      leds: rgb: lp5860: Add I2C interface support

 .../devicetree/bindings/leds/leds-lp5860.yaml      |  44 ++++++++
 drivers/leds/rgb/Kconfig                           |  12 ++
 drivers/leds/rgb/Makefile                          |   1 +
 drivers/leds/rgb/leds-lp5860-core.c                |  43 +++++++-
 drivers/leds/rgb/leds-lp5860-i2c.c                 | 121 +++++++++++++++++++++
 drivers/leds/rgb/leds-lp5860-spi.c                 |  40 +------
 drivers/leds/rgb/leds-lp5860.h                     |   2 +-
 7 files changed, 222 insertions(+), 41 deletions(-)
---
base-commit: 6881bcee6db3a7a3f9ff2b5ff01a1b43ee97bc83
change-id: 20261120-add-i2c-support-for-lp5860-97f38b2ebe1c

Best regards,
--  
Peter LaDow <pladow@gmail.com>

