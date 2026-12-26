From: Jiang Tianyou <jiangtianyou189@gmail.com>
Subject: [PATCH v5 0/4] mfd: regulator: Add Samsung S2MPB02 companion PMIC
 support
Date: Sat, 26 Dec 2026 11:49:17 +0000
Message-Id: <20261226-regulator-s2mpb02-v5-0-85b0775f4213@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/4XQTW7DIBAF4KtYrEsFAzZ2Vr1H1QU/g0MVxwnYV
 qvId+/E6SKKqmb5pJnvDVxYwZywsF11YRmXVNJ4pFC/VMzv7bFHngJlBgIaCSB4xn4+2GnMvMB
 wcgK4FBq98LIRLjLaO2WM6Wsz3z9uuczuE/10hX4nMp5nKptuY8zZgtyPw5CmXSU8OG/QmNhaT
 a11aIJVxgrdUopoQtAOQbOrvk+FjvneHrDIDfvn1kVywWtZd0oI7Jpo3/rBpsMrVW/aAk8FIMF
 7ZWhfgHf6UVD3gvxLUCR0Lf1XDAati4+CfipoEkC5rg5WOvDdvbCu6w+EStzJ1gEAAA==
X-Change-ID: 20261220-regulator-s2mpb02-104ec0c160bf
To: broonie@kernel.org, krzk+dt@kernel.org, lgirdwood@gmail.com, 
 conor+dt@kernel.org, robh@kernel.org, andre.draszik@linaro.org, 
 lee@kernel.org
Cc: dsankouski@gmail.com, linux-kernel@vger.kernel.org, 
 linux-leds@vger.kernel.org, mfd@lists.linux.dev, 
 linux-samsung-soc@vger.kernel.org, devicetree@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798285757; l=4145;
 i=jiangtianyou189@gmail.com; s=default; h=from:subject:message-id;
 bh=BLkwfiz4jQJDRz+jniEdJvNORjmSW3vJJpKeSk2+MR4=;
 b=J3uawxjgkMb1Mio+6dU/xTjetIzEJJQ1SGQGF6mU+ut3Vpg9+GBkbqNvsSPecaecgm0oYFtNI
 Z/ud2d/lGwmCMvyuKqglaS4KkoKq5jMOdAtepWFrxtqNllztThlOBh1
X-Developer-Key: i=jiangtianyou189@gmail.com; a=ed25519;
 pk=4uLehdKTyYvyZDq7e33C2k5cY7Jo95krjI//yU5NOKo=
X-Endpoint-Received: by B4 Relay for jiangtianyou189@gmail.com/default with auth_id=1914
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The S2MPB02 shares a single I2C address between the regulators and
flash controller. Use the Samsung MFD core and register 21 regulators.
The MFD driver registers the PMIC interrupt chip when interrupts is
present in DT; flash LED support can be added separately.

The first patch also fixes suspend on existing PMICs without an IRQ
chip. It can be applied independently. Enable MFD_SEC_I2C and
REGULATOR_S2MPB02 for the new device.

Changes in v5
- Correct the no-IRQ probe explanation and give two examples from
  the DTs at the commit that changed non-wakeup PM handling.
- Give S2MPB02 its own register bounds, add s2mpb02_irq_chip in
  sec-irq.c with an 8-bit _UNUSED mask and .init_ack_masked = true
  (per Andre Draszik's review), mark INT1 precious, cache INT1M under
  REGCACHE_FLAT_S, document the ID register and share register offsets
  with the regulator.
- Omit child regmap IRQ resources when sec_irq_init() returns NULL and
  track enable_irq_wake() success so resume stays balanced.
- Share S2MPB02 register offsets, regulator bitfield masks and
  enum s2mpb02_regulators in include/linux/mfd/samsung/s2mpb02.h,
  add explicit <linux/array_size.h>, <linux/dev_printk.h> and
  <linux/err.h> includes, use rdev->desc->enable_mask in
  s2mpb02_buck_enable() and replace raw 0xff with
  S2MPB02_BUCK_VSEL_MASK (GENMASK(7, 0)) (per Andre Draszik's
  2026-12-26 review).
- Allow COMPILE_TEST for REGULATOR_S2MPB02 like the sibling drivers.
- Carry Krzysztof Kozlowski's Reviewed-by on patch 2/4 (unchanged
  since v4) and drop his v4 Reviewed-by on patch 4/4 due to the
  regulator driver updates.
- Link to v4: https://lore.kernel.org/r/20261221-regulator-s2mpb02-v4-0-23b95da1b2c9@gmail.com

Changes in v4
- Trace the sleep failure to S2DOS05, the first user without an
  IRQ chip, and drop the earlier Fixes tag.
- Show the interrupt and flash LED in the binding example.
- Reuse the uncached 8-bit regmap. The downstream interrupt handler
  services LED completion, so defer IRQ support to an LED consumer.
- Explain why enabling a buck must preserve PWREN control and drop
  the redundant device table include.
- Link to v3: https://lore.kernel.org/r/20261221-regulator-s2mpb02-v3-0-98160fd7eabf@gmail.com

Changes in v3
- Guard PM operations for devices without a registered IRQ chip.
- Move I2C matching to sec-i2c and use a regulator platform child.
- Add BB1, including its voltage range and boot enable mode.
- Link to v2: https://lore.kernel.org/r/20261220-regulator-s2mpb02-v2-0-cc370e902cb4@gmail.com

Changes in v2
- Put the shared PMIC binding in mfd/ and describe BB1, IRQ and LEDs.
- Use a named initializer for the I2C ID.
- Link to v1: https://lore.kernel.org/r/20261220-regulator-s2mpb02-v1-0-5159300e96fa@gmail.com

OpenAI Codex (GPT-6) assisted with development, commit messages and
local tests. Sashiko assisted with review. No hardware testing yet.

---
Jiang Tianyou (4):
      mfd: sec: Skip IRQ handling during sleep without an IRQ chip
      dt-bindings: mfd: Describe Samsung S2MPB02
      mfd: sec: Add support for Samsung S2MPB02
      regulator: Add support for Samsung S2MPB02

 .../devicetree/bindings/mfd/samsung,s2mpb02.yaml   | 128 ++++++++++++++
 drivers/mfd/Kconfig                                |   2 +-
 drivers/mfd/sec-common.c                           |  92 +++++++++-
 drivers/mfd/sec-i2c.c                              |  32 ++++
 drivers/mfd/sec-irq.c                              |  20 +++
 drivers/regulator/Kconfig                          |  11 ++
 drivers/regulator/Makefile                         |   1 +
 drivers/regulator/s2mpb02-regulator.c              | 190 +++++++++++++++++++++
 include/linux/mfd/samsung/core.h                   |   6 +-
 include/linux/mfd/samsung/irq.h                    |  12 ++
 include/linux/mfd/samsung/s2mpb02.h                |  65 +++++++
 11 files changed, 550 insertions(+), 9 deletions(-)
---
base-commit: 0c2bc7e77f8a46125d6da37a048612fe7dd4be24
change-id: 20261220-regulator-s2mpb02-104ec0c160bf

Best regards,
--  
Jiang Tianyou <jiangtianyou189@gmail.com>

