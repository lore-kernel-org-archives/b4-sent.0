From: Han Gao <gaohan@iscas.ac.cn>
Subject: [PATCH 0/2] clk: sophgo: Keep the SG2042 and SG2044 SPI flash AHB
 gates enabled
Date: Wed, 16 Dec 2026 21:12:14 +0800
Message-Id: <20261216-sg2042-sf-gate-v1-0-da9acd6ad1ad@iscas.ac.cn>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAC6OImsC/x3MPQqAMAxA4atIZgM2aPy5ijgUTWsWlUZEEO9uc
 fyG9x4wSSoGQ/FAkktN9y3DlQXMq9+ioC7ZQBWxI8dokaqa0AJGfwr2HGr23dJz20COjiRB738
 4Tu/7ATJ1JEpgAAAA
X-Change-ID: 20261216-sg2042-sf-gate-96f46a8d9675
To: Stephen Boyd <sboyd@kernel.org>, Brian Masney <bmasney+clk@redhat.com>, 
 Jerome Brunet <jbrunet+clk@baylibre.com>, Chen Wang <chen.wang@linux.dev>, 
 Inochi Amaoto <inochiama@gmail.com>
Cc: Chen Wang <unicorn_wang@outlook.com>, linux-clk@vger.kernel.org, 
 sophgo@lists.linux.dev, linux-kernel@vger.kernel.org, 
 Icenowy Zheng <uwu@icenowy.me>, Yao Zi <me@ziyao.cc>, 
 Han Gao <rabenda.cn@gmail.com>, stable@vger.kernel.org, 
 Han Gao <gaohan@iscas.ac.cn>
X-Mailer: b4 0.14.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797426737; l=1166;
 i=gaohan@iscas.ac.cn; s=20261021; h=from:subject:message-id;
 bh=/RPpOSnvjdkIzrHfFrKqme7/OgxtA+dydLTDYmLf6qE=;
 b=2YQvszUHk4L8fZGOiBH0zr0twukViDojoPrrZTU55AM7YgzyktxUB+Tr6FrPmyl15pocVt8bE
 86xU+UhJ0yTC6cc5j7UAfQ2gn9aJ5P2Xs2TtmkCag73+oC0dWsRQuGC
X-Developer-Key: i=gaohan@iscas.ac.cn; a=ed25519;
 pk=J8WHEK3filS86QaCaIHDGafqhxKyQ4K7+vFgRirTIiY=
X-Endpoint-Received: by B4 Relay for gaohan@iscas.ac.cn/20261021 with auth_id=1262
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The SPI flash controllers on SG2042 and SG2044 share one AHB clock
gate. Firmware can keep using the boot flash after it hands over to
Linux, for example for UEFI runtime variables. Linux disables the gate
when no driver holds it, and the firmware then loses access to the
flash.

These patches mark the gate as critical. Earlier changes do the same
for clocks that firmware uses:

  3f10f49cd9f8 ("clk: mediatek: mt8195-infra_ao: Set pwrmcu clocks as critical")
  1dba74abf3e2 ("clk: sunxi-ng: Mark A523 bus-r-cpucfg clock as critical")

The drivers set the flag directly. They do not read a "clock-critical"
DT property, because of_clk_detect_critical() is only for legacy
bindings.

---
Han Gao (2):
      clk: sophgo: sg2042-clkgen: Keep the SPI flash AHB gate enabled
      clk: sophgo: sg2044: Keep the SPI flash AHB gate enabled

 drivers/clk/sophgo/clk-sg2042-clkgen.c | 2 +-
 drivers/clk/sophgo/clk-sg2044.c        | 2 +-
 2 files changed, 2 insertions(+), 2 deletions(-)
---
base-commit: 0c2bc7e77f8a46125d6da37a048612fe7dd4be24
change-id: 20261216-sg2042-sf-gate-96f46a8d9675

Best regards,
-- 
Han Gao <gaohan@iscas.ac.cn>

