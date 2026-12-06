From: =?utf-8?q?Moln=C3=A1r_M=C3=A1t=C3=A9?= <matemolnar88@gmail.com>
Subject: [PATCH v7 0/9] Add the remaining AXP192 PMIC support
Date: Sun, 06 Dec 2026 04:08:52 +0100
Message-Id: <20261206-axp192-v7-0-0200fc77da53@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
X-B4-Tracking: v=1; b=H4sIAMTRFGsC/yXMQQ5AMBCF4avIrDVhJENdRSzQwVggLdKkcXfF8
 kv+9wI4tsIO6iSA5UucbGtEmSYwzN06sRITDZgh5ZiR6vyea1SGCHXFZixYQ4x3y6P476hpf7u
 zX3g43jXc9wOlvDgYagAAAA==
X-Change-ID: 20261206-axp192-d66298edf3e9
To: Jonathan Cameron <jic23@kernel.org>, 
 David Lechner <dlechner@baylibre.com>, 
 =?utf-8?q?Nuno_S=C3=A1?= <nuno.sa@analog.com>, 
 Andy Shevchenko <andy@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Chen-Yu Tsai <wens@kernel.org>, 
 Sebastian Reichel <sre@kernel.org>, Liam Girdwood <lgirdwood@gmail.com>, 
 Mark Brown <broonie@kernel.org>, 
 Dmitry Torokhov <dmitry.torokhov@gmail.com>, Lee Jones <lee@kernel.org>
Cc: linux-iio@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-pm@vger.kernel.org, 
 linux-input@vger.kernel.org, mfd@lists.linux.dev, 
 Aidan MacDonald <aidanmacdonald.0x0@gmail.com>, 
 Alex Bee <knaerzche@gmail.com>, 
 =?utf-8?q?Moln=C3=A1r_M=C3=A1t=C3=A9?= <matemolnar88@gmail.com>, 
 Andy Shevchenko <andy.shevchenko@gmail.com>, Chen-Yu Tsai <wens@kernel.org>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796526534; l=2726;
 i=matemolnar88@gmail.com; s=20261206; h=from:subject:message-id;
 bh=aP+TSErZpctNwJYU37tAOSIxKQFybtG/DYhhOVeV/0I=;
 b=U1aQ2bfoN+qqy7uemClLTZ9IXBOBcQaZ2LoqoqsKjr+m/kJI872W10duz2GRSouWldXWyJS2w
 sRlJ7G0gi09BbRb9QMLT+OhG+WHeLfmkvsQxz9ZAVLrDLzNOQ2iQk1s
X-Developer-Key: i=matemolnar88@gmail.com; a=ed25519;
 pk=o0eaP3d+Tu4uOuWOIB+3z9PU2PVp44IJx39jgd4q4F4=
X-Endpoint-Received: by B4 Relay for matemolnar88@gmail.com/20261206 with auth_id=1759
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This picks up Aidan MacDonald's AXP192 series [1]. The MFD core, ADC and
USB power supply parts were merged back then, but the regulator, battery
and two binding patches were not, and Aidan has said he no longer works
on it [2]. I'm resending them, rebased on next-20261201, and adding
a capacity estimate and power key support on top.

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
Aidan MacDonald (6):
      dt-bindings: iio: adc: axp209: Add AXP192 compatible
      dt-bindings: power: axp20x-battery: Add AXP192 compatible
      regulator: axp20x: Add support for AXP192
      power: axp20x_battery: Add constant charge current table
      power: axp20x_battery: Support battery status without fuel gauge
      power: axp20x_battery: Add support for AXP192

Molnár Máté (3):
      power: axp20x_battery: Estimate AXP192 capacity from the OCV table
      Input: axp20x-pek: Add AXP192 support
      mfd: axp20x: Add the AXP192 power key cell

 .../bindings/iio/adc/x-powers,axp209-adc.yaml      |  18 ++
 .../x-powers,axp20x-battery-power-supply.yaml      |   1 +
 drivers/input/misc/axp20x-pek.c                    |  29 ++-
 drivers/mfd/axp20x.c                               |  10 ++
 drivers/power/supply/axp20x_battery.c              | 195 +++++++++++++++++++--
 drivers/regulator/axp20x-regulator.c               | 100 ++++++++++-
 6 files changed, 328 insertions(+), 25 deletions(-)
---
base-commit: d138596e9f822033490b2e577ec2ea64f2aa246c
change-id: 20261206-axp192-d66298edf3e9

Best regards,
--  
Molnár Máté <matemolnar88@gmail.com>

