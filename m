From: Albert Wong <nanami@yosoro.hk>
Subject: [PATCH v4 0/2] iio: imu: Add support for QST QMI8658C
Date: Wed, 23 Dec 2026 18:28:14 +0800
Message-Id: <20261223-qmi8658-v2-v4-0-906a33f141f3@yosoro.hk>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/23MTQrCMBBA4auEWXcknZr0Z+U9xEXMpDaIjSYSL
 KV3l3ZVwe2D982QXPQuQSdmiC775MMInTgWAuxgxptDz9AJIEm6pJLw9fCNVg1mwivrnlrNFbO
 FQsAzut5/Nux8KQQMPr1DnDY701r/MplQolSuZttwaWo+TSGFGA7DHVYmV/u1+VkrlNj2RllVS
 6uM3a/LsnwBA5GWPd8AAAA=
X-Change-ID: 20261212-qmi8658-v2-bd6f296d3ddc
To: Jonathan Cameron <jic23@kernel.org>, 
 David Lechner <dlechner@baylibre.com>, 
 =?utf-8?q?Nuno_S=C3=A1?= <nuno.sa@analog.com>, 
 Andy Shevchenko <andy@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: Siratul Islam <siratul.islam@linux.dev>, 
 =?utf-8?q?Uwe_Kleine-K=C3=B6nig?= <u.kleine-koenig@baylibre.com>, 
 linux-iio@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Albert Wong <nanami@yosoro.hk>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798021697; l=5455;
 i=nanami@yosoro.hk; h=from:subject:message-id;
 bh=+u10+VFzEkFjRXhasi6/Kn/Badjndk9uxpv2MH2Z0q8=;
 b=ojwF3A20a8KwWVJj15SVzg9sT0W+3K63uvri1bAqmpid7M4Bw7+lFZOSfjb/S8rndIQBHoOpK
 IKXzLbMNA9+D+p7doRaASvrt4NOgt+BbMjK7qdN11cUYVZ0oaGu5pdM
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

As an initial driver policy to keep the shared 6DOF ODR table, both
accelerometer and gyroscope remain enabled while the device is bound and
are read via I2C direct-mode transfers; hardware FIFO buffering and
runtime PM are left for follow-up patches. Tested on a Raspberry Pi 4B
over I2C (0x6b, REVISION_ID 0x7b).

Changes in v4:
- Update author, maintainer, and Signed-off-by name to Albert Wong.
- Split qmi8658c_power_down() into two devm actions
  (qmi8658c_disable_osc() after clearing CTRL1.SensorDisable and
  qmi8658c_disable_sensors() after enabling CTRL7) so mid-init failures
  return the chip to Power-Down.
- Drop redundant <linux/bits.h>, reformat QMI8658C_STATUS0_DATA_READY,
  introduce a local mask variable in the STATUS0 poll, and add a summary
  comment explaining why regmap caching is omitted.
- Link to v3: https://lore.kernel.org/r/20261218-qmi8658-v2-v3-0-9fa5c570c5ac@yosoro.hk

Changes in v3:
- Rename the driver file, Kconfig symbol, symbols, and
  i2c_driver.driver.name to qmi8658c to match the first supported part
  (Siratul).
- Drop REGCACHE_MAPLE and volatile_table/regcache_drop_region() since
  regcache_sync() is not used in this initial driver, and the driver
  already tracks active FS/ODR indices in struct qmi8658c_data (Siratul).
- Add a precious_table for QMI8658C_REG_STATUS0 so regmap debugfs dumps
  cannot clear readiness bits observed to clear on read, and tighten
  rd_ranges/wr_ranges (and register defines) to the registers actually
  used (Jonathan, Sashiko).
- Accumulate STATUS0 bits (seen |= status) in a single
  regmap_read_poll_timeout() loop so bits cleared on read are not lost if
  ADA and GDA assert across different poll iterations (Sashiko).
- Write CTRL2 and CTRL3 individually via regmap_write() in
  qmi8658c_set_samp_freq() instead of regmap_bulk_write(), as Datasheet
  Rev A Section 16.1 forbids burst writes to configuration registers.
- Document why accelerometer and gyroscope ODRs stay synchronized
  (Jonathan).
- Use regmap_update_bits_check() when clearing CTRL1.SensorDisable before
  soft reset and wait 20 ms (t0 max 15 ms, Section 7.3) when exiting
  Power-Down, avoiding any extra delay on cold boot.
- Clean up register macro indentation/grouping, unify
  QMI8658C_RESET_DELAY_US, document CTRL7 power-down writes, reorder
  immutable orientation above mutex in struct qmi8658c_data, fix reverse
  Xmas tree ordering and 80-column formatting, move the dedicated-driver
  rationale to the cover letter, and switch Link: to Datasheet:
  (Jonathan, Siratul).
- Link to v2: https://lore.kernel.org/r/20261212-qmi8658-v2-v2-0-05e7dc8d1a7d@yosoro.hk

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
Albert Wong (2):
      dt-bindings: iio: imu: Add QST QMI8658C
      iio: imu: Add driver for QST QMI8658C

 .../bindings/iio/imu/qstcorp,qmi8658c.yaml         |  71 +++
 MAINTAINERS                                        |   6 +
 drivers/iio/imu/Kconfig                            |  12 +
 drivers/iio/imu/Makefile                           |   1 +
 drivers/iio/imu/qmi8658c.c                         | 664 +++++++++++++++++++++
 5 files changed, 754 insertions(+)
---
base-commit: 0b5bb03d26a268f2606e3f574b277a1105136328
change-id: 20261212-qmi8658-v2-bd6f296d3ddc

Best regards,
-- 
Albert Wong <nanami@yosoro.hk>

