From: Han Gao <gaohan@iscas.ac.cn>
Subject: [PATCH v2 00/17] riscv: add initial support for the Allwinner V861
 and Avaota F2
Date: Tue, 08 Dec 2026 00:09:39 +0800
Message-Id: <20261208-v861-v2-0-5f227d05c20a@iscas.ac.cn>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/13OTW7DIBAF4KtYrEvEYAO2VVW9R5UFP0NDVdspE
 NQqyt2Lzabq8klvvnl3kjAGTGTu7iRiCSlsaw38qSP2otd3pMHVTDjjEgAGWkYJlIFXth/95Bi
 SWr1G9OH7YN7OLaeb+UCb99u9cQkpb/Hn+FNg7/0jS1UpGgVoe0TB+9eQrE4nbU92JedHUyN+3
 erG3F6RBVPSx8a5e24el827htXm+EkLr66BUQkt9WTM+Nd92acZnZDabVlCnjuP0vvRCSeVsAz
 U1JvJMwEOJBPCuUFrJfgw1EWPXzGlxgA9AQAA
X-Change-ID: 20261114-v861-01f7c38f9d0e
To: Paul Walmsley <pjw@kernel.org>, Palmer Dabbelt <palmer@dabbelt.com>, 
 Albert Ou <aou@eecs.berkeley.edu>, Alexandre Ghiti <alex@ghiti.fr>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Guo Ren <guoren@kernel.org>, 
 Thomas Gleixner <tglx@kernel.org>, Radu Rendec <radu@rendec.net>, 
 Samuel Holland <samuel.holland@sifive.com>, 
 Daniel Lezcano <daniel.lezcano@kernel.org>, 
 Inochi Amaoto <inochiama@outlook.com>, Stephen Boyd <sboyd@kernel.org>, 
 Brian Masney <bmasney+clk@redhat.com>, 
 Jerome Brunet <jbrunet+clk@baylibre.com>, Chen-Yu Tsai <wens@kernel.org>, 
 Jernej Skrabec <jernej.skrabec@gmail.com>, 
 Samuel Holland <samuel@sholland.org>, 
 Philipp Zabel <p.zabel@pengutronix.de>, Han Gao <gaohan@iscas.ac.cn>, 
 Alexandre Belloni <alexandre.belloni@bootlin.com>, 
 Maxime Ripard <mripard@kernel.org>
Cc: linux-riscv@lists.infradead.org, linux-kernel@vger.kernel.org, 
 Paul Walmsley <paul.walmsley@sifive.com>, 
 Palmer Dabbelt <palmer@sifive.com>, Conor Dooley <conor@kernel.org>, 
 devicetree@vger.kernel.org, linux-csky@vger.kernel.org, 
 linux-clk@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-sunxi@lists.linux.dev, linux-rtc@vger.kernel.org, 
 Icenowy Zheng <uwu@icenowy.me>, Han Gao <rabenda.cn@gmail.com>, 
 Conor Dooley <conor.dooley@microchip.com>, 
 Krzysztof Kozlowski <krzysztof.kozlowski@oss.qualcomm.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796659831; l=4776;
 i=gaohan@iscas.ac.cn; s=20261021; h=from:subject:message-id;
 bh=hmnoz6YmS1cA3WK3J1IyPqWSJxVyG9nsewc6nvxpFUY=;
 b=TtGVX8MFBEGqdS8nutlu3niUhlC309otlaJX36TNhs59xTqNdBgy4Hh5b7AS5w0B2DY1qsFm7
 J/Zw/si6EzCBy2tQtiU+7UA2d0V7Uy/z3JB1OinjRXOaYpoixfmnn0Y
X-Developer-Key: i=gaohan@iscas.ac.cn; a=ed25519;
 pk=J8WHEK3filS86QaCaIHDGafqhxKyQ4K7+vFgRirTIiY=
X-Endpoint-Received: by B4 Relay for gaohan@iscas.ac.cn/20261021 with auth_id=1262
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The Allwinner V861 is a camera SoC with two XuanTie C907 harts. This
series adds the clock controllers, the RTC clocks and the device trees
needed to boot the YuzukiHD Avaota F2 board to a serial console. The
pin controller patches are applied to the pinctrl tree.

The vendor BSP code used as reference:
https://github.com/RevySR/linux/commit/bb06380bc2e5a02049cd01e0b10cb3c3c694b750

Tested on the Avaota F2.

---
Changes in v2:
- Make the ARCH_SUNXI help text generic (Guo Ren, Conor)
- Name the new PLIC compatible and the fallback that OpenSBI uses in the
  commit message (Guo Ren)
- Describe the CLINT as ACLINT MSWI, MTIMER and SSWI devices, as on the
  SG2044. Linux then uses the SSWI for IPIs. This replaces the CLINT
  binding patch
- Drop the tags of the CLINT binding patch and the Reviewed-by of the SoC
  dtsi
- CCU binding: put compatible and reg first, describe the shared clocks
  at the top level (Conor)
