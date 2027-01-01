From: Albert Wong <nanami@yosoro.hk>
Subject: [PATCH 0/3] iio: adc: Add Canaan Kendryte K230 SAR ADC driver
Date: Fri, 01 Jan 2027 18:14:22 +0800
Message-Id: <20270101-k230-adc-v1-v1-0-44bda47fdd35@yosoro.hk>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/x3MUQqDMAwG4KuE/9lAUtFhrzJ8KDXVMNDRggji3
 Qf7DvDdaFbdGiLdqHZ682NHJO0IeUv7auwLIiFIeImK8if0wmnJfCpPYygly6BlSOgI32rFr//
 2np/nB9ykjHhdAAAA
X-Change-ID: 20270101-k230-adc-v1-962ffc051f5a
To: Albert Wong <nanami@yosoro.hk>, Jonathan Cameron <jic23@kernel.org>, 
 David Lechner <dlechner@baylibre.com>, 
 =?utf-8?q?Nuno_S=C3=A1?= <nuno.sa@analog.com>, 
 Andy Shevchenko <andy@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Philipp Zabel <p.zabel@pengutronix.de>, 
 Conor Dooley <conor@kernel.org>, Paul Walmsley <pjw@kernel.org>, 
 Palmer Dabbelt <palmer@dabbelt.com>, Albert Ou <aou@eecs.berkeley.edu>, 
 Alexandre Ghiti <alex@ghiti.fr>
Cc: linux-iio@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-riscv@lists.infradead.org
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798798472; l=2643;
 i=nanami@yosoro.hk; h=from:subject:message-id;
 bh=ckiH5wKL4VGxr5/sEqkp1PahWmfCMFZ45StfXl+US10=;
 b=xk0ak4oN0MjBHQvxtDQuGSodS9p0mF2we/XkxVBLSYlTLcxeeXwagl2oPHhW8MQFjDe34reGT
 efyFFkY4y+KCRBINbsk2PUpQR2AlGrkbtBrFX1+el6AezXgDU5y6SUU
X-Developer-Key: i=nanami@yosoro.hk; a=ed25519;
 pk=547Q2jsqEWm9bjQGtAn/OBVUeMr6sXvlFoaDP8VMPnc=
X-Endpoint-Received: by B4 Relay for nanami@yosoro.hk/default with auth_id=1742
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This series adds the Device Tree binding, IIO driver, and SoC DT node
for the 6-channel 12-bit low-speed SAR ADC (LSADC) in the Canaan
Kendryte K230 SoC.

Mainline has no Canaan/Kendryte IIO ADC driver, and the K230 LSADC is a
Canaan in-house IP block with its own register layout and calibration
sequence, so it is added as a standalone driver. This v1 intentionally
supports single-shot direct mode only (raw and scale from avdd-supply);
continuous/DMA modes, threshold interrupts, and runtime PM are left for
follow-up work.

Two observed hardware behaviors differ from TRM V0.3.1:
- TRIM_REG.OSCAL_DONE (BIT(24)) was not observed to assert on tested
  hardware (consistent with vendor SDK and RT-Smart drivers), so probe
  waits the documented 2064-cycle calibration window (+ 100 us margin)
  via fsleep() before clearing OSCAL_EN.
- CFG_REG status flags (OUTEN, EOC, BUSY) are latched read-to-clear and
  not cleared by writes; the driver flushes stale flags with a dummy
  read before asserting SOC and polls OUTEN alone.

Tested on a 01Studio CanMV-K230 board (AVDD1P8_ADC wired to VDD_1V8)
using an out-of-tree board DTS; mainline k230-canmv.dts is left
untouched as that board was not available for testing. Verified probe
with clk-k230 (16 MHz adc / 100 MHz apb), reset-k230, and 1.8 V
avdd-supply, rmmod/insmod reload, 60 alternating reads across all
6 channels without errors, in_voltage_scale = 0.439453125 mV, and raw
readings at GND (0) and 3.3 V via a 1:2 board divider (3768..3774,
~1.65 V nominal at the chip pin).

All referenced clock and reset IDs in canaan,k230-clk.h and
canaan,k230-rst.h are already upstream, so there are no cross-tree
build dependencies. Checked on this base with checkpatch.pl --strict,
dt_binding_check, CHECK_DTBS on canaan/k230-canmv.dtb, and ARCH=riscv
W=1 C=1.

---
Albert Wong (3):
      dt-bindings: iio: adc: Add Canaan Kendryte K230 SAR ADC
      iio: adc: canaan-k230: Add Canaan Kendryte K230 SAR ADC driver
      riscv: dts: canaan: k230: Add SAR ADC node

 .../bindings/iio/adc/canaan,k230-adc.yaml          |  84 ++++++
 MAINTAINERS                                        |   7 +
 arch/riscv/boot/dts/canaan/k230.dtsi               |  14 +
 drivers/iio/adc/Kconfig                            |  13 +
 drivers/iio/adc/Makefile                           |   1 +
 drivers/iio/adc/canaan-k230-adc.c                  | 311 +++++++++++++++++++++
 6 files changed, 430 insertions(+)
---
base-commit: 7fb701e686ca2395cb196a473617499557d0e56c
change-id: 20270101-k230-adc-v1-962ffc051f5a

Best regards,
-- 
Albert Wong <nanami@yosoro.hk>

