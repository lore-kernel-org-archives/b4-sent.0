From: Michiel van Beers <michielvanbeers@gmail.com>
Subject: [PATCH v2 0/3] regulator: Add Maxim MAX17135 E-paper PMIC driver
Date: Wed, 09 Dec 2026 17:36:31 +0100
Message-Id: <20261209-max17135-v2-0-83c7d4e04dba@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAJCDGWsC/22NQQ6CMBREr0L+2pq2WqqsvIdh0ZZf+EbAtNhgC
 He34NbNJC95M7NAxEAYoSoWCJgo0jhkkIcCXGeGFhk1mUFyWYocrDez0OKkGMers2etpL94yPo
 roKd5n7rXP45v+0A3bf3N6ChOY/jsX0ls3p/ZJBhnFg2WVvNGaXVre0PPoxt7qNd1/QIGTl29s
 gAAAA==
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796834268; l=3495;
 i=michielvanbeers@gmail.com; s=20261107; h=from:subject:message-id;
 bh=aJ0VQTa4b53Ge/CobgdDum7ZtPMSRiV0ZbnSnVfweVE=;
 b=At71ArcjSY9L7381NCMoEFefTJzqYmFFIGJJWtDrkcAq9yFfYtB/OWRX8JCGTc4w8KYGCHv34
 zsP8Y6NZLQnCxwu4Fa7SP5xH1xydYiTnkbAHqy+TtLUD40cbHnRk4hm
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
  With the v2 change: two more display updates, one of them after a
  suspend to idle and resume, drew correctly, and VCOM kept its value.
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
Changes in v2:
- Patch 2: a voltage that the regulator core applies at registration no
  longer counts as a chosen VCOM. The core does this when the chip's
  value is outside a devicetree range. Whether the chip is calibrated is
  now read once, before the regulator is registered. Reported by
  sashiko-bot.
- Patch 2: always restore DVR on resume.
- Patch 1: collected Reviewed-by from Rob Herring.
- Patch 3: collected Acked-by from Guenter Roeck.
- Link to v1: https://patch.msgid.link/20261202-max17135-v1-0-beae6b70d575@gmail.com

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
 drivers/regulator/max17135.c                       | 646 +++++++++++++++++++++
 include/linux/regulator/max17135.h                 |  18 +
 11 files changed, 1029 insertions(+)
---
base-commit: b19c571ddc0aa041ffc10e6f655e12c82fe3aff3
change-id: 20261202-max17135-0e9cb4752f8f

Best regards,
--  
Michiel van Beers <michielvanbeers@gmail.com>

