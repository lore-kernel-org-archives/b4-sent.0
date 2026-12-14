From: Han Gao <gaohan@iscas.ac.cn>
Subject: [PATCH 0/6] clocksource: Add a T-HEAD C900 ACLINT supervisor timer
 compare driver
Date: Mon, 14 Dec 2026 17:58:57 +0800
Message-Id: <20261214-b4-sg2042-stimer-v1-0-1b6fd4be939c@iscas.ac.cn>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAOG9H2sC/x3MPQqAMAxA4atIZgNtWkS8ijj4k2oGqzQigvTuF
 sdveO8F5SSs0FUvJL5F5YgFtq5g3sa4MspSDGSosWQ9Th51JeMJ9ZKdExIHP7nWGWcNlOxMHOT
 5l/2Q8wdaYFlfYgAAAA==
X-Change-ID: 20261214-b4-sg2042-stimer-2ef4b3830310
To: Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Chen Wang <chen.wang@linux.dev>, 
 Inochi Amaoto <inochiama@gmail.com>, Paul Walmsley <pjw@kernel.org>, 
 Palmer Dabbelt <palmer@dabbelt.com>, Albert Ou <aou@eecs.berkeley.edu>, 
 Alexandre Ghiti <alex@ghiti.fr>, Arnd Bergmann <arnd@arndb.de>, 
 Guo Ren <guoren@kernel.org>, Daniel Lezcano <daniel.lezcano@kernel.org>, 
 Thomas Gleixner <tglx@kernel.org>, Han Gao <gaohan@iscas.ac.cn>, 
 Peter Zijlstra <peterz@infradead.org>
Cc: Chen Wang <unicorn_wang@outlook.com>, 
 Inochi Amaoto <inochiama@outlook.com>, devicetree@vger.kernel.org, 
 linux-riscv@lists.infradead.org, sophgo@lists.linux.dev, 
 linux-kernel@vger.kernel.org, Icenowy Zheng <uwu@icenowy.me>, 
 Yao Zi <me@ziyao.cc>, Han Gao <rabenda.cn@gmail.com>
X-Mailer: b4 0.14.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797242344; l=1582;
 i=gaohan@iscas.ac.cn; s=20261021; h=from:subject:message-id;
 bh=WC+Dwx4GCZLQS1riuprVwVnHe4VVWo38i6+5bsaM0Kk=;
 b=F9MSubeIEwViZMzPo0aQZhIJgmsz3Sbs8Mt7TWQip7Lc6lEcI0Q9q/V6Anj5upukb6SvboJFv
 AlsIlPgbVzYAugxLSgnvxskEPr57J+Udcmo74SQjlc4HLmH1ecD97kO
X-Developer-Key: i=gaohan@iscas.ac.cn; a=ed25519;
 pk=J8WHEK3filS86QaCaIHDGafqhxKyQ4K7+vFgRirTIiY=
X-Endpoint-Received: by B4 Relay for gaohan@iscas.ac.cn/20261021 with auth_id=1262
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The T-HEAD C900 CLINT has a memory-mapped supervisor timer compare
register for each hart. Add a clock event driver for it, so that SG2042,
which has no Sstc, can program timer events without an SBI call.
Firmware must set CLINTEE and allow supervisor access to the registers.

Tested on Milk-V Pioneer v1.3.

---
Han Gao (6):
      riscv: dts: sophgo: sg2042: Fix the size of the ACLINT MTIMER registers
      dt-bindings: timer: Add T-HEAD C900 ACLINT supervisor timer compare registers
      clocksource/drivers/timer-riscv: Mark the clock event device as per-CPU
      clocksource/drivers/timer-riscv: Let another driver handle the timer interrupt
      clocksource/drivers/thead-c900-stimer: Add the supervisor timer compare driver
      riscv: dts: sophgo: sg2042: Add ACLINT supervisor timer compare registers

 .../bindings/timer/thead,c900-aclint-stimer.yaml   |  58 ++++++
 arch/riscv/boot/dts/sophgo/sg2042-cpus.dtsi        | 176 ++++++++++++++--
 drivers/clocksource/Kconfig                        |  10 +
 drivers/clocksource/Makefile                       |   1 +
 drivers/clocksource/timer-riscv.c                  |  35 +++-
 drivers/clocksource/timer-thead-c900-stimer.c      | 221 +++++++++++++++++++++
 include/clocksource/timer-riscv.h                  |   1 +
 include/linux/cpuhotplug.h                         |   1 +
 8 files changed, 485 insertions(+), 18 deletions(-)
---
base-commit: 0c2bc7e77f8a46125d6da37a048612fe7dd4be24
change-id: 20261214-b4-sg2042-stimer-2ef4b3830310

Best regards,
-- 
Han Gao <gaohan@iscas.ac.cn>

