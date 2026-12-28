From: Xingjian Du <xingjian.du97@gmail.com>
Subject: [PATCH v2 0/2] regulator: isl6271a: add DT support and register
 fixes
Date: Mon, 28 Dec 2026 12:04:20 -0500
Message-Id: <20261228-b4-series-2-isl6271a-v2-0-f2a5cc874aec@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAJSWMmsC/4WNTQ6CMBBGr0Jm7Rg6lEJceQ/Doq0DjAExLRIN4
 e7ycwCXL/ne92aIHIQjXJIZAk8SZXiuQKcEfGufDaPcVwZKySiiAp3GQ0FCiZ2hQlksTJlmnms
 iLmFVX4Fr+ey3t+rg+HYP9uP2tS1aieMQvnt3UtvuT2JSmGJe5lpnxmnr8mvTW+nOfuihWpblB
 9EDEpjKAAAA
X-Change-ID: 20261227-b4-series-2-isl6271a-76803cef22e8
To: Liam Girdwood <lgirdwood@gmail.com>, Mark Brown <broonie@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Xingjian Du <xingjian.du97@gmail.com>
Cc: Uwe Kleine-Koenig <u.kleine-koenig@baylibre.com>, 
 devicetree@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-kernel@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798477460; l=3073;
 i=xingjian.du97@gmail.com; s=20261228; h=from:subject:message-id;
 bh=5UMc2gHkFBTns121WqWMOb+nreNr+abRbRae81pCODI=;
 b=cK4v21HP2nfY/lXpUdNfSYDqbL05eBxn3ZxnyCh3MUSa3juY25jzV3qz/71ZG4YJ9M9xhZF8X
 vBqY8WM/0mSAqtJlD3mVIgqVqb/a95l7cq2nO3oiHfm/0Fa4PZSkGWs
X-Developer-Key: i=xingjian.du97@gmail.com; a=ed25519;
 pk=GpFy4vAWEcPF9KpjB4bG0NmCI97UaWCgbQow8i5E0gc=
X-Endpoint-Received: by B4 Relay for xingjian.du97@gmail.com/20261228 with auth_id=2024
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This two-patch series enables Device Tree support for the Intersil
ISL6271A I2C voltage regulator and fixes its register read/write
handling so it can safely drive CPU core voltage scaling (DVFS) on
PXA27x devices such as the Sharp Zaurus SL-C3200.

- Patch 1 adds the binding (isil,isl6271a.yaml) describing the I2C PMIC
  node and its three outputs (core-buck, ldo1, and ldo2), along with a
  MAINTAINERS entry for the binding.
- Patch 2 adds OF matching to the existing isl6271a-regulator.c driver,
  adds the driver path to MAINTAINERS, and fixes three issues
  encountered when pairing it with cpufreq-dt on Zaurus hardware:
  1. Masking out the slew-rate bits (D5:D4) when reading back the
     voltage code (the chip returns the full command byte such as 0x1a,
     which previously exceeded n_voltages = 16 and failed).
  2. Preserving the default 1 mV/us slew rate (D5:D4 = 01) on writes
     and declaring a conservative 500 uV/us ramp_delay so voltage
     transitions finish settling before the CPU clock speeds up.
  3. Verifying that the chip responds over I2C during probe and avoiding
     a NULL i2c_device_id dereference on Device Tree probes.

Testing:
Both patches pass make ARCH=arm dt_binding_check,
scripts/checkpatch.pl --strict, and ARMv5 W=1 compilation with zero
warnings. Runtime probing and cpufreq-dt voltage scaling were verified
in QEMU's terrier machine (with an emulated ISL6271A returning 0x1a at
reset); physical SL-C3200 hardware testing is pending.

---
Changes in v2:
- Patch 1: Change subject prefix to "regulator: dt-bindings:" per Mark
  Brown.
- Patch 1: Simplify commit message, drop unnecessary '|' on YAML
  description, remove redundant linux-kernel@vger.kernel.org from
  MAINTAINERS, and move the existing driver's F: entry to patch 2 per
  Krzysztof Kozlowski.
- Patch 2: Drop redundant <linux/mod_devicetable.h> include per Uwe
  Kleine-Koenig.
- Patch 2: Add Fixes tag for the get_voltage_sel() mask regression and
  add drivers/regulator/isl6271a-regulator.c to MAINTAINERS.
- Link to v1: https://patch.msgid.link/20261227-b4-series-2-isl6271a-v1-0-5854436b4ab5@gmail.com

To: Xingjian Du <xingjian.du97@gmail.com>
To: Liam Girdwood <lgirdwood@gmail.com>
To: Mark Brown <broonie@kernel.org>
To: Rob Herring <robh@kernel.org>
To: Krzysztof Kozlowski <krzk+dt@kernel.org>
To: Conor Dooley <conor+dt@kernel.org>
Cc: linux-kernel@vger.kernel.org
Cc: devicetree@vger.kernel.org

---
Xingjian Du (2):
      regulator: dt-bindings: add Intersil ISL6271A
      regulator: isl6271a: add DT support, mask readback, keep slew rate

 .../bindings/regulator/isil,isl6271a.yaml          | 74 ++++++++++++++++++++++
 MAINTAINERS                                        |  6 ++
 drivers/regulator/isl6271a-regulator.c             | 43 ++++++++++---
 3 files changed, 115 insertions(+), 8 deletions(-)
---
base-commit: a79543c10b2022bbe6bc557a4c2f945f3b959e9e
change-id: 20261227-b4-series-2-isl6271a-76803cef22e8

Best regards,
--  
Xingjian Du <xingjian.du97@gmail.com>

