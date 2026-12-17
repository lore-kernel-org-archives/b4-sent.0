From: Richard Leitner <richard.leitner@linux.dev>
Subject: [PATCH v3 0/3] Add Vision Components MIPI Camera Module support
Date: Thu, 17 Dec 2026 13:20:51 +0100
Message-Id: <20261217-vc-mipi-ctrl-v3-0-f3ae3b8cf5ff@linux.dev>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/12NwQ6CMBAFf4X0bE1baqWe/A/jAZZF1iiQFhoM4
 d8taIx6nOTNvIl5dISeHZKJOQzkqW0ipJuEQZ03F+RURmZKKCOsSHkAfqeOOPTuxk2ptQKsALR
 gUekcVjSuudP5xX4orgj90lgWNfm+dY/1L8hl907L3W86SC54lmtVGJuWWWaPN2qGcVtiYEs6q
 I8slRR/sopyCrYwiAq03X/L8zw/AYIEQUD3AAAA
X-Change-ID: 20260903-vc-mipi-ctrl-6d442cefcc40
To: Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Mauro Carvalho Chehab <mchehab@kernel.org>, 
 Laurent Pinchart <laurent.pinchart@ideasonboard.com>
Cc: Richard Leitner <richard.leitner@linux.dev>, 
 Alexander Stein <alexander.stein@ew.tq-group.com>, 
 Gyula Kelemen <gyula.kelemen@advasolutions.com>, 
 Sakari Ailus <sakari.ailus@linux.intel.com>, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-media@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797510062; l=3968;
 i=richard.leitner@linux.dev; s=20250225; h=from:subject:message-id;
 bh=mUXX960Pz2yaH61CioVz9H4aabPd1jV+Lon3zMn6pRc=;
 b=iDlX0PMPj1zpRWq13nMAs+RCoTQtwtybxm+TNL9hKgFvfuN+cLUL+MUvBXw/IP140lQQnP204
 83F1svWQkXWCrtTsvIlCFezFe0QzNokRo1J2LRvZTZRxZg/1I2nOwwh
X-Developer-Key: i=richard.leitner@linux.dev; a=ed25519;
 pk=8hZNyyyQFqZ5ruVJsSGBSPIrmJpfDm5HwHU4QVOP1Pk=
X-Endpoint-Received: by B4 Relay for richard.leitner@linux.dev/20250225 with auth_id=350
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This series adds support for Vision Components MIPI camera modules by
adding a device driver for the controller chip found on those modules.

The controller is an I2C-accessible FPGA that provides three main
functions for the attached image sensor:

 - power sequencing and control of the module supply
 - a fixed clock output used as the sensor input clock
 - routing of I2C traffic between the host and the sensor

The initial version of this driver was written by Laurent Pinchart and
is available at: gitlab.com/ideasonboard/nxp/linux.git in the
v7.0/sensors/vcmipi branch. Therefore I've added Laurent and me as a
maintainer for this driver and left Laurent as MODULE_AUTHOR. If that's
incorrect or not desired, please feel free to reach out! Thanks

This series was tested using ov9282 camera modules from Vision
Components. Those were flashed with different FPGA firmware versions and
connected to an i.MX8MP SoC.

Any feedback is warmly welcome.

Thanks!

Link: https://lore.kernel.org/all/20260728092856.GB1494774@killaraus.ideasonboard.com/
Link: https://gitlab.com/ideasonboard/nxp/linux/-/commits/v7.0/sensors/vcmipi
Signed-off-by: Richard Leitner <richard.leitner@linux.dev>
---
Changes in v3:
- bindings: fix strict dt-check-style findings and example clock rate
- vc-mipi.c: fix missing rollback on vc_mipi_regulator_enable() errors
- vc-mipi.c: remove unneeded flash disable from vc_mipi_regulator_disable()
- vc-mipi.c: take i2c parent functionality into account for i2c tunnel
- vc-mipi.c: inherit the parents i2c quirks and apply max_read_len on top
- vc-mipi.c: verify dts and i2c xfer against sensor i2c address from the ROM
- vc-mipi.c: set vc-mipi-ctrl i2c parent to parent bus
- Thanks to Alexander for the feedback!
- Link to v2: https://patch.msgid.link/20261210-vc-mipi-ctrl-v2-0-3c9b6ee2c497@linux.dev

Changes in v2:
- vendor-prefixes: Fix alphabetical order
- bindings: Rename downstream I2C node to i2c-tunnel and fix its bindings
- bindings: Improve the description
- vc-mipi.c: Simplify i2c-tunnel of child node parsing
- vc-mipi.c: Change clk setup to devm_ helpers
- vc-mipi.c: Let the regulator core switch vcc & get rid of runtime_pm
- vc-mipi.c: Remove unneeded external flash trigger disable in vc_mipi_regulator_disable
- vc-mipi.c: Fix device node handling of i2c-tunnel
- vc-mipi.c: Use devm_kasprintf() instead of fixed-len array for clk name
- Thanks to Krzysztof, Laurent and Gyula for their feedback.
- Link to v1: https://patch.msgid.link/20260915-vc-mipi-ctrl-v1-0-8a42b693d889@linux.dev

To: Rob Herring <robh@kernel.org>
To: Krzysztof Kozlowski <krzk+dt@kernel.org>
To: Conor Dooley <conor+dt@kernel.org>
To: Mauro Carvalho Chehab <mchehab@kernel.org>
To: Laurent Pinchart <laurent.pinchart@ideasonboard.com>
To: Richard Leitner <richard.leitner@linux.dev>
Cc: Alexander Stein <alexander.stein@ew.tq-group.com>
Cc: Gyula Kelemen <gyula.kelemen@advasolutions.com>
Cc: Sakari Ailus <sakari.ailus@linux.intel.com>
Cc: devicetree@vger.kernel.org
Cc: linux-kernel@vger.kernel.org
Cc: linux-media@vger.kernel.org

---
Richard Leitner (3):
      dt-bindings: vendor-prefixes: add Vision Components GmbH
      dt-bindings: media: i2c: Add vision-components,mipi-module-controller
      media: i2c: vc-mipi: add Vision Components MIPI Module Controller

 .../vision-components,mipi-module-controller.yaml  | 100 +++++
 .../devicetree/bindings/vendor-prefixes.yaml       |   2 +
 MAINTAINERS                                        |   8 +
 drivers/media/i2c/Kconfig                          |  14 +
 drivers/media/i2c/Makefile                         |   1 +
 drivers/media/i2c/vc-mipi.c                        | 486 +++++++++++++++++++++
 6 files changed, 611 insertions(+)
---
base-commit: 292ac9b693fa0ccb541abb54c60a8507507ce364
change-id: 20260903-vc-mipi-ctrl-6d442cefcc40

Best regards,
--  
Richard Leitner <richard.leitner@linux.dev>

