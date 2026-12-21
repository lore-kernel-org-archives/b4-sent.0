From: Erik Peterson <emcp@enser.io>
Subject: [PATCH 0/5] power: supply: max17042_battery: Fixes seen on the
 MAX77705 gauge
Date: Mon, 21 Dec 2026 07:48:24 +0000
Message-Id: <20261221-b4-max17042-v1-0-90ae61a26cc5@enser.io>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/zWOwQ7CIBBEf6XZs8SCta3+ivEAuLVrIjUsGkzDv
 8tqPL7JzMuswBgJGY7NChFfxLSECnrTgJ9tuKKiS2Uwrem10aNynbrbrIe2M2pnDs7bSe/7cYC
 6eEScKH9tp/OP+elu6JMopOEso3LRBj9LJLgNmJP6+6U0E6clvuVTKeUDDdnI0qMAAAA=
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797839314; l=2158;
 i=emcp@enser.io; s=ultron; h=from:subject:message-id;
 bh=EwuJZQp9ayjuxmr5fzZIo3RrCndLGlkA4QqhPpKpr3A=;
 b=Zs6p75aH+mcGqt0pEqwXHD1SF3wnwiuzIHJGw+LM+5NCF4l4G9VcYWC7Us86t6EqrmAKZOmPU
 J3Kai8a4eYQDKwAw6c2Bb9hgMpR3z3vTCTD2thlhjHzsXlKJgN9vUba
X-Developer-Key: i=emcp@enser.io; a=ed25519;
 pk=5sG48Lul+Vn7OzXu3VZrCWk5uvEFPYMXYnAV0TZR/tY=
X-Endpoint-Received: by B4 Relay for emcp@enser.io/ultron with auth_id=1598
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

These patches fix four things in max17042_battery, found with the
MAX77705 fuel gauge of a Samsung Galaxy Tab S7+ (SM8250), which the
driver serves as a MAX17047:

 - Patch 1: a gauge cell without an interrupt logged two errors at probe
   and passed -ENXIO on as its IRQ.
 - Patch 2: cycle_count was reported in percent of a cycle, 100 times
   too high.
 - Patch 3: the Age register, the gauge's own health estimate, was not
   exposed. It is now state_of_health.
 - Patches 4 and 5: a board that wires the battery thermistor to an ADC
   instead of the gauge can name that io-channel, and the driver reads
   the temperature from it.

Tested on the Tab S7+ with next-20261218 and this series:

 - No IRQ errors at probe (two lines without patch 1).
 - Cycles register 802 reads as cycle_count 8.
 - Age 0x5c17 reads as state_of_health 92.
 - temp reads 22.5 C against 22.544 C on the PM8150L thermistor channel,
   and stays with it (22.6 to 22.7 C) while three minutes of CPU load
   take the SoC from 28.4 to 61.6 C.

Patch 2 divides by 100 for every chip type the driver serves, and patch 3
assumes Age has the same meaning on all of them. The MAX17042 and
MAX17047 datasheets support both; the other types were not checked.
André, could you say whether this holds for the MAX77759?

---
---
Erik Peterson (5):
      power: supply: max17042_battery: Treat a missing platform IRQ as no IRQ
      power: supply: max17042_battery: Report cycle_count in full cycles
      power: supply: max17042_battery: Report the Age register as state_of_health
      dt-bindings: power: supply: max17042: Add a temperature io-channel
      power: supply: max17042_battery: Read the temperature from an io-channel

 .../bindings/power/supply/maxim,max17042.yaml      |  9 +++++
 drivers/power/supply/Kconfig                       |  1 +
 drivers/power/supply/max17042_battery.c            | 39 ++++++++++++++++++++--
 3 files changed, 47 insertions(+), 2 deletions(-)
---
base-commit: 1c7085b7b1c1af7a491a7c8275f02acb853e4045
change-id: 20261218-b4-max17042-329bcaf15687

Best regards,
--  
Erik Peterson <emcp@enser.io>

