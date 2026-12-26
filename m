From: Jiang Tianyou <jiangtianyou189@gmail.com>
Subject: [PATCH v4 0/5] power: supply: Add Maxim MAX77843 wired charger
 support
Date: Sat, 26 Dec 2026 11:49:28 +0000
Message-Id: <20261226-power-supply-max77843-charger-v4-0-3ed918e7fe64@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/5XPTU7DMBAF4KtEXmPkv8SmK+6BWIztSWrUNKmdh
 FZV7s40ZVGxAZbPevrm+coK5oSF7aory7ikkoYjBfNUsbCHY4c8RcpMCdVIpQQfh0/MvMzjeLj
 wHs7WOqM5dXNH7w4kBglQeycZGWPGNp03/+39nsvsPzBMN/S7kfE00+HpXmMeCvIw9H2adpUIy
 geL1rYODC2oYxNBWxDGUWrRxmg8KsNu+j6VaciX7TOL3LA/7l4kF7x50QSGxtROv3Y9pMMzzdj
 kRf1LU6RFZwC1E02A+FPTj5r8TdOkoTfgbASQUj1q67p+AUlZAHzEAQAA
X-Change-ID: 20261220-power-supply-max77843-charger-8a1ec1aa5b81
To: lee@kernel.org, sre@kernel.org, krzk@kernel.org, cw00.choi@samsung.com
Cc: linux-samsung-soc@vger.kernel.org, linux-kernel@vger.kernel.org, 
 linux-pm@vger.kernel.org, mfd@lists.linux.dev
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798285768; l=2984;
 i=jiangtianyou189@gmail.com; s=default; h=from:subject:message-id;
 bh=62YodJu4T6H2OWfnqHpdM9I9JdczA01u9py04Qr8aGE=;
 b=+SIh+afPQPTjedVMB5PO7x3qn4nNLysoD6iwxmRkblYV3XPIemyGoAvfV0/w0p5sZ7fSGmyyx
 Chk0pr9uAhOBA3jdNQ1myA2KIA2UmVRl8Rp8+rgFhjry85511W2zNbL
X-Developer-Key: i=jiangtianyou189@gmail.com; a=ed25519;
 pk=4uLehdKTyYvyZDq7e33C2k5cY7Jo95krjI//yU5NOKo=
X-Endpoint-Received: by B4 Relay for jiangtianyou189@gmail.com/default with auth_id=1914
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

First fix MUIC and MFD teardown on adapter removal and preserve the
OTG limit when programming the charger regulator. These fixes can be
applied independently of the new driver. The MUIC cleanup should
precede enabling MFD child removal.

The last two patches use the existing platform cells without a new
DT binding and add read-only status polling every five seconds while
awake, with an immediate refresh after resume. Boards loading the
driver will see the new power supply.

Changes in v4
- Fix child and work lifetimes and preserve the OTG current limit.
- Serialize MUIC IRQ flags with a dedicated spinlock so the shared
  threaded IRQ does not block on worker I2C or extcon notifiers.
- Avoid duplicate charger init error logging in max77843_probe().
- Drop both unsupported firmware lookups and clarify MFD matching.
- Align top-off and high-temperature foldback reporting with the
  in-tree MAX77693 driver and refresh state immediately on resume.
- Compare the fields used by the charger, including both programmed
  currents. Cover the new file in the Maxim PMIC MAINTAINERS entry.
- Link to v3: https://lore.kernel.org/r/20261221-power-supply-max77843-charger-v3-0-eb4a87daa112@gmail.com

Changes in v3
- Drop the proposed DT child. Match the charger by platform name,
  use the parent firmware node and provide a platform module alias.
- Remove the redundant OF and device table includes.
- Link to v2: https://lore.kernel.org/r/20261220-power-supply-max77843-charger-v2-0-d84ae3806cad@gmail.com

Changes in v2
- Ignore self-supplied VBUS in OTG mode.
- Poll the OTG state as well as the input and battery status registers
  and discard incomplete samples on read failure.
- Link to v1: https://lore.kernel.org/r/20261220-power-supply-max77843-charger-v1-0-693fe7c64583@gmail.com

OpenAI Codex (GPT-6) assisted with development, commit messages and
local tests. Sashiko assisted with review. No hardware testing yet.

---
Jiang Tianyou (5):
      extcon: max77843: Drain MUIC work before releasing the IRQ domain
      mfd: max77843: Remove children before releasing the charger regmap
      regulator: max77693: Preserve the MAX77843 OTG current limit
      mfd: max77843: Match the charger and fuel gauge by platform name
      power: supply: max77843: Report wired charger state

 MAINTAINERS                             |   1 +
 drivers/extcon/extcon-max77843.c        | 170 ++++++------
 drivers/mfd/max77843.c                  |  69 ++---
 drivers/power/supply/Kconfig            |  11 +
 drivers/power/supply/Makefile           |   1 +
 drivers/power/supply/max77843-charger.c | 462 ++++++++++++++++++++++++++++++++
 drivers/regulator/max77693-regulator.c  |  11 +-
 7 files changed, 597 insertions(+), 128 deletions(-)
---
base-commit: 0c2bc7e77f8a46125d6da37a048612fe7dd4be24
change-id: 20261220-power-supply-max77843-charger-8a1ec1aa5b81

Best regards,
--  
Jiang Tianyou <jiangtianyou189@gmail.com>

