From: Erik Peterson <emcp@enser.io>
Subject: [PATCH v2 0/6] power: supply: max17042_battery: Fixes seen on the
 MAX77705 gauge
Date: Thu, 24 Dec 2026 03:28:48 +0000
Message-Id: <20261224-b4-max17042-v2-0-56e1d576995b@enser.io>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/1WPwQ6CMAyGX8X0bJVVGODJ9zActllkJg6zIcEQ3
 t0N4sHj1/792s4Q2FsOcN7N4Hm0wfYuAu13YDrl7oz2FhkoIylIVKhzfKpJlFlOeKJaG9WKQlY
 lxImX59ZOq+3abBze+sFmSIqU0Cowaq+c6VIp4dHxNODmJ5FCnQ1D7z/rTaNIMvi1/9aPAjOsM
 8VSKJLGFBd28Z2D7aFZluUL2Zxfu9wAAAA=
X-Change-ID: 20261218-b4-max17042-329bcaf15687
To: Sebastian Reichel <sre@kernel.org>
Cc: Hans de Goede <hansg@kernel.org>, Krzysztof Kozlowski <krzk@kernel.org>, 
 Marek Szyprowski <m.szyprowski@samsung.com>, 
 Sebastian Krzyszkowiak <sebastian.krzyszkowiak@puri.sm>, 
 Purism Kernel Team <kernel@puri.sm>, Rob Herring <robh@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 =?utf-8?q?Andr=C3=A9_Draszik?= <andre.draszik@linaro.org>, 
 linux-pm@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Erik Peterson <emcp@enser.io>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798082930; l=3450;
 i=emcp@enser.io; s=ultron; h=from:subject:message-id;
 bh=Hkae2eGKvX7bafD0P1P/HI1v1r9zzAqSch4LNT5p7ZM=;
 b=yojUn19n9UdTLUUhh4yC1VYYK3IrBeHkZJ0agLbpU4otzWdBMGA8166W+gKQqlb58nEhc15ca
 jWeglOo83i/A+G5d6uOQpHL47AsHGBDVXpSz3/C4Rz276s1mfhrmREY
X-Developer-Key: i=emcp@enser.io; a=ed25519;
 pk=5sG48Lul+Vn7OzXu3VZrCWk5uvEFPYMXYnAV0TZR/tY=
X-Endpoint-Received: by B4 Relay for emcp@enser.io/ultron with auth_id=1598
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

These patches fix four things in max17042_battery, found with the
MAX77705 fuel gauge of a Samsung Galaxy Tab S7+ (SM8250), which the
driver serves as a MAX17047, and keep the gauge's own temperature in
step with an external thermistor:

 - Patch 1: a gauge cell without an interrupt logged two errors at probe
   and passed -ENXIO on as its IRQ.
 - Patch 2: cycle_count was reported in percent of a cycle, 100 times
   too high.
 - Patch 3: the Age register, the gauge's own health estimate, is now
   state_of_health.
 - Patches 4 and 5: a board that wires the battery thermistor to an ADC
   instead of the gauge can name that io-channel, and the driver reads
   the temperature from it.
 - Patch 6 (new): when CONFIG.TEX is set, the driver also writes that
   temperature to the gauge, so the gauge's alerts and its own model use
   it.

Tested on the Tab S7+ (next-20261218 kernel; this series' driver loaded
as a module, v1's as the control):

 - No IRQ errors at probe.
 - Cycles 0x0359 reads as cycle_count 8, Age 0x5c17 as state_of_health 92.
 - With v1 the gauge's Temp register stayed at 20.6 C while the
   thermistor read 19.0 C. With this series it matches the thermistor
   within 0.1 C: every 20 s, through six minutes of CPU load, and after
   s2idle (a value forced to 30 C before suspend read 19.7 C right after
   resume).
 - temp_alert_max at 20 C: v1 raised the gauge's Tmx alert from the
   stale 20.6 C; this series does not, and raises it at 18 C.
 - With CONFIG_IIO=n the driver builds and links; v1 did not.

Not tested: gauges other than the MAX77705, and a gauge with an
interrupt (the S7+ cell has none).

---
Changes in v2:
- Patch 1: only -ENXIO means "no interrupt"; any other error fails the
  probe. Fixes: tag. (André)
- Patch 2: Fixes: tag; the MAX77759 counts the same way. (André, Sashiko)
- Patch 3: state_of_health is clamped to 100 and is not exposed on gauges
  without current sensing. (André, Sashiko)
- Patch 4: io-channel-names is required with io-channels. (Sashiko, Conor)
- Patch 5: the io-channel code is built only with CONFIG_IIO, which fixes
  the link failure the kernel test robot reported. The TEX limitation is
  stated in the log. (kernel test robot, Sashiko, André)
- Patch 6 is new: write the temperature to the gauge at probe, on resume,
  on each read and every 20 s. (André)
- Dropped the AI-assistance paragraph. (Conor)
- Link to v1: https://lore.kernel.org/r/20261221-b4-max17042-v1-0-90ae61a26cc5@enser.io

---
Erik Peterson (6):
      power: supply: max17042_battery: Treat a missing platform IRQ as no IRQ
      power: supply: max17042_battery: Report cycle_count in full cycles
      power: supply: max17042_battery: Report the Age register as state_of_health
      dt-bindings: power: supply: max17042: Add a temperature io-channel
      power: supply: max17042_battery: Read the temperature from an io-channel
      power: supply: max17042_battery: Write the io-channel temperature to the gauge

 .../bindings/power/supply/maxim,max17042.yaml      | 12 +++
 drivers/power/supply/Kconfig                       |  1 +
 drivers/power/supply/max17042_battery.c            | 92 +++++++++++++++++++++-
 3 files changed, 101 insertions(+), 4 deletions(-)
---
base-commit: 742bc5bf1c12d4ca86de3d45fc3347781332dd54
change-id: 20261218-b4-max17042-329bcaf15687

Best regards,
--  
Erik Peterson <emcp@enser.io>

