From: Xianwei Zhao <xianwei.zhao@amlogic.com>
Subject: [PATCH v7 0/2] thermal: Add support A9
Date: Wed, 23 Dec 2026 02:19:50 +0000
Message-Id: <20261223-a9-thermal-v7-0-c0caca5835c9@amlogic.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAMYvK2sC/2XPTWrDMBCG4asErauiGVl/XfUepQtZGsWCOC5yM
 C3Bd68cSmPh5Sd4XjR3NlPJNLO3050VWvKcp2sd5uXEwuCvZ+I51s1QoBZGSO4dvw1URn/hSWO
 gpMk7SKyCr0Ipfz9iH591D3m+TeXn0V5ge/3LSLHPLMAFj8bqKE3ovbLvfrxM5xxewzSyLbTgE
 1uABmPFJsYgZQ/QO3/EcoexxbJiQcb3SboOSB5xt8eqwd32bZuCs8qFhHjE6okdtDeriq3DaJw
 1KAmOWP9jQLAN1tvNZKzTlJIOpsXruv4CtsM0KtcBAAA=
X-Change-ID: 20260703-a9-thermal-f62cef6ea91f
To: Guillaume La Roque <glaroque@baylibre.com>, 
 "Rafael J. Wysocki" <rafael@kernel.org>, 
 Daniel Lezcano <daniel.lezcano@kernel.org>, Zhang Rui <rui.zhang@intel.com>, 
 Lukasz Luba <lukasz.luba@arm.com>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: linux-pm@vger.kernel.org, linux-amlogic@lists.infradead.org, 
 devicetree@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Xianwei Zhao <xianwei.zhao@amlogic.com>, 
 Conor Dooley <conor.dooley@microchip.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797992392; l=2401;
 i=xianwei.zhao@amlogic.com; s=20251216; h=from:subject:message-id;
 bh=hHbg9xaGr01DkZ+cKzh9rjyz+te3S0NiioFZ/zsjX5A=;
 b=Rct6PsXOmaXyVXPm7VCn6Qk6nG/sS8Dmgswusdo+sOQtbHpYMWVBT8tBqCT2AYO6HkHoNIRUZ
 lgQHhd764ITCRd3+K4buyNSAKrBAL8HZxte3tCEiBnmLLTHM/0Q9WAv
X-Developer-Key: i=xianwei.zhao@amlogic.com; a=ed25519;
 pk=dWwxtWCxC6FHRurOmxEtr34SuBYU+WJowV/ZmRJ7H+k=
X-Endpoint-Received: by B4 Relay for xianwei.zhao@amlogic.com/20251216 with auth_id=578
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Document the thermal controller compatibles for the Amlogic A9 SoC
And add driver support for the Amlogic A9 thermal controller.

Signed-off-by: Xianwei Zhao <xianwei.zhao@amlogic.com>
---
Changes in v7:
- Remove redundant descriptions "bindings".
- Reuse existing register definitions and FIELD_PREP() for reboot time configuration.
- Improve temperature code calculation and ensure hardware reset is disabled safely during thermal sensor setup and teardown.
- Link to v6: https://lore.kernel.org/r/20261218-a9-thermal-v6-0-7e7896eff6c7@amlogic.com

Changes in v6:
- Bindings: rebase code, only add compatibles for A9.
- Driver: rebase code, adapt the exit code, and modify reset_temp only support A9.
- Link to v5: https://lore.kernel.org/r/20260910-a9-thermal-v5-0-892d798723e1@amlogic.com

Changes in v5:
- Check enable clock func returns and set the restart time of register separately.
- Link to v4: https://lore.kernel.org/r/20260825-a9-thermal-v4-0-d8fc9859cf22@amlogic.com

Changes in v4:
- Fix type error in comit mesage, and set factor valid value. 
- Link to v3: https://lore.kernel.org/r/20260821-a9-thermal-v3-0-0e7abf3941e3@amlogic.com

Changes in v3:
- Binding: add restrictive conditions for clock, and remove remove "amlogic,hw-reset-temp" property.
- Driver: add private data reset_temp instead of get value from DTS.
- Link to v2: https://lore.kernel.org/r/20260811-a9-thermal-v2-0-7ddc33b11b9a@amlogic.com

Changes in v2:
- Fix the spelling mistakes (clock-names) and reset-temp properties is visible to old chips.
- Adjust the clock enable sequence in resume func and remove the clock disable in remove func.
- Add the judgment on the divisor zero.
- Add description of support for over-temperature reset for old chips in commit message.
- Link to v1: https://lore.kernel.org/r/20260730-a9-thermal-v1-0-d786d37cba58@amlogic.com

---
Xianwei Zhao (2):
      dt-bindings: thermal: amlogic: Add A9 thermal controller
      thermal: amlogic: Add support for A9 thermal controller

 .../bindings/thermal/amlogic,thermal.yaml          |  5 +-
 drivers/thermal/amlogic_thermal.c                  | 91 ++++++++++++++++++++++
 2 files changed, 95 insertions(+), 1 deletion(-)
---
base-commit: 1c7085b7b1c1af7a491a7c8275f02acb853e4045
change-id: 20260703-a9-thermal-f62cef6ea91f

Best regards,
-- 
Xianwei Zhao <xianwei.zhao@amlogic.com>

