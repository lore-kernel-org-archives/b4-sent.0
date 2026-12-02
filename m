From: Michiel van Beers <michielvanbeers@gmail.com>
Subject: [PATCH 0/3] regulator: Add Maxim MAX17135 E-paper PMIC driver
Date: Wed, 02 Dec 2026 17:43:37 +0100
Message-Id: <20261202-max17135-v1-0-beae6b70d575@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIALlKEGsC/6tWKk4tykwtVrJSqFYqSi3LLM7MzwNyDHUUlJIzE
 vPSU3UzU4B8JSMDIzNDIKGbm1hhaG5obKprkGqZnGRibmqUZpGmBFReUJSallkBNio6FsIvLk3
 KSk0uAelXqq0FAHtsh7tsAAAA
X-Change-ID: 20261202-max17135-0e9cb4752f8f
To: Michiel van Beers <michielvanbeers@gmail.com>, 
 Liam Girdwood <lgirdwood@gmail.com>, Mark Brown <broonie@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Guenter Roeck <linux@roeck-us.net>, 
 Jonathan Corbet <corbet@lwn.net>, Shuah Khan <skhan@linuxfoundation.org>, 
 Randy Dunlap <rdunlap@infradead.org>
Cc: linux-kernel@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-hwmon@vger.kernel.org, linux-doc@vger.kernel.org, 
 Andreas Kemnade <andreas@kemnade.info>, Pablo Mazzini <pmazzini@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796229839; l=2801;
 i=michielvanbeers@gmail.com; s=20261107; h=from:subject:message-id;
 bh=8nS225yepYLY0rzSLBVzxYZDJIIdroAu2YqNQFyii+0=;
 b=Nnb51gOFyRRDzwu20bLPJ5xij423WliUmV/uxEZegYzr6HINIbEB8zL+/lCesCU1qp6UGuuMj
 nzpeWHrbbYiA6XK31XNTyPbfWoF7G/fXjYI7ZTWDt1Znp+cYNSqEX3H
X-Developer-Key: i=michielvanbeers@gmail.com; a=ed25519;
 pk=C+lOje7u3+2x3o2NLMXrwz2veP2++eXfIi9MtYsUo4k=
X-Endpoint-Received: by B4 Relay for michielvanbeers@gmail.com/20261107 with auth_id=1444
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This series adds support for the Maxim MAX17135, a power management IC
for E-paper displays. It provides the source and gate driver rails, a
VCOM amplifier and a temperature sensor. My use case is the Onyx Boox
Leaf e-reader (SDM636). The board devicetree is not upstream yet.

The layout follows the TPS65185, FP9931 and SY7636A drivers. Patch 1
adds the binding, patch 2 the regulator driver and patch 3 the hwmon
driver, which needs the header that patch 2 adds.

The chip keeps VCOM and the sequencing delays in a non-volatile memory
that survives only a few writes. The driver never writes it; both are
only set through the volatile registers.

Testing:
- Onyx Boox Leaf, 7.2.y kernel (sdm660-mainline) with this series and
  two local patches: devm_kzalloc() instead of devm_kzalloc_obj(), which
  7.2 lacks, and a board specific supply and preset check. 14 display
  updates, one of them after a suspend to idle and resume, all drew
  correctly. The die temperature reads 22.5 to 25.5 degrees C.
- dt_binding_check, arm64 build with W=1 and sparse, x86_64 build with
  W=1 and CONFIG_OF disabled, htmldocs: no warnings.

Not tested, as this board does not use them: switching with the EN and
CEN GPIOs, and setting VCOM and the delays from the devicetree. The
power good timeout and fault paths did not trigger.

AI disclosure: I prepared this series with Claude Code (Anthropic,
Claude Fable 5.2). It drafted the binding, the drivers and the commit
messages from the datasheet and my requirements. The builds and tests
above were run under my supervision; I checked the display in the
hardware tests, reviewed every line, and take responsibility for the
patches.

---
Michiel van Beers (3):
      regulator: dt-bindings: Add Maxim MAX17135
      regulator: Add Maxim MAX17135 driver
      hwmon: Add Maxim MAX17135 temperature sensor driver

 .../bindings/regulator/maxim,max17135.yaml         | 155 +++++
 Documentation/hwmon/index.rst                      |   1 +
 Documentation/hwmon/max17135.rst                   |  37 ++
 MAINTAINERS                                        |  10 +
 drivers/hwmon/Kconfig                              |  11 +
 drivers/hwmon/Makefile                             |   1 +
 drivers/hwmon/max17135-hwmon.c                     | 135 +++++
 drivers/regulator/Kconfig                          |  14 +
 drivers/regulator/Makefile                         |   1 +
 drivers/regulator/max17135.c                       | 643 +++++++++++++++++++++
 include/linux/regulator/max17135.h                 |  18 +
 11 files changed, 1026 insertions(+)
---
base-commit: b042f5dd8365861242946476b0e298bb95a32927
change-id: 20261202-max17135-0e9cb4752f8f

Best regards,
--  
Michiel van Beers <michielvanbeers@gmail.com>

