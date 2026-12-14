From: Liu Yufei <lyf98405@gmail.com>
Subject: [PATCH 0/2] clk: hisilicon: Add Hi3516CV610 CRG driver
Date: Mon, 14 Dec 2026 19:20:14 +0800
Message-Id: <20261214-b4-hi3516cv610-clk-v1-0-037f7a57bbb3@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAO7QH2sC/yXMQQqDMBBA0avIrB1wYhqsV5Eu4jjWqUUlaaUg3
 t1ol2/x/wZRgkqEOtsgyKpR5ymB8gx48NNTULtkMIVxZMhia3HQ8kaOV0cF8ntEtv7uqRLTVyW
 kcAnS6++aNo+/47d9CX/OE+z7ASkO99V2AAAA
X-Change-ID: 20261214-b4-hi3516cv610-clk-c4a9a18e2f83
To: Stephen Boyd <sboyd@kernel.org>, Brian Masney <bmasney+clk@redhat.com>, 
 Jerome Brunet <jbrunet+clk@baylibre.com>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Philipp Zabel <p.zabel@pengutronix.de>
Cc: linux-clk@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Liu Yufei <lyf98405@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797247214; l=1227;
 i=lyf98405@gmail.com; s=20261028; h=from:subject:message-id;
 bh=6wBw8pABhlt7FGQ6ATMOw2Ie7YZsJmHu2TCuhqWUBt0=;
 b=n0PF3adLNdl2SPKQj7O5lsSG/1u5P0KFhMnbOZHIczRaRkozurv9ptXfLi7IcbOJM2gpmBYyS
 GfWa/3V+x/yBtmnEfTT2ryOk+0PY9yvcSXrz7h/IWenecXYfYhjKooT
X-Developer-Key: i=lyf98405@gmail.com; a=ed25519;
 pk=lc+pS6pGKgsSIrWd9Plh5gs4dnZRQT6qkyv+hvAy7hs=
X-Endpoint-Received: by B4 Relay for lyf98405@gmail.com/20261028 with auth_id=1873
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This series adds the Devicetree bindings and Clock and Reset Generator
(CRG) driver for the HiSilicon Hi3516CV610 SoC.

Patch 1 adds the CRG Devicetree binding schema and clock/reset IDs.
Patch 2 implements the Hi3516CV610 CRG clock and reset controller driver.

Tested on a HiSilicon Hi3516CV610 DEMB board: booted Linux 7.3 into an
initramfs shell over PL011 ttyAMA0 wired to the CRG clock, and verified
the clock tree via /sys/kernel/debug/clk/clk_summary (CPU at 950 MHz,
UART0 at 24 MHz).

Signed-off-by: Liu Yufei <lyf98405@gmail.com>
---
Liu Yufei (2):
      dt-bindings: clock: hisilicon: Add Hi3516CV610 CRG bindings
      clk: hisilicon: Add Hi3516CV610 CRG driver

 .../clock/hisilicon,hi3516cv610-clock.yaml         |  53 ++
 drivers/clk/hisilicon/Kconfig                      |  11 +
 drivers/clk/hisilicon/Makefile                     |   1 +
 drivers/clk/hisilicon/clk-hi3516cv610.c            | 537 +++++++++++++++++++++
 include/dt-bindings/clock/hi3516cv610-clock.h      |  84 ++++
 5 files changed, 686 insertions(+)
---
base-commit: c03c1a14507dfaf8b856c2608f9ac216021fc222
change-id: 20261214-b4-hi3516cv610-clk-c4a9a18e2f83

Best regards,
--  
Liu Yufei <lyf98405@gmail.com>