- New patch: set the update bit in ccu_mp_set_rate(), which the DRAM
  clock needs (Sashiko)
- Move the pin controller patches to a separate series (Linus Walleij)
- Extend the sunXi MAINTAINERS entry instead of adding a V861 one
  (Icenowy, Jernej, Chen-Yu)
- Link the vendor BSP code (Jernej)
- Add the RVA22 profile extensions Za64rs, Zic64b, Ziccamoa, Ziccif,
  Ziccrse and Svade to the harts
- RTC: drop the patch that removed the 32k fanout clock. Allwinner
  confirmed that the V861 fanout clock is a gate on osc32k
- RTC: describe the 24 MHz to 32k divider from Allwinner's answer
- Link to v1: https://lore.kernel.org/r/20261114-v861-v1-0-eb71ec3ee523@iscas.ac.cn

---
Han Gao (17):
      riscv: sunxi: describe the wider Allwinner SoC family
      dt-bindings: riscv: cpus: add the XuanTie C907
      dt-bindings: interrupt-controller: add the Allwinner V861 PLIC
      dt-bindings: interrupt-controller: add the Allwinner V861 ACLINT MSWI
      dt-bindings: interrupt-controller: add the Allwinner V861 ACLINT SSWI
      dt-bindings: timer: add the Allwinner V861 ACLINT MTIMER
      dt-bindings: clock: sunxi-ng: document the Allwinner V861 CCUs
      clk: sunxi-ng: mp: set the update bit when changing the rate
      clk: sunxi-ng: add support for the Allwinner V861 CCU
      clk: sunxi-ng: add support for the Allwinner V861 PRCM CCU
      dt-bindings: rtc: sun6i: add the Allwinner V861 RTC
      clk: sunxi-ng: sun6i-rtc: allow another 24 MHz to 32k divider ratio
      clk: sunxi-ng: sun6i-rtc: add Allwinner V861 support
      riscv: dts: allwinner: add the Allwinner V861 SoC
      dt-bindings: riscv: sunxi: add the YuzukiHD Avaota F2
      riscv: dts: allwinner: add the YuzukiHD Avaota F2 board
      MAINTAINERS: match all Allwinner family numbers in the sunXi entry

 .../bindings/clock/allwinner,sun252i-v861-ccu.yaml |   87 ++
 .../interrupt-controller/sifive,plic-1.0.0.yaml    |    1 +
 .../thead,c900-aclint-mswi.yaml                    |    1 +
 .../thead,c900-aclint-sswi.yaml                    |    1 +
 Documentation/devicetree/bindings/riscv/cpus.yaml  |    1 +
 Documentation/devicetree/bindings/riscv/sunxi.yaml |    5 +
 .../bindings/rtc/allwinner,sun6i-a31-rtc.yaml      |    1 +
 .../bindings/timer/thead,c900-aclint-mtimer.yaml   |    1 +
 MAINTAINERS                                        |    2 +-
 arch/riscv/Kconfig.socs                            |    5 +-
 arch/riscv/boot/dts/allwinner/Makefile             |    1 +
 .../boot/dts/allwinner/sun252i-v861-avaota-f2.dts  |   43 +
 arch/riscv/boot/dts/allwinner/sun252i-v861.dtsi    |  295 ++++++
 drivers/clk/sunxi-ng/Kconfig                       |   20 +
 drivers/clk/sunxi-ng/Makefile                      |    4 +
 drivers/clk/sunxi-ng/ccu-sun252i-v861-r.c          |  110 ++
 drivers/clk/sunxi-ng/ccu-sun252i-v861.c            | 1117 ++++++++++++++++++++
 drivers/clk/sunxi-ng/ccu-sun6i-rtc.c               |   25 +
 drivers/clk/sunxi-ng/ccu_mp.c                      |    2 +
 include/dt-bindings/clock/sun252i-v861-ccu.h       |  127 +++
 include/dt-bindings/clock/sun252i-v861-r-ccu.h     |   14 +
 include/dt-bindings/reset/sun252i-v861-ccu.h       |   55 +
 include/dt-bindings/reset/sun252i-v861-r-ccu.h     |   12 +
 23 files changed, 1926 insertions(+), 4 deletions(-)
---
base-commit: fe6ff8d5d675c01793b9f051d16055dd4aa75244
change-id: 20261114-v861-01f7c38f9d0e
prerequisite-message-id: <20261126-v861-pinctrl-v2-0-b1875a6a9bb8@iscas.ac.cn>
prerequisite-patch-id: c2c8cb890b2006c18f4acad0f1c08a595df20a56
prerequisite-patch-id: 36e79d5ceb0d5873a8791238100bb906da32471b
prerequisite-patch-id: 5b9b04806265b5a0f428410b9b70b6c2d6e98ae4
prerequisite-patch-id: b47805c620e4db52bff23cdfff4c7fc6721dbe99

Best regards,
--  
Han Gao <gaohan@iscas.ac.cn>

