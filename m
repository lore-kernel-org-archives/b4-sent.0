From: =?utf-8?q?Moln=C3=A1r_M=C3=A1t=C3=A9?= <r4nd3l8888@gmail.com>
Subject: [PATCH v8 00/10] Add the remaining AXP192 PMIC support
Date: Mon, 07 Dec 2026 13:39:20 +0100
Message-Id: <20261207-axp192-v8-0-26fc6a4890b4@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
X-B4-Tracking: v=1; b=H4sIAPioFmsC/2WNQQ6CMBBFr0JmbU0ZYguuvIdhUdsBxgglLTYYw
 t0FXLp8yfvvLxApMEW4ZgsEShzZDxuUpwxsZ4aWBLuNASWqHKUSZh7zCoVTCquSXFNQBZs8Bmp
 4PkL3+sfx/XiSnfb1bnQcJx8+x1PSu/cXTVpIIVHKxmrtzKW4tb3h19n6Hup1Xb9SUtU0rgAAA
 A==
X-Change-ID: 20261206-axp192-d66298edf3e9
To: Jonathan Cameron <jic23@kernel.org>, Andy Shevchenko <andy@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Chen-Yu Tsai <wens@kernel.org>, 
 Sebastian Reichel <sre@kernel.org>, Liam Girdwood <lgirdwood@gmail.com>, 
 Mark Brown <broonie@kernel.org>, 
 Dmitry Torokhov <dmitry.torokhov@gmail.com>, Lee Jones <lee@kernel.org>
Cc: devicetree@vger.kernel.org, linux-kernel@vger.kernel.org, 
 linux-pm@vger.kernel.org, linux-input@vger.kernel.org, mfd@lists.linux.dev, 
 Aidan MacDonald <aidanmacdonald.0x0@gmail.com>, 
 Alex Bee <knaerzche@gmail.com>, 
 Andy Shevchenko <andriy.shevchenko@intel.com>, 
 =?utf-8?q?Moln=C3=A1r_M=C3=A1t=C3=A9?= <r4nd3l8888@gmail.com>, 
 Andy Shevchenko <andy.shevchenko@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796647162; l=4035;
 i=r4nd3l8888@gmail.com; s=20261206; h=from:subject:message-id;
 bh=WvSR3phQ0AMMz/9d8GPqE5wpXkKuY8gD6Kf3cibpLEc=;
 b=XiFiIn4v+dOJgV0rJhChCATb0xhM7gDeKndEgmPx+BQFBecnKFgXnQDYqX2KXVGONzGi326BE
 /LsnmC6zYZkBdSZXYZcl4bREym5YdAfI2igfFvDgF6fc5frn/7vupTh
X-Developer-Key: i=r4nd3l8888@gmail.com; a=ed25519;
 pk=o0eaP3d+Tu4uOuWOIB+3z9PU2PVp44IJx39jgd4q4F4=
X-Endpoint-Received: by B4 Relay for r4nd3l8888@gmail.com/20261206 with auth_id=1775
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This picks up Aidan MacDonald's AXP192 series [1]. The MFD core, ADC and
USB power supply parts were merged back then, but the regulator, battery
and binding patches were not, and Aidan has said he no longer works on
it [2]. I'm resending them, rebased on next-20261201, and adding a
capacity estimate and power key support on top.

TODO-BEFORE-SEND: retest v8 on the tablet, then delete this line.

Tested on next-20261201 on a Denver TAQ-10162 tablet (RK3126 + AXP192):
all regulators come up at their DT voltages, the battery, USB power
supply and power key work, and with a simple-battery OCV table in the
board DT the capacity tracks the battery voltage, so UPower no longer
shuts the tablet down at what it took for 0%.

I used an AI coding assistant (Claude) to rebase the series, draft the
new patches and commit messages, and run the hardware tests; I have
reviewed and tested every patch myself.

Changes since v6:
- dt-bindings and regulator patches: rebased only, tags kept.
- axp20x_battery patches: the driver has gained per-variant descriptors
  and callbacks (AXP717 support) since v6, so these were reworked to
  fit; review tags dropped for that reason.
- New: capacity estimate from the monitored battery's OCV table, since
  the AXP192 has no fuel gauge.
- New: axp20x-pek and mfd patches for the AXP192 power key, which only
  has short/long press interrupts and no edge interrupts.

[1] https://lore.kernel.org/all/20221016234335.904212-1-aidanmacdonald.0x0@gmail.com/
[2] https://lkml.iu.edu/hypermail/linux/kernel/2501.0/00419.html

---
Changes in v8:
- Drop the IIO ADC binding patch, Jonathan applied it.
- New patch 1: MICROVOLT_PER_MILLIVOLT in units.h (Andy).
- New patch 3: describe the AXP192 dcdc-freq range, ldoin-supply and
  drive-vbus-en in the MFD binding, which AXP192 boards failed against.
- regulator: LDO_IO0 starts at 1800 mV, 700 mV overflowed its 4-bit
  field.
- ccc table: reject currents above the last table entry.
- status without fuel gauge: move it into a helper with its own
  variables, report NOT_CHARGING when charging is disabled and UNKNOWN
  without a battery, use MICROVOLT_PER_MILLIVOLT (Andy); set has_fg on
  the AXP717.
- OCV capacity: use the battery info the power supply core keeps instead
  of a private copy, which also closes a race with probe; read the
  current only when the internal resistance is known; use MICRO (Andy);
  reuse the AXP20x property list.
- axp20x-pek: AXP192 power-on times are 128/512/1000/2000 ms, add its
  own table.
- New address for me, v7 came from matemolnar88@gmail.com.
- Link to v7: https://patch.msgid.link/20261206-axp192-v7-0-0200fc77da53@gmail.com

---
Aidan MacDonald (5):
      dt-bindings: power: axp20x-battery: Add AXP192 compatible
      regulator: axp20x: Add support for AXP192
      power: axp20x_battery: Add constant charge current table
      power: axp20x_battery: Support battery status without fuel gauge
      power: axp20x_battery: Add support for AXP192

Molnár Máté (5):
      units: Add MICROVOLT_PER_MILLIVOLT
      dt-bindings: mfd: x-powers,axp152: Describe AXP192 regulator properties
      power: axp20x_battery: Estimate AXP192 capacity from the OCV table
      Input: axp20x-pek: Add AXP192 support
      mfd: axp20x: Add the AXP192 power key cell

 .../devicetree/bindings/mfd/x-powers,axp152.yaml   |  35 +++-
 .../x-powers,axp20x-battery-power-supply.yaml      |   1 +
 drivers/input/misc/axp20x-pek.c                    |  36 +++-
 drivers/mfd/axp20x.c                               |  10 ++
 drivers/power/supply/axp20x_battery.c              | 196 +++++++++++++++++++--
 drivers/regulator/axp20x-regulator.c               | 100 ++++++++++-
 include/linux/units.h                              |   2 +
 7 files changed, 355 insertions(+), 25 deletions(-)
---
base-commit: d138596e9f822033490b2e577ec2ea64f2aa246c
change-id: 20261206-axp192-d66298edf3e9

Best regards,
--  
Molnár Máté <r4nd3l8888@gmail.com>

