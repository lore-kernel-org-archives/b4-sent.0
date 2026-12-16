From: Han Gao <gaohan@iscas.ac.cn>
Subject: [PATCH 00/12] riscv: sophgo: Add the dual-socket SG2042 and the
 Pisces board
Date: Wed, 16 Dec 2026 20:45:33 +0800
Message-Id: <20261216-sg2042-pisces-v1-0-f0466c2bda53@iscas.ac.cn>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAO2HImsC/x3MMQqAMAxA0auUzAbaUEW8iji0NdUsKg2IIL27x
 fEN/7+gXIQVJvNC4VtUzqPBdQbSHo6NUdZmIEuDIzegbmQ94SWaWDEmojz2IUby0JqrcJbn/81
 LrR/80ml5XwAAAA==
X-Change-ID: 20261216-sg2042-pisces-bc22f85abb24
To: Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Chen Wang <chen.wang@linux.dev>, 
 Inochi Amaoto <inochiama@gmail.com>, Chao Wei <chao.wei@sophgo.com>, 
 Daniel Lezcano <daniel.lezcano@kernel.org>, 
 Thomas Gleixner <tglx@kernel.org>, Stephen Boyd <sboyd@kernel.org>, 
 Brian Masney <bmasney+clk@redhat.com>, 
 Jerome Brunet <jbrunet+clk@baylibre.com>, 
 Lorenzo Pieralisi <lpieralisi@kernel.org>, 
 =?utf-8?q?Krzysztof_Wilczy=C5=84ski?= <kwilczynski@kernel.org>, 
 Manivannan Sadhasivam <mani@kernel.org>, 
 Bjorn Helgaas <bhelgaas@google.com>, Paul Walmsley <pjw@kernel.org>, 
 Palmer Dabbelt <palmer@dabbelt.com>, Albert Ou <aou@eecs.berkeley.edu>, 
 Alexandre Ghiti <alex@ghiti.fr>, Richard Cochran <richardcochran@gmail.com>
Cc: Chen Wang <unicorn_wang@outlook.com>, devicetree@vger.kernel.org, 
 sophgo@lists.linux.dev, linux-kernel@vger.kernel.org, 
 linux-clk@vger.kernel.org, linux-pci@vger.kernel.org, 
 linux-riscv@lists.infradead.org, Icenowy Zheng <uwu@icenowy.me>, 
 Yao Zi <me@ziyao.cc>, Han Gao <rabenda.cn@gmail.com>, 
 netdev@vger.kernel.org, Han Gao <gaohan@iscas.ac.cn>
X-Mailer: b4 0.14.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797425350; l=2579;
 i=gaohan@iscas.ac.cn; s=20261021; h=from:subject:message-id;
 bh=vyfdk7wlN4SsP/vMCqurUzdBr5TaKoVB49kDWb3/FmA=;
 b=jUk1eZAQjX7uN3Xwos17UwzeQ3d5gYQK6alEst//IBKHE/Dnivhd61pH3KTuzA0kV7GgGX0Sq
 zX9V5/eqFKkAizyyQgzfTurIjdHqk4QWxt5qBX57Zax7f99QQ4mIbTn
X-Developer-Key: i=gaohan@iscas.ac.cn; a=ed25519;
 pk=J8WHEK3filS86QaCaIHDGafqhxKyQ4K7+vFgRirTIiY=
X-Endpoint-Received: by B4 Relay for gaohan@iscas.ac.cn/20261021 with auth_id=1262
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Sophgo Pisces has two SG2042 sockets. This series adds a description of
the dual-socket SG2042 and of the board.

Each socket has its own clock controllers and its own ACLINT MTIMER.
The clock drivers register the clocks of each controller separately and
prefix the clock names of the second socket. A DesignWare APB timer
that both sockets read at the same address provides the clocksource
and sched_clock.

Patch 4 fixes the mux handling of the existing clock driver and can
be applied on its own.

Tested on Sophgo SG2042 Pisces and Milk-V Pioneer.

---
Han Gao (12):
      dt-bindings: soc: sophgo: Add the dual-socket SG2042 and the Pisces board
      dt-bindings: timer: snps,dw-apb-timer: Add the Sophgo SG2042 timer
      clocksource/drivers/sg2042: Add the SG2042 shared timer driver
      clk: sophgo: sg2042: Watch the input divider for rate changes
      clk: sophgo: sg2042: Keep registered clocks local to each controller
      clk: sophgo: sg2042: Use a register lock for each controller
      clk: sophgo: sg2042: Prefix the clock names of the second socket
      clk: sophgo: sg2042: Keep the APB timer clocks enabled
      dt-bindings: PCI: sophgo,sg2042: Allow numa-node-id
      riscv: dts: sophgo: Add the dual-socket SG2042
      riscv: dts: sophgo: Add the Sophgo SG2042 Pisces board
      MAINTAINERS: Add the SG2042 shared timer to the Sophgo entry

 .../bindings/pci/sophgo,sg2042-pcie-host.yaml      |    4 +
 .../devicetree/bindings/soc/sophgo/sophgo.yaml     |    6 +
 .../bindings/timer/snps,dw-apb-timer.yaml          |   20 +-
 MAINTAINERS                                        |    1 +
 arch/riscv/boot/dts/sophgo/Makefile                |    1 +
 arch/riscv/boot/dts/sophgo/sg2042-dual-cpus.dtsi   | 4836 ++++++++++++++++++++
 arch/riscv/boot/dts/sophgo/sg2042-dual.dtsi        |  871 ++++
 .../riscv/boot/dts/sophgo/sg2042-sophgo-pisces.dts |  263 ++
 drivers/clk/sophgo/clk-sg2042-clkgen.c             |  252 +-
 drivers/clk/sophgo/clk-sg2042-pll.c                |   34 +-
 drivers/clk/sophgo/clk-sg2042-rpgate.c             |   12 +-
 drivers/clk/sophgo/clk-sg2042.h                    |   29 +-
 drivers/clocksource/Kconfig                        |   12 +
 drivers/clocksource/Makefile                       |    1 +
 drivers/clocksource/timer-sg2042.c                 |   93 +
 15 files changed, 6289 insertions(+), 146 deletions(-)
---
base-commit: 0c2bc7e77f8a46125d6da37a048612fe7dd4be24
change-id: 20261216-sg2042-pisces-bc22f85abb24

Best regards,
-- 
Han Gao <gaohan@iscas.ac.cn>

