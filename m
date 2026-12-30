From: Harpreet Saini <sainiharpreet29@yahoo.com>
Subject: [PATCH v7 0/2] input: misc: Add PixArt PAJ7620 gesture sensor
Date: Tue, 29 Dec 2026 22:26:36 -0500
Message-Id: <20261229-paj7620-v7-0-346b8d6e3b83@yahoo.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAOx5NGsC/2WNQQ6CMBBFr0JmbU2tZaquvIdhQctgh0RKWmwkh
 LsLuHT5kvffnyFRZEpwK2aIlDlx6FcwhwKcr/snCW5WBiUVnpQyYqg7g0oK2V5t2aCVWl9gtYd
 ILX/20qP6cXrbjty4zTfDcxpDnParjJv3X80opCgVOavRndHq+1T7EI4uvKBaluULzJUGjbAAA
 AA=
X-Change-ID: 20261227-paj7620-0f9b5d6b0448
To: Dmitry Torokhov <dmitry.torokhov@gmail.com>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: linux-input@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Harpreet Saini <sainiharpreet29@yahoo.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798601209; l=3403;
 i=sainiharpreet29@yahoo.com; s=20260427; h=from:subject:message-id;
 bh=7MOeJy+iow8RY6U1Hdnw4+tKG/cSrjTWJCUDQVTf5TA=;
 b=UWXGbtd1I8adiZjujNftsOKYqVq4c2mBIlH+I8yyJHW8muP+JmVno75WEImZ0SURVvWXWPQHo
 hUPNtd65nMcBom5NuJ2UKbMPpm/IX+ft/Q8CILRjGq2cPjQu/7RCaZ5
X-Developer-Key: i=sainiharpreet29@yahoo.com; a=ed25519;
 pk=xht+vKyGRLShWSTBYoH2qBaDzKUL90zr77TVwj1ra9s=
X-Endpoint-Received: by B4 Relay for sainiharpreet29@yahoo.com/20260427 with auth_id=754
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This series adds support for the PixArt PAJ7620 hand gesture sensor.
The sensor is connected via I2C and supports 9 different gestures. 
The first patch adds the DT bindings, and the second patch adds the 
driver itself.

Changes in v7:
  - Listed the 9 gesture items explicitly under linux,keycodes in
    pixart,paj7620.yaml per Krzysztof Kozlowski's review (dropped his
    Reviewed-by tag due to the binding update).
  - Protected register bank selection with mutex across IRQ and PM paths.
  - Requested IRQ with IRQF_NO_AUTOEN, validated client->irq in probe,
    and registered the input device last.
  - Switched PM ops to DEFINE_RUNTIME_DEV_PM_OPS() with pm_ptr().
  - Cleared stale latched gesture flags during initialization and
    checked for malformed linux,keycodes properties.

Changes in v6:
  - Rebased onto current tree (no functional changes since v5).
  - Resending as v5 went unreviewed.
  - Link to v6: https://lore.kernel.org/all/20261227-paj7620-v6-0-d1b08137fcf7@yahoo.com/

Changes in v5:
  - Added this missing cover letter.
  - Linked to previous v4 discussion.
  - No functional changes since v4.
  - Link to v5: https://lore.kernel.org/all/20260427-paj7620-v5-v5-0-6f9bbe7b4ce3@yahoo.com/

Changes in v4:
  - In pixart,paj7620.yaml dt-binding file added allOf: with $ref and 
    unevaluatedProperties
  - No changes in other files
  - Link to v4: https://lore.kernel.org/all/20260421041505.4548-2-sainiharpreet29@yahoo.com

Changes in v3:
  - Moved sensor power-up and paj7620_init() to input open/close callbacks
  - Implemented dynamic keymap support via 'linux,keycodes' DT property
  and enabled userspace adjustment via EVIOCSKEYCODE.
  - Updated YAML bindings to include mandatory vdd, vbus, and vled
  supplies.
  - Added gpio-controller properties to YAML for hardware completeness.
  - Link to v3: https://lore.kernel.org/all/20260418062241.104697-1-sainiharpreet29@yahoo.com

Changes in v2:
  - Moved driver from drivers/iio/light to drivers/input/misc
  - Updated DT bindings to include mandatory vdd, vbus, and vled supplies
  - Added Runtime PM support with autosuspend logic
  - Combined bindings and driver into a single series
  - Link to v2: https://lore.kernel.org/all/20260417052527.62535-1-sainiharpreet29@yahoo.com

Changes in v1:
  - Initial patch for dt-binding and driver was added to iio/light
    subsystem.
  - Link to v1: https://lore.kernel.org/all/20260413000308.7618-1-sainiharpreet29@yahoo.com 

Testing:
  - Hardware: Raspberry Pi 3
  - Method: Verified all hand gestures using 'evtest' to confirm correct
    input event reporting.

Signed-off-by: Harpreet Saini <sainiharpreet29@yahoo.com>
---
Harpreet Saini (2):
      dt-bindings: input: Add PixArt PAJ7620 gesture sensor
      input: misc: Add PixArt PAJ7620 gesture sensor driver

 .../devicetree/bindings/input/pixart,paj7620.yaml  |  92 ++++++
 .../devicetree/bindings/vendor-prefixes.yaml       |   2 +
 drivers/input/misc/Kconfig                         |  12 +
 drivers/input/misc/Makefile                        |   1 +
 drivers/input/misc/paj7620.c                       | 333 +++++++++++++++++++++
 5 files changed, 440 insertions(+)
---
base-commit: 716b3916fdf42dc02869e209074e437d05ff2a00
change-id: 20261227-paj7620-0f9b5d6b0448

Best regards,
--  
Harpreet Saini <sainiharpreet29@yahoo.com>

