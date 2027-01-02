From: Liu Yufei <lyf98405@gmail.com>
Subject: [PATCH 0/4] ARM: hisi: Add initial HiSilicon Hi3516CV610 SoC and
 CRG support
Date: Sat, 02 Jan 2027 10:06:31 +0800
Message-Id: <20270102-b4-hi3516cv610-soc-v1-0-266fddf12163@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAKdbOGsC/yWMQQ7CIBBFr9LM2kmAWpp4FeMChlHGBTVMbUya3
 l3Q5fv57+2gXIUVLsMOlTdRWUoDexqAcigPRkmNwRk3G2scxjNmGSfrafPWoC6EY7Ihkp9Smj0
 08VX5Lp9f9Hr7s77jk2ntpf6IQRljDYVyn9KqcBxfixbsW4wAAAA=
X-Change-ID: 20270102-b4-hi3516cv610-soc-3d1abc65dd76
To: Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Wei Xu <xuwei5@hisilicon.com>, 
 Stephen Boyd <sboyd@kernel.org>, Brian Masney <bmasney+clk@redhat.com>, 
 Jerome Brunet <jbrunet+clk@baylibre.com>, 
 Philipp Zabel <p.zabel@pengutronix.de>
Cc: devicetree@vger.kernel.org, linux-kernel@vger.kernel.org, 
 linux-clk@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 Liu Yufei <lyf98405@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798855591; l=3159;
 i=lyf98405@gmail.com; s=20261028; h=from:subject:message-id;
 bh=w/CvyHtlMibMSggZbNkspq9n9hXfUiIPMBwb46cpcdw=;
 b=GuwShIjPpq48AjHQtnUkHqNqTIWcnFtLSGrNqHbmaVpDKCnBjJQ/2IOkE7o/MIIpxUjTLGBv8
 HLpNvMrKWyPDazTwqQ5SmPPrOxMb5GG8Ugc8CxtZBjhLuYgk4O7H8VG
X-Developer-Key: i=lyf98405@gmail.com; a=ed25519;
 pk=lc+pS6pGKgsSIrWd9Plh5gs4dnZRQT6qkyv+hvAy7hs=
X-Endpoint-Received: by B4 Relay for lyf98405@gmail.com/20261028 with auth_id=1873
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This series adds initial minimal support for the HiSilicon Hi3516CV610
SoC (dual-core ARMv7 Cortex-A7) and its DEMB evaluation board, together
with the Clock and Reset Generator (CRG) bindings and driver:

  1. Document the Hi3516CV610 SoC and DEMB board compatibles.
  2. Add Devicetree binding schema and clock/reset ID header for the
     Hi3516CV610 CRG.
  3. Add the Hi3516CV610 CRG clock and reset controller driver.
  4. Add minimal SoC (.dtsi) and DEMB board (.dts) Devicetree files
     enabling CPU0, GIC, ARM architected timer, CRG, pinmux, and PL011
     UART0 console.

Only CPU0 is enabled in this initial series; SMP bring-up for CPU1
requires dedicated smp_ops (since the SoC does not use PSCI) and will be
added in a follow-up series.

Patches 2 and 3 supersede the earlier standalone clock v2 series [1] and
are now submitted together with the minimal SoC/board Devicetree as
requested during the Hi3516CV610 I2C review, so that the SoC DTS and
clock bindings/driver can be reviewed together and the clock binding
header can be shared across trees via an immutable tag if needed.

Changes to the clock patches since standalone clk v2 [1]:
- dt-bindings: drop the osc24m fixed-clock provider node and redundant
  soc wrapper from the example (Conor Dooley, sashiko-bot).
- dt-bindings: order #clock-cells before clocks in properties, required,
  and example for dt-check-style --mode=strict.
- clk driver: no code changes since clk v2.

Tested on a HiSilicon Hi3516CV610 DEMB board booting Linux 7.3 via
vendor U-Boot FIT image + BusyBox initramfs:
- Boots cleanly to PL011 UART0 console (ttyAMA0) on Generic DT machine.
- Verified CRG clock tree in /sys/kernel/debug/clk/clk_summary,
  pinctrl-single probe, GIC/arch_timer/UART interrupts.
- Verified dt_binding_check, dtbs_check, and W=1 dtb build with zero
  warnings.

Public TRM (SoC User Guide, currently in Chinese):
https://gitcode.com/HiSpark/Hi3516CV610/tree/main/docs/zh-CN/overall-architecture

[1] https://lore.kernel.org/all/20261217-b4-hi3516cv610-clk-v2-0-f51053c3d8b1@gmail.com/

---
Liu Yufei (4):
      dt-bindings: arm: hisilicon: Document Hi3516CV610 SoC and DEMB board
      dt-bindings: clock: hisilicon: Add Hi3516CV610 CRG
      clk: hisilicon: Add Hi3516CV610 CRG driver
      ARM: dts: hisilicon: Add Hi3516CV610 SoC and DEMB board

 .../bindings/arm/hisilicon/hisilicon.yaml          |   5 +
 .../clock/hisilicon,hi3516cv610-clock.yaml         |  54 +++
 arch/arm/boot/dts/hisilicon/Makefile               |   1 +
 arch/arm/boot/dts/hisilicon/hi3516cv610-demb.dts   |  30 ++
 arch/arm/boot/dts/hisilicon/hi3516cv610.dtsi       |  90 ++++
 drivers/clk/hisilicon/Kconfig                      |  12 +
 drivers/clk/hisilicon/Makefile                     |   1 +
 drivers/clk/hisilicon/clk-hi3516cv610.c            | 458 +++++++++++++++++++++
 include/dt-bindings/clock/hi3516cv610-clock.h      |  84 ++++
 9 files changed, 735 insertions(+)
---
base-commit: c03c1a14507dfaf8b856c2608f9ac216021fc222
change-id: 20270102-b4-hi3516cv610-soc-3d1abc65dd76

Best regards,
--  
Liu Yufei <lyf98405@gmail.com>

