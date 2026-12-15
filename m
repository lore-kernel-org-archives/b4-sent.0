From: Haipeng Lin <jimmie.lin@gmail.com>
Subject: [PATCH v2 0/2] iio: accel: Add Bosch BMA530 and BMA580 support
Date: Mon, 14 Dec 2026 19:15:49 -0500
Message-Id: <20261214-b4-bma530-v2-0-b309a8948973@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/02Nyw6CMBBFf4V0bbUvHrryPwyLaRnKJEJNS4iG8
 O8W4sLlSe49Z2UJI2Fit2JlERdKFKYM6lQwN8DkkVOXmSmhKqlEw63hdoRSCw5O1aYroSlFw/L
 +FbGn9+F6tJktJOQ2wuSG3UAULnPwEf0+HijNIX6O7iL3yy8h9V9ikVxw07va6OqqHfZ3PwI9z
 y6MrN227QuhU+69vwAAAA==
X-Change-ID: 20261208-b4-bma530-ac274d5a8508
To: Jonathan Cameron <jic23@kernel.org>, 
 David Lechner <dlechner@baylibre.com>, 
 =?utf-8?q?Nuno_S=C3=A1?= <nuno.sa@analog.com>, 
 Andy Shevchenko <andy@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: linux-iio@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Haipeng Lin <jimmie.lin@gmail.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797293771; l=2557;
 i=jimmie.lin@gmail.com; s=20261011; h=from:subject:message-id;
 bh=oBqUPgNDqodlKB8pywS/ELubl60Naa/BqzsY9cJe1zs=;
 b=i4mKLBY+Q9ef98XSQAUnuvQyYbe9g+367iVHnXU5RO5TFGW2mQvwyx4zqbz20uTHw9cQU92hr
 xy1+09hcQ/TCdgM64CBovIrOv0tJyvl9L9Cit2Plc2/Hig44Fe+JOYJ
X-Developer-Key: i=jimmie.lin@gmail.com; a=ed25519;
 pk=3KDRF1RQ/9A7ZUVTdRVEZnVrGltdmq1bRocsOYeXezI=
X-Endpoint-Received: by B4 Relay for jimmie.lin@gmail.com/20261011 with auth_id=1164
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add a devicetree binding and an I2C IIO driver for Bosch BMA530/BMA580
accelerometer. The driver currently supports acceleration, temperature,
a mount matrix, and selectable range and output data rate via direct
reads.

I considered implementing BMA5 in one of the other existing drivers but
none of them seemed a good fit. BMA400 samples are 12-bit and the data
and configuration registers differ (BMA5 samples are 16-bit).
BMA5 also suspends through a separate command register.

BMA088's accelerometer is closest but the data, configuration, and
power registers are also at different addresses (0x12, 0x40, 0x7c/0x7d).

Folding BMA5 into one of the existing drivers would need separate read,
configuration, and power paths, which wouldn't share much with the
existing code.

Feature tested on a Motorola Moto Pad 2026 (XT2575) with BMA530 via
iio-sensor-proxy and screen rotation.

LLM was used to draft the initial version of the driver which was later
cross-checked against datasheets, and for testing on-device.

---
Changes in v2:
- Split MAINTAINERS entry to correct commits (Siratul)
- Require vdd-supply in dt binding (Siratul)
- Remove 0xc0 which was only present on the Moto Pad (2026) for
  an unknown reason. It is no longer required because chip_id read
  is now a dev_info() instead of dev_err_probe() so the probe fails
  gracefully. (Siratul)
- Annotated magic sleep numbers based on datasheet; adds
  Datasheet: tag into driver file. (Siratul)
- Placed mutexes in more sensible locations, extract to helpers
  to avoid deep indentation. (Siratul)
- Handle resuming by restoring configuration (Sashiko)
- Assorted style fixes (IWYU, reverse xmas, etc.) (Siratul, Sashiko)
- Revised cover letter and commit messages. (Andy, Siratul)
- Link to v1: https://lore.kernel.org/r/20261213-b4-bma530-v1-0-4fc743693cef@gmail.com

---
Haipeng Lin (2):
      dt-bindings: iio: accel: add the Bosch BMA530 and BMA580
      iio: accel: add a driver for the Bosch BMA530 and BMA580

 .../bindings/iio/accel/bosch,bma530.yaml           |  66 +++
 MAINTAINERS                                        |   7 +
 drivers/iio/accel/Kconfig                          |  11 +
 drivers/iio/accel/Makefile                         |   1 +
 drivers/iio/accel/bma530.c                         | 589 +++++++++++++++++++++
 5 files changed, 674 insertions(+)
---
base-commit: 3d5fc6629ce1a906615410a86a5410d2722693ec
change-id: 20261208-b4-bma530-ac274d5a8508

Best regards,
-- 
Haipeng Lin <jimmie.lin@gmail.com>

