From: Jiang Tianyou <jiangtianyou189@gmail.com>
Subject: [PATCH v3 0/4] mfd: regulator: Add Samsung S2MPB02 companion PMIC
 support
Date: Mon, 21 Dec 2026 00:35:01 +0000
Message-Id: <20261221-regulator-s2mpb02-v3-0-98160fd7eabf@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/4WPMW7DMAxFr2JorgqKlq0kU+8RZJAo2lERx6lkG
 y0C372M06FTOz7g8/3PuyqcExd1qO4q85JKGq8C9Uul6OyvPesUhRUCtgYRdOZ+vvhpzLrgcAu
 A2oBlAjIthE7J3S1zlz435/H05DKHd6bpIfpJZP6YpWx6xlTwhTWNw5CmQwWEgRw71+28ldYmt
 tHXzoPdCXXsYrSB0aqH/ZyKjPnaHljMJvtj62I06MY0+xqA923n3/rBp8urVG+2Bf81oBiIaif
 3gBTsb8O6rt+4JIHsUgEAAA==
X-Change-ID: 20261220-regulator-s2mpb02-104ec0c160bf
To: krzk+dt@kernel.org, andre.draszik@linaro.org, conor+dt@kernel.org, 
 lee@kernel.org, broonie@kernel.org, lgirdwood@gmail.com, robh@kernel.org
Cc: devicetree@vger.kernel.org, linux-kernel@vger.kernel.org, 
 linux-leds@vger.kernel.org, mfd@lists.linux.dev, 
 linux-samsung-soc@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797813301; l=2156;
 i=jiangtianyou189@gmail.com; s=default; h=from:subject:message-id;
 bh=TN9n4GfLQOu19eqIzFh6YwYAeAwy54k25zs593bam4k=;
 b=y799L+qOfMleQtq8NiPkTyxZOGiPnTxkol67/S53QbSu4D3OMvr6XW4qX1r05BD0UgzSTlzBu
 6jT8G55pHZlCVfVCMvOh2gBsn/igEJCsnPemH7hqiWRhl48HL0xIJP9
X-Developer-Key: i=jiangtianyou189@gmail.com; a=ed25519;
 pk=4uLehdKTyYvyZDq7e33C2k5cY7Jo95krjI//yU5NOKo=
X-Endpoint-Received: by B4 Relay for jiangtianyou189@gmail.com/default with auth_id=1914
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The S2MPB02 shares a single I2C address between the regulators and
flash controller. Use the Samsung MFD core and register 21 regulators.
Flash and interrupt support can be added separately.

The first patch also fixes suspend on existing PMICs without an IRQ
chip. It can be applied independently. Enable MFD_SEC_I2C and
REGULATOR_S2MPB02 for the new device.

Changes in v3
- Guard PM operations for devices without a registered IRQ chip.
- Move I2C matching to sec-i2c and use a regulator platform child.
- Add BB1, including its voltage range and boot enable mode.
- Link to v2: https://lore.kernel.org/r/20261220-regulator-s2mpb02-v2-0-cc370e902cb4@gmail.com

Changes in v2
- Put the shared PMIC binding in mfd/ and describe BB1, IRQ and LEDs.
- Use a named initializer for the I2C ID.
- Link to v1: https://lore.kernel.org/r/20261220-regulator-s2mpb02-v1-0-5159300e96fa@gmail.com

Sashiko flagged issues in v2. OpenAI Codex (GPT-6) assisted with
review, code, commit messages and local testing. The changes were
built on v7.4-rc7. They have not been tested on hardware.

---
Jiang Tianyou (4):
      mfd: sec: Skip IRQ handling during sleep without an IRQ chip
      dt-bindings: mfd: Describe Samsung S2MPB02
      mfd: sec: Add support for Samsung S2MPB02
      regulator: Add support for Samsung S2MPB02

 .../devicetree/bindings/mfd/samsung,s2mpb02.yaml   | 113 +++++++++++
 drivers/mfd/Kconfig                                |   2 +-
 drivers/mfd/sec-common.c                           |  16 ++
 drivers/mfd/sec-i2c.c                              |  11 ++
 drivers/mfd/sec-irq.c                              |   1 +
 drivers/regulator/Kconfig                          |  11 ++
 drivers/regulator/Makefile                         |   1 +
 drivers/regulator/s2mpb02-regulator.c              | 211 +++++++++++++++++++++
 include/linux/mfd/samsung/core.h                   |   1 +
 9 files changed, 366 insertions(+), 1 deletion(-)
---
base-commit: 0c2bc7e77f8a46125d6da37a048612fe7dd4be24
change-id: 20261220-regulator-s2mpb02-104ec0c160bf

Best regards,
--  
Jiang Tianyou <jiangtianyou189@gmail.com>

