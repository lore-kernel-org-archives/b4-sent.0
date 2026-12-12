From: NanamiKite <nanami@yosoro.hk>
Subject: [PATCH v2 0/2] iio: imu: Add support for QST QMI8658C
Date: Sat, 12 Dec 2026 21:26:34 +0800
Message-Id: <20261212-qmi8658-v2-v2-0-05e7dc8d1a7d@yosoro.hk>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/x3M3QpAQBAG0FeZvmtbjGzsq8gFZjAX/nZLSt5dO
 Q9wHiSNpgmBHkS9LNm+IRBnhHHpt1mdCQKBc/YFF+zO1Wpf1e5iN4ifuPFSiozICEfUye4/a7v
 3/QBh2jhbXAAAAA==
X-Change-ID: 20261212-qmi8658-v2-bd6f296d3ddc
To: Jonathan Cameron <jic23@kernel.org>, 
 David Lechner <dlechner@baylibre.com>, 
 =?utf-8?q?Nuno_S=C3=A1?= <nuno.sa@analog.com>, 
 Andy Shevchenko <andy@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, NanamiKite <nanami@yosoro.hk>
Cc: =?utf-8?q?Uwe_Kleine-K=C3=B6nig?= <u.kleine-koenig@baylibre.com>, 
 linux-iio@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797082011; l=3009;
 i=nanami@yosoro.hk; h=from:subject:message-id;
 bh=Uzj9KPBa0wE6EBk5FruycwNmY8eFbpm3hZmfkfTHxBA=;
 b=reoARKaU5USUuVdKxIpW9+zbGV5R20KyfW07BETM971FnI4+8oNdA+QOr9SOIfEEwo2T29mM7
 s6EV93dzhChClRnTnvS2UVr/HhIIY47vS30oYYK71QCVJX1tFM/67RM
X-Developer-Key: i=nanami@yosoro.hk; a=ed25519;
 pk=547Q2jsqEWm9bjQGtAn/OBVUeMr6sXvlFoaDP8VMPnc=
X-Endpoint-Received: by B4 Relay for nanami@yosoro.hk/default with auth_id=1742
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This series adds Device Tree bindings and an I2C IIO driver for the QST
QMI8658C 6-axis IMU (3-axis accelerometer, 3-axis gyroscope, and die
temperature sensor).

None of the existing drivers under drivers/iio/imu/ or the QST
magnetometer drivers (qmc5883l, qmc6308) match this chip: the QMI8658C
uses the QST/FIS2108 register layout (WHO_AM_I 0x05 at 0x00,
CTRL1..CTRL9 at 0x02..0x0a, contiguous 16-bit output registers at
0x33..0x40, soft reset 0xb0 to 0x60, and coupled 6DOF/accel-only ODR
encodings).

This initial submission covers I2C direct-mode reads with both sensors
enabled while bound; hardware FIFO buffering and runtime PM are left for
follow-up patches. Tested on a Raspberry Pi 4B over I2C (0x6b,
REVISION_ID 0x7b).

Changes in v2:
- Drop the RFC tag and switch to b4 web relay so the series stays in a
  single thread (Jonathan, Andy).
- Explain why a dedicated driver is needed rather than extending an
  existing IMU or QST driver (Andy).
- dt-bindings: lowercase interrupt-names to int1/int2 (Krzysztof), update
  datasheet link to Rev A, and drop L: from MAINTAINERS (Jonathan).
- Expose a single shared sampling_frequency (info_mask_shared_by_all)
  updating CTRL2 and CTRL3 together to match the untagged FIFO ODR
  constraint, and inline qmi8658_update_locked() (Jonathan).
- Align 6DOF ODRs (28.025..7174.4 Hz), gyro full-scale table (max
  +/-1024 dps), VDDIO-before-VDD power-up order, POR/reset t0 delay
  (20 ms via fsleep()), and regmap access ranges (excluding reserved
  0x07) with official Datasheet Rev A.
- Add REGCACHE_MAPLE with a volatile table, clear CTRL1.SensorDisable
  before soft reset, and replace the fixed post-enable sleep in
  chip_init() with a one-shot STATUS0 readiness poll on the first raw
  read (Sashiko, hardware testing).
- Clean up IWYU headers (drop mod_devicetable.h and device.h, use
  asm/byteorder.h), use a named initializer in qmi8658_id[], use
  sign_extend32() and MILLI, downgrade unexpected WHO_AM_I to dev_info(),
  drop data->dev, move devm_add_action_or_reset() to probe(), and remove
  the extra blank line in Makefile (Jonathan, Andy, Uwe).
- Link to v1: https://lore.kernel.org/linux-iio/tencent_B56B88B0062C57D844D703DB526F00460A09@qq.com/
- Link to v1 (patches): https://lore.kernel.org/linux-iio/tencent_022CC05CE10211C280F48ABCE864A0552A06@qq.com/

---
NanamiKite (2):
      dt-bindings: iio: imu: Add QST QMI8658C
      iio: imu: Add driver for QST QMI8658C

 .../bindings/iio/imu/qstcorp,qmi8658c.yaml         |  71 +++
 MAINTAINERS                                        |   6 +
 drivers/iio/imu/Kconfig                            |  12 +
 drivers/iio/imu/Makefile                           |   1 +
 drivers/iio/imu/qmi8658.c                          | 636 +++++++++++++++++++++
 5 files changed, 726 insertions(+)
---
base-commit: 0b5bb03d26a268f2606e3f574b277a1105136328
change-id: 20261212-qmi8658-v2-bd6f296d3ddc

Best regards,
-- 
NanamiKite <nanami@yosoro.hk>

