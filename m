From: Fil Dunsky <filipp.dunsky@gmail.com>
Subject: [PATCH v11 00/10] ARM: Add support for Cortina Systems CS75xx and
 Securifi Almond+
Date: Mon, 14 Dec 2026 08:05:55 +0300
Message-Id: <20261214-b4-cs75xx-v11-0-982af5114756@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/3XPzU7DMAzA8VeZcibIjpM64cR7IA753Iq2dWpLN
 TTt3UmH0ErRjo78+1u5iCH3bR7Ey+Yi+jy1Q9sd64D4tBFx54/bLNtUH4QC1YAjkEHLOLA5nyU
 QeRVBswEr6v6pz6U932Jv7z/z8Bk+chznwLyxa4ex679u1yaa925dBFSL7kQSJGRIyB6cjeV1e
 /Dt/jl2BzF3J/1Q6ipTUQaSA2qsWkuzlLSUpkqdWXlPlhK5tWweyqZK4mwLucYFjmvJd4mol5K
 rtAW5kLUKg15Lu5Dqzz9tlaY4xgApNu7fTfdQuiqxRAwOQgLHa4lwpwrcrzvt/Vi6/iDrwlwwH
 Jkgsde4LFyv12+YACvYUwIAAA==
X-Change-ID: 20260930-b4-cs75xx-033a2c047508
To: Arnd Bergmann <arnd@arndb.de>, Linus Walleij <linusw@kernel.org>, 
 Krzysztof Kozlowski <krzk@kernel.org>
Cc: Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Greg Kroah-Hartman <gregkh@linuxfoundation.org>, 
 Jiri Slaby <jirislaby@kernel.org>, Russell King <linux@armlinux.org.uk>, 
 Alexandre Belloni <alexandre.belloni@bootlin.com>, 
 Drew Fustini <fustini@kernel.org>, 
 Lorenzo Pieralisi <lpieralisi@kernel.org>, 
 linux-arm-kernel@lists.infradead.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-serial@vger.kernel.org, 
 Jason Li <jason.li@cortina-access.com>, 
 Conor Dooley <conor.dooley@microchip.com>, 
 Krzysztof Kozlowski <krzysztof.kozlowski@oss.qualcomm.com>, 
 soc@lists.linux.dev
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797224756; l=3764;
 i=filipp.dunsky@gmail.com; s=20260930; h=from:subject:message-id;
 bh=W+UNVn5ZmEic+3jY8UyKFGGVAYTK+RQyZBYbtuMBzLA=;
 b=uB9d+nS/1/Q6dD62W2Uo5BleGQplIXsW/FmAxdIG4cVGwvQ+fbGUaCS7rNYw0Dc5v30xs02zF
 9pdXKfwoPzQCGj8214n8ZcZiuXCmKzwGNeIp7duDAgXN/04mznT3D63
X-Developer-Key: i=filipp.dunsky@gmail.com; a=ed25519;
 pk=JAYP8e2rJ54DHOmhNtXud8rl1igAaAXoOHxtJmVXI1g=
X-Endpoint-Received: by B4 Relay for filipp.dunsky@gmail.com/20260930 with auth_id=1085
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This series brings up the Cortina CS7542 on the Securifi Almond+.
It includes SMP support, a UART driver and early console support.
Please take the serial changes through the SoC tree together with
the platform and binding patches.

Changes since v10
- Keep the MMIO resources and FIFO depth fixed.
- Send a pending XON or XOFF when the TX FIFO has space again.
- Serialize probe and removal, and keep polling RX available on close.
- Use the baud rate selected by the divider for the timeout and
  termios. Preserve B0 and the hardware sampling point.
- Suppress overrun markers when both IGNBRK and IGNPAR are set.
- Add module authorship and rebase on v7.4-rc7.

On v7.4-rc7 I built the ARM UART driver with and without console
polling, the module object and the Almond+ DTB. A host test using
serial core and TTY helpers covered the receive masks and three
input clock rates.

On an earlier build I tested the fixed resources, queued XON/XOFF,
polling RX and rebinding on the Almond+ with the console detached.

I tested this driver on the Almond+ in a v7.4-rc6 RAM boot with both
CPUs online and the console on the LCD. With a 150 MHz input clock,
I checked the divider, RX sample point, frame time and TCGETS2 speeds
at seven rates and across a B0 transition. I also checked the receive
masks for all 16 combinations of IGNBRK, IGNPAR, INPCK and CREAD.
These checks used the local board DT and a read-only test module.
I did not inject a physical RX overrun.

OpenAI Codex assisted with the changes and tests.

Previous revision: https://lore.kernel.org/all/20261209-cs75xx-platform-v10-0-157c730d7a41@gmail.com/

---
Fil Dunsky (10):
      dt-bindings: vendor-prefixes: Add Securifi
      dt-bindings: arm: Add Cortina Systems CS7542 and Securifi Almond+
      dt-bindings: arm: cpus: Add Cortina Systems CS7542 enable method
      ARM: goldengate: Add support for the CS75xx SoC family
      ARM: debug: Add Cortina Systems CS75xx UART0 support
      dt-bindings: serial: Add Cortina Systems CS7542 UART
      tty: serial: Add Cortina UART driver
      ARM: dts: cortina: Add CS7542 SoC and Securifi Almond+ board
      ARM: multi_v7_defconfig: Enable Cortina Systems CS75xx support
      MAINTAINERS: Add entry for Cortina Systems CS75xx

 Documentation/devicetree/bindings/arm/cortina.yaml |  31 +
 Documentation/devicetree/bindings/arm/cpus.yaml    |   2 +
 .../bindings/serial/cortina,cs7542-uart.yaml       |  52 ++
 .../devicetree/bindings/vendor-prefixes.yaml       |   2 +
 MAINTAINERS                                        |  11 +
 arch/arm/Kconfig                                   |   2 +
 arch/arm/Kconfig.debug                             |  16 +-
 arch/arm/Makefile                                  |   1 +
 arch/arm/boot/dts/Makefile                         |   1 +
 arch/arm/boot/dts/cortina/Makefile                 |   3 +
 .../dts/cortina/cs7542-securifi-almondplus.dts     |  46 ++
 arch/arm/boot/dts/cortina/cs7542.dtsi              | 127 ++++
 arch/arm/configs/multi_v7_defconfig                |   3 +
 arch/arm/include/debug/cs75xx.S                    |  37 ++
 arch/arm/mach-goldengate/Kconfig                   |  19 +
 arch/arm/mach-goldengate/Makefile                  |   2 +
 arch/arm/mach-goldengate/platsmp.c                 |  72 +++
 drivers/tty/serial/Kconfig                         |  24 +
 drivers/tty/serial/Makefile                        |   1 +
 drivers/tty/serial/cortina-uart.c                  | 644 +++++++++++++++++++++
 20 files changed, 1094 insertions(+), 2 deletions(-)
---
base-commit: 0c2bc7e77f8a46125d6da37a048612fe7dd4be24
change-id: 20260930-b4-cs75xx-033a2c047508

Best regards,
--  
Fil Dunsky <filipp.dunsky@gmail.com>

