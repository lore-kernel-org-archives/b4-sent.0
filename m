From: Richard Leitner <richard.leitner@linux.dev>
Subject: [PATCH v2 0/3] Add Vision Components MIPI Camera Module support
Date: Thu, 10 Dec 2026 17:15:54 +0100
Message-Id: <20261210-vc-mipi-ctrl-v2-0-3c9b6ee2c497@linux.dev>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/1WNQQ6CMBBFr0Jm7ZhSKgFX3sOwgOkgYxBICw2Gc
 HcB3bh8yfvvL+DZCXu4Rgs4DuKl7zbQpwioKbsHo9iNQSudqlwlGAhfMgjS6FpMrTGauCYyCrb
 J4LiW+cjdiy/7qXoyjXtjNxrxY+/ex1+Id++Xji//6RCjwqw0ukrzxGZZfmulm+az5QDFuq4fq
 OwoN7oAAAA=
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796919380; l=3318;
 i=richard.leitner@linux.dev; s=20250225; h=from:subject:message-id;
 bh=X7yGCSiiYgq6TaA0/GLmQnYODEdxm3UMMgPTg7ssA2Q=;
 b=ionmrOfAWGJumtWv/FG4N6umSDX2vHtia75Uz9jHzqxcxSGTe3FcapQnuQm0JCTSxnCTFR24Y
 AUCF8eSs84SCeCheNA3lu1LYOZUiXdzYVgiKEokMjY7oQd6ZtvG+lJh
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

 .../vision-components,mipi-module-controller.yaml  | 101 +++++
 .../devicetree/bindings/vendor-prefixes.yaml       |   2 +
 MAINTAINERS                                        |   8 +
 drivers/media/i2c/Kconfig                          |  14 +
 drivers/media/i2c/Makefile                         |   1 +
 drivers/media/i2c/vc-mipi.c                        | 444 +++++++++++++++++++++
 6 files changed, 570 insertions(+)
---
base-commit: 292ac9b693fa0ccb541abb54c60a8507507ce364
change-id: 20260903-vc-mipi-ctrl-6d442cefcc40

Best regards,
--  
Richard Leitner <richard.leitner@linux.dev>

